import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/store_profile.dart';
import '../../../core/l10n/language_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/soft_glass_tokens.dart';
import '../../../core/widgets/sanad_glass_background.dart';
import '../../../routes/app_routes.dart';
import '../../auth/providers/auth_provider.dart';
import '../../profile/providers/profile_provider.dart';
import '../../subscription/providers/subscription_provider.dart';
import '../models/musaid_models.dart';
import '../providers/musaid_provider.dart';
import '../services/musaid_local_matcher.dart';
import '../widgets/musaid_mascot.dart';
import '../widgets/musaid_safety_view.dart';

enum _MusaidStage {
  listening,
  searching,
  guidance,
  celebration,
  safety,
}

/// Full 5-stage Musaid Sanad («مساعد سند») guided assistant screen.
/// Zero-waste AI architecture:
/// - Pre-built cards & local JSON keyword matching cost 0 AI tokens & are unlimited.
/// - Free text is capped at 300 chars and invokes the lightweight classifier
///   only as a last resort within daily user quota & monthly USD cap.
/// - Voice input is intentionally omitted (locked off per client spec).
class MusaidSanadScreen extends ConsumerStatefulWidget {
  final String? initialSuggestionId;
  final String? initialText;

  const MusaidSanadScreen({
    super.key,
    this.initialSuggestionId,
    this.initialText,
  });

  @override
  ConsumerState<MusaidSanadScreen> createState() => _MusaidSanadScreenState();
}

class _MusaidSanadScreenState extends ConsumerState<MusaidSanadScreen> {
  final TextEditingController _inputController = TextEditingController();
  _MusaidStage _stage = _MusaidStage.listening;
  MusaidGuidanceResult? _result;
  bool? _helpfulVote;
  String? _postExerciseOutcome;
  int _usedAiToday = 0;
  bool _initialHandled = false;

  @override
  void initState() {
    super.initState();
    _loadDailyUsage();
    WidgetsBinding.instance.addPostFrameCallback((_) => _handleInitialArgs());
  }

  @override
  void dispose() {
    _inputController.dispose();
    super.dispose();
  }

  Future<void> _loadDailyUsage() async {
    final userId = ref.read(authProvider).user?.uid;
    final count = await ref.read(musaidServiceProvider).getDailyAiUsageCount(
      userId,
    );
    if (mounted) {
      setState(() => _usedAiToday = count);
    }
  }

  Future<void> _handleInitialArgs() async {
    if (_initialHandled) return;
    _initialHandled = true;
    final config =
        ref.read(musaidConfigProvider).valueOrNull ?? MusaidConfig.defaults();

    if (widget.initialSuggestionId != null &&
        widget.initialSuggestionId!.isNotEmpty) {
      final suggestion = config.suggestions
          .where((s) => s.id == widget.initialSuggestionId)
          .firstOrNull;
      if (suggestion != null) {
        await _onSelectSuggestion(suggestion);
        return;
      }
    }

    if (widget.initialText != null && widget.initialText!.trim().isNotEmpty) {
      _inputController.text = widget.initialText!.trim();
      await _onSubmitFreeText();
    }
  }

  Future<void> _onSelectSuggestion(MusaidSuggestion suggestion) async {
    final config =
        ref.read(musaidConfigProvider).valueOrNull ?? MusaidConfig.defaults();
    final userId = ref.read(authProvider).user?.uid;

    setState(() {
      _stage = _MusaidStage.searching;
      _helpfulVote = null;
      _postExerciseOutcome = null;
    });

    await Future<void>.delayed(const Duration(milliseconds: 350));
    final result = await ref
        .read(musaidServiceProvider)
        .resolveSuggestionTap(
          suggestion: suggestion,
          config: config,
          userId: userId,
        );

    if (!mounted) return;
    setState(() {
      _result = result;
      _stage = result.isDanger ? _MusaidStage.safety : _MusaidStage.guidance;
    });
  }

  Future<void> _onSubmitFreeText() async {
    final raw = _inputController.text.trim();
    if (raw.isEmpty) return;

    final config =
        ref.read(musaidConfigProvider).valueOrNull ?? MusaidConfig.defaults();
    final auth = ref.read(authProvider);
    final profile = ref.read(profileProvider).user;
    final isPremium = ref.read(isPremiumProvider);
    final userName =
        profile?.name ?? auth.user?.displayName ?? auth.user?.email ?? 'مستخدم';

    setState(() {
      _stage = _MusaidStage.searching;
      _helpfulVote = null;
      _postExerciseOutcome = null;
    });

    await Future<void>.delayed(const Duration(milliseconds: 420));
    final result = await ref
        .read(musaidServiceProvider)
        .resolveFreeText(
          rawInput: raw,
          config: config,
          userId: auth.user?.uid,
          userName: userName,
          isPremium: isPremium,
        );

    await _loadDailyUsage();
    if (!mounted) return;
    setState(() {
      _result = result;
      _stage = result.isDanger ? _MusaidStage.safety : _MusaidStage.guidance;
    });
  }

  Future<void> _openStep(MusaidStepAction step) async {
    if (step.route == AppRoutes.therapists) {
      await ref.read(musaidServiceProvider).logConversionClick('booking');
    } else if (step.route == AppRoutes.subscription) {
      await ref.read(musaidServiceProvider).logConversionClick('subscription');
    }

    if (!mounted) return;
    await context.push(step.route);
    if (!mounted) return;

    // After completing an exercise step, transition into Stage 5 Celebration check-in.
    if (step.isExercise) {
      setState(() {
        _stage = _MusaidStage.celebration;
      });
    }
  }

  void _resetToListening() {
    setState(() {
      _stage = _MusaidStage.listening;
      _result = null;
      _helpfulVote = null;
      _postExerciseOutcome = null;
      _inputController.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final config =
        ref.watch(musaidConfigProvider).valueOrNull ?? MusaidConfig.defaults();
    final isAr = ref.watch(languageProvider).language == AppLanguage.arabic;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isPremium = ref.watch(isPremiumProvider);
    final tokens = SoftGlassTokens.of(context);

    final dailyLimit = isPremium
        ? config.premiumDailyAiLimit
        : config.freeDailyAiLimit;
    final remainingAi = (dailyLimit - _usedAiToday).clamp(0, dailyLimit);

    return Scaffold(
      backgroundColor: tokens.canvasBase,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        title: Text(
          config.title(isAr),
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 18,
            color: isDark ? Colors.white : const Color(0xFF0F172A),
          ),
        ),
        actions: [
          if (_stage != _MusaidStage.listening)
            TextButton(
              onPressed: _resetToListening,
              child: Text(
                isAr ? 'سؤال جديد' : 'New',
                style: const TextStyle(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
        ],
      ),
      body: SanadGlassBackground(
        child: SafeArea(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 260),
            child: switch (_stage) {
              _MusaidStage.listening => _buildListeningStage(
                context,
                config: config,
                isAr: isAr,
                isDark: isDark,
                remainingAi: remainingAi,
                dailyLimit: dailyLimit,
                isPremium: isPremium,
              ),
              _MusaidStage.searching => _buildSearchingStage(isAr, isDark),
              _MusaidStage.guidance => _buildGuidanceStage(
                context,
                isAr: isAr,
                isDark: isDark,
                isPremium: isPremium,
              ),
              _MusaidStage.celebration => _buildCelebrationStage(
                context,
                isAr: isAr,
                isDark: isDark,
              ),
              _MusaidStage.safety => MusaidSafetyView(isArabic: isAr),
            },
          ),
        ),
      ),
    );
  }

  // ── Stage 2: Listening & Suggestions ──────────────────────────────────────

  Widget _buildListeningStage(
    BuildContext context, {
    required MusaidConfig config,
    required bool isAr,
    required bool isDark,
    required int remainingAi,
    required int dailyLimit,
    required bool isPremium,
  }) {
    final activeSuggestions = config.suggestions
        .where((s) => s.isActive)
        .toList()
      ..sort((a, b) => a.order.compareTo(b.order));

    return SingleChildScrollView(
      key: const ValueKey('stage_listening'),
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Mascot blended cleanly onto the canvas (no circular box)
          const Center(
            child: MusaidMascot(
              state: MusaidMascotState.listening,
              size: 118,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            config.question(isAr),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: isDark ? Colors.white : const Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.lock_outline_rounded,
                size: 14,
                color: Color(0xFF0EA5A4),
              ),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  config.privacyLine(isAr),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: isDark
                        ? const Color(0xFF94A3B8)
                        : const Color(0xFF64748B),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),

          // Free-text input box (max 300 chars, NO voice mic button)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF15202B) : Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isDark
                    ? const Color(0xFF28434A)
                    : const Color(0xFFCDE6E5),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.04),
                  blurRadius: 14,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  key: const ValueKey('musaid_free_text_field'),
                  controller: _inputController,
                  maxLines: 3,
                  minLines: 2,
                  maxLength: MusaidLocalMatcher.maxInputChars,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _onSubmitFreeText(),
                  decoration: InputDecoration(
                    hintText: config.placeholder(isAr),
                    border: InputBorder.none,
                    counterStyle: TextStyle(
                      fontSize: 11,
                      color: isDark
                          ? const Color(0xFF64748B)
                          : const Color(0xFF94A3B8),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        isAr
                            ? 'الكتابة الذكية اليوم: $remainingAi من $dailyLimit · البطاقات غير محدودة'
                            : 'Smart free-text today: $remainingAi/$dailyLimit · Cards unlimited',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: isDark
                              ? const Color(0xFF94A3B8)
                              : const Color(0xFF64748B),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton.icon(
                      key: const ValueKey('musaid_send_button'),
                      onPressed: _onSubmitFreeText,
                      icon: const Icon(Icons.arrow_upward_rounded, size: 17),
                      label: Text(isAr ? 'وجّهني' : 'Guide me'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // Pre-built suggestions section (0 AI cost, unlimited)
          Row(
            children: [
              const Icon(
                Icons.touch_app_rounded,
                size: 16,
                color: Color(0xFF0EA5A4),
              ),
              const SizedBox(width: 6),
              Text(
                isAr
                    ? 'أو اختار مباشرة (فوري ومجاني دائماً)'
                    : 'Or pick directly (instant & always free)',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: isDark ? Colors.white : const Color(0xFF0F172A),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          Wrap(
            spacing: 8,
            runSpacing: 10,
            children: activeSuggestions.map((suggestion) {
              return Material(
                color: isDark ? const Color(0xFF1A2833) : Colors.white,
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  key: ValueKey('musaid_suggestion_${suggestion.id}'),
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => _onSelectSuggestion(suggestion),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isDark
                            ? const Color(0xFF28434A)
                            : const Color(0xFFD6E9E8),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          MusaidStepLibrary.iconFor(suggestion.iconName),
                          size: 16,
                          color: const Color(0xFF0EA5A4),
                        ),
                        const SizedBox(width: 7),
                        Text(
                          suggestion.title(isAr),
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: isDark
                                ? Colors.white
                                : const Color(0xFF1E293B),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),

          if (!isPremium && remainingAi == 0) ...[
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFF0EA5A4).withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: const Color(0xFF0EA5A4).withValues(alpha: 0.3),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.workspace_premium_rounded,
                    color: Color(0xFF0EA5A4),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      isAr
                          ? 'تقدر تستخدم البطاقات فوق بلا حدود، أو تشترك في بريميوم لـ ${config.premiumDailyAiLimit} محاولات كتابة ذكية يومياً.'
                          : 'Use all cards above freely, or upgrade to Premium for ${config.premiumDailyAiLimit} smart free-text uses/day.',
                      style: const TextStyle(fontSize: 12.5, height: 1.4),
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      ref
                          .read(musaidServiceProvider)
                          .logConversionClick('subscription');
                      context.push(AppRoutes.subscription);
                    },
                    child: Text(isAr ? 'الباقات' : 'Plans'),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ── Stage 3: Searching / Thinking ─────────────────────────────────────────

  Widget _buildSearchingStage(bool isAr, bool isDark) {
    return Center(
      key: const ValueKey('stage_searching'),
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const MusaidMascot(
              state: MusaidMascotState.searching,
              size: 136,
            ),
            const SizedBox(height: 16),
            Text(
              isAr
                  ? 'ببحث ليك عن أنسب خطوة هسي...'
                  : 'Finding the calmest next step for you...',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16.5,
                fontWeight: FontWeight.w800,
                color: isDark ? Colors.white : const Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 12),
            const SizedBox(
              width: 26,
              height: 26,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: Color(0xFF0EA5A4),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Stage 4: Guidance Card ────────────────────────────────────────────────

  Widget _buildGuidanceStage(
    BuildContext context, {
    required bool isAr,
    required bool isDark,
    required bool isPremium,
  }) {
    final result = _result;
    if (result == null) return const SizedBox.shrink();

    final specialistTitle = isAr
        ? (isAppleCoachingBuild
              ? 'مرشد معتمد يسمعك بعمق'
              : 'أخصائي مرخص يساعدك بعمق')
        : (isAppleCoachingBuild
              ? 'A certified coach can help deeper'
              : 'A licensed specialist can help deeper');

    return SingleChildScrollView(
      key: const ValueKey('stage_guidance'),
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Center(
            child: MusaidMascot(
              state: MusaidMascotState.guidance,
              size: 112,
            ),
          ),

          if (result.awardedFirstUseCoin) ...[
            const SizedBox(height: 8),
            Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: const Color(0xFFF59E0B)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.monetization_on_rounded,
                      size: 18,
                      color: Color(0xFFD97706),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      isAr
                          ? 'مكافأة أول استخدام: +1 عملة ذهبية في محفظتك!'
                          : 'First-use reward: +1 gold coin added to your wallet!',
                      style: const TextStyle(
                        color: Color(0xFF92400E),
                        fontWeight: FontWeight.w800,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],

          const SizedBox(height: 12),

          // Empathetic summary card
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF15242C) : Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: isDark
                    ? const Color(0xFF28434A)
                    : const Color(0xFFCDE6E5),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  result.empathy(isAr),
                  style: const TextStyle(
                    color: Color(0xFF0EA5A4),
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  result.summary(isAr),
                  style: TextStyle(
                    fontSize: 15.5,
                    height: 1.6,
                    fontWeight: FontWeight.w600,
                    color: isDark ? Colors.white : const Color(0xFF0F172A),
                  ),
                ),
                if (result.notice(isAr) != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    result.notice(isAr)!,
                    style: TextStyle(
                      fontSize: 12,
                      color: isDark
                          ? const Color(0xFF94A3B8)
                          : const Color(0xFF64748B),
                    ),
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Primary recommended step CTA
          Text(
            isAr ? 'أنسب خطوة تبدأ بيها هسي' : 'Best next step right now',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 14,
              color: isDark ? Colors.white : const Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 8),
          Material(
            color: AppColors.primary,
            borderRadius: BorderRadius.circular(20),
            child: InkWell(
              key: const ValueKey('musaid_primary_step_cta'),
              borderRadius: BorderRadius.circular(20),
              onTap: () => _openStep(result.primaryStep),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        MusaidStepLibrary.iconFor(result.primaryStep.iconName),
                        color: Colors.white,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            result.primaryStep.title(isAr),
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 15.5,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            result.primaryStep.subtitle(isAr),
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.88),
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.arrow_forward_ios_rounded,
                      color: Colors.white,
                      size: 16,
                    ),
                  ],
                ),
              ),
            ),
          ),

          if (result.alternatives.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              isAr ? 'خيارات تانية تساعدك' : 'Other helpful options',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 13.5,
                color: isDark
                    ? const Color(0xFFCBD5E1)
                    : const Color(0xFF475569),
              ),
            ),
            const SizedBox(height: 8),
            ...result.alternatives.map((alt) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Material(
                  color: isDark ? const Color(0xFF1A2833) : Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => _openStep(alt),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: isDark
                              ? const Color(0xFF28434A)
                              : const Color(0xFFE2E8F0),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            MusaidStepLibrary.iconFor(alt.iconName),
                            color: const Color(0xFF0EA5A4),
                            size: 20,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  alt.title(isAr),
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                    color: isDark
                                        ? Colors.white
                                        : const Color(0xFF0F172A),
                                  ),
                                ),
                                Text(
                                  alt.subtitle(isAr),
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: isDark
                                        ? const Color(0xFF94A3B8)
                                        : const Color(0xFF64748B),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            Icons.arrow_forward_ios_rounded,
                            size: 14,
                            color: isDark
                                ? const Color(0xFF64748B)
                                : const Color(0xFF94A3B8),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }),
          ],

          // 3x/week repeated category -> suggest specialist
          if (result.suggestSpecialistForRepeat) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFF0EA5A4).withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: const Color(0xFF0EA5A4).withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.psychology_alt_rounded,
                    color: Color(0xFF0EA5A4),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          specialistTitle,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13.5,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          isAr
                              ? 'لاحظنا إن الإحساس ده تكرر معاك الأسبوع ده. جلسة قصيرة ممكن تفرق معاك كتير.'
                              : 'We noticed this came up several times this week. A short session can make a real difference.',
                          style: const TextStyle(fontSize: 12, height: 1.4),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      ref
                          .read(musaidServiceProvider)
                          .logConversionClick('booking');
                      context.push(AppRoutes.therapists);
                    },
                    child: Text(isAr ? 'احجز' : 'Book'),
                  ),
                ],
              ),
            ),
          ],

          if (result.source == MusaidResolutionSource.quotaExceeded &&
              !isPremium) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () {
                ref
                    .read(musaidServiceProvider)
                    .logConversionClick('subscription');
                context.push(AppRoutes.subscription);
              },
              icon: const Icon(Icons.workspace_premium_rounded),
              label: Text(
                isAr ? 'ترقية إلى بريميوم' : 'Upgrade to Premium',
              ),
            ),
          ],

          const SizedBox(height: 18),

          // "فادتني؟" one-tap feedback
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF15202B) : const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isDark
                    ? const Color(0xFF283545)
                    : const Color(0xFFE2E8F0),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    _helpfulVote == null
                        ? (isAr ? 'فادتك الخطوة دي؟' : 'Was this helpful?')
                        : (isAr
                              ? 'شكراً لمشاركتك رأيك 🌿'
                              : 'Thank you for your feedback 🌿'),
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5,
                      color: isDark ? Colors.white : const Color(0xFF334155),
                    ),
                  ),
                ),
                if (_helpfulVote == null) ...[
                  TextButton.icon(
                    onPressed: () {
                      setState(() => _helpfulVote = true);
                      ref.read(musaidServiceProvider).submitHelpfulFeedback(
                        suggestionId: result.suggestionId,
                        category: result.category,
                        helpful: true,
                      );
                    },
                    icon: const Icon(Icons.thumb_up_alt_outlined, size: 17),
                    label: Text(isAr ? 'نعم' : 'Yes'),
                  ),
                  TextButton.icon(
                    onPressed: () {
                      setState(() => _helpfulVote = false);
                      ref.read(musaidServiceProvider).submitHelpfulFeedback(
                        suggestionId: result.suggestionId,
                        category: result.category,
                        helpful: false,
                      );
                    },
                    icon: const Icon(Icons.thumb_down_alt_outlined, size: 17),
                    label: Text(isAr ? 'لا' : 'No'),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Stage 5: Post-Exercise Celebration & Check-in ─────────────────────────

  Widget _buildCelebrationStage(
    BuildContext context, {
    required bool isAr,
    required bool isDark,
  }) {
    final result = _result;
    final category = result?.category ?? MusaidCategory.other;

    return SingleChildScrollView(
      key: const ValueKey('stage_celebration'),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Center(
            child: MusaidMascot(
              state: MusaidMascotState.celebration,
              size: 132,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            isAr ? 'عاش عليك! خطوة ممتازة 🌿' : 'Well done! Great step 🌿',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.w800,
              color: isDark ? Colors.white : const Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            isAr
                ? 'كيف حاسس نفسك بعد التمرين هسي؟'
                : 'How are you feeling after that step?',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              color: isDark
                  ? const Color(0xFFCBD5E1)
                  : const Color(0xFF475569),
            ),
          ),
          const SizedBox(height: 20),

          Row(
            children: [
              _outcomeChip(
                code: 'better',
                label: isAr ? 'أحسن 😌' : 'Better 😌',
                category: category,
                isDark: isDark,
              ),
              const SizedBox(width: 8),
              _outcomeChip(
                code: 'slightly',
                label: isAr ? 'شوية 🙂' : 'A bit 🙂',
                category: category,
                isDark: isDark,
              ),
              const SizedBox(width: 8),
              _outcomeChip(
                code: 'still_tense',
                label: isAr ? 'لسه متوتر' : 'Still tense',
                category: category,
                isDark: isDark,
              ),
            ],
          ),

          if (_postExerciseOutcome == 'still_tense') ...[
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1A2833) : Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: const Color(0xFF0EA5A4).withValues(alpha: 0.4),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    isAr
                        ? 'مافي مشكلة — التوتر مرات بيحتاج مساحة أهدى مع إنسان يسمعك.'
                        : 'That is completely okay — sometimes talking to someone helps most.',
                    style: const TextStyle(fontSize: 14, height: 1.5),
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    onPressed: () {
                      ref
                          .read(musaidServiceProvider)
                          .logConversionClick('booking');
                      context.push(AppRoutes.therapists);
                    },
                    icon: const Icon(Icons.calendar_month_rounded),
                    label: Text(
                      isAr
                          ? (isAppleCoachingBuild
                                ? 'احجز مع مرشد معتمد'
                                : 'احجز مع أخصائي')
                          : (isAppleCoachingBuild
                                ? 'Book a certified coach'
                                : 'Book a specialist'),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 24),
          OutlinedButton(
            onPressed: () => context.pop(),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: Text(isAr ? 'العودة للرئيسية' : 'Back to Home'),
          ),
        ],
      ),
    );
  }

  Widget _outcomeChip({
    required String code,
    required String label,
    required MusaidCategory category,
    required bool isDark,
  }) {
    final selected = _postExerciseOutcome == code;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () {
          setState(() => _postExerciseOutcome = code);
          ref.read(musaidServiceProvider).submitPostExerciseOutcome(
            category: category,
            outcome: code,
          );
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.primary
                : (isDark ? const Color(0xFF1A2833) : Colors.white),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected
                  ? AppColors.primary
                  : (isDark
                        ? const Color(0xFF334155)
                        : const Color(0xFFCBD5E1)),
            ),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 13,
              color: selected
                  ? Colors.white
                  : (isDark ? Colors.white : const Color(0xFF0F172A)),
            ),
          ),
        ),
      ),
    );
  }
}
