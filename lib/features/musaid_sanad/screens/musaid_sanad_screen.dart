import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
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
import '../widgets/musaid_mascot.dart';
import '../widgets/musaid_safety_view.dart';
import 'musaid_ai_chat_screen.dart';

enum _MusaidStage {
  listening,
  subCards,
  searching,
  guidance,
  celebration,
  safety,
  aiChat,
}

/// Full Musaid Sanad («مساعد سند») guided assistant screen.
/// Hybrid architecture:
/// - Pre-built 3-level guided cards cost 0 AI tokens & are unlimited for everyone.
/// - Every level includes two fixed exits: «أكتب بنفسي» (AI chat view) and
///   «أكلم فريق دعم سند» (direct Sanad Support chat).
/// - Free-text input opens a dedicated real Gemini AI chat view with the
///   animated Musaid mascot, server-enforced Free/Premium daily limits (7/15),
///   and privacy-safe crisis interception.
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
  final TextEditingController _chatInputController = TextEditingController();
  final ScrollController _chatScrollController = ScrollController();
  final FocusNode _chatFocusNode = FocusNode();

  _MusaidStage _stage = _MusaidStage.listening;
  MusaidSuggestion? _selectedLevel1;
  MusaidSubCard? _selectedLevel2;
  MusaidSubCard? _selectedLevel3;
  MusaidGuidanceResult? _result;
  bool? _helpfulVote;
  String? _postExerciseOutcome;
  int _usedAiToday = 0;
  int? _serverDailyLimit;
  bool _initialHandled = false;

  // Real Gemini multi-turn chat state
  final List<MusaidChatMessage> _chatMessages = [];
  bool _isAiChatTyping = false;
  bool _chatQuotaExceeded = false;
  bool _chatMonthlyCapReached = false;
  bool _chatAwardedFirstUseCoin = false;

  @override
  void initState() {
    super.initState();
    _loadDailyUsage();
    WidgetsBinding.instance.addPostFrameCallback((_) => _handleInitialArgs());
  }

  @override
  void dispose() {
    _inputController.dispose();
    _chatInputController.dispose();
    _chatScrollController.dispose();
    _chatFocusNode.dispose();
    super.dispose();
  }

  Future<void> _loadDailyUsage() async {
    final userId = ref.read(authProvider).user?.uid;
    final count = await ref
        .read(musaidServiceProvider)
        .getDailyChatUsageCount(userId);
    if (mounted) {
      setState(() => _usedAiToday = count);
    }
  }

  String _resolveDisplayUserName(bool isAr) {
    final profile = ref.read(profileProvider).user;
    final auth = ref.read(authProvider);
    final candidate = (profile?.name ?? auth.user?.displayName ?? '').trim();
    if (candidate.isNotEmpty) return candidate;
    return isAr ? 'أنت' : 'You';
  }

  void _scrollChatToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_chatScrollController.hasClients) return;
      _chatScrollController.animateTo(
        _chatScrollController.position.maxScrollExtent + 120,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOut,
      );
    });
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
    final populatedLevel2 = suggestion.activePopulatedSubCards;
    if (populatedLevel2.isNotEmpty) {
      setState(() {
        _selectedLevel1 = suggestion;
        _selectedLevel2 = null;
        _selectedLevel3 = null;
        _result = null;
        _helpfulVote = null;
        _postExerciseOutcome = null;
        _stage = _MusaidStage.subCards;
      });
      return;
    }

    final config =
        ref.read(musaidConfigProvider).valueOrNull ?? MusaidConfig.defaults();
    final userId = ref.read(authProvider).user?.uid;

    setState(() {
      _selectedLevel1 = suggestion;
      _selectedLevel2 = null;
      _selectedLevel3 = null;
      _stage = _MusaidStage.searching;
      _helpfulVote = null;
      _postExerciseOutcome = null;
    });

    final appLocale = ref.read(languageProvider).language.code;
    await Future<void>.delayed(const Duration(milliseconds: 350));
    final result = await ref
        .read(musaidServiceProvider)
        .resolveSuggestionTap(
          suggestion: suggestion,
          config: config,
          userId: userId,
          locale: appLocale,
        );

    if (!mounted) return;
    setState(() {
      _result = result;
      _stage = result.isDanger ? _MusaidStage.safety : _MusaidStage.guidance;
    });
  }

  Future<void> _onSelectLevel2(MusaidSubCard level2Card) async {
    final parent = _selectedLevel1;
    if (parent == null) return;

    final populatedLevel3 = level2Card.activePopulatedChildren;
    if (populatedLevel3.isNotEmpty) {
      setState(() {
        _selectedLevel2 = level2Card;
        _selectedLevel3 = null;
        _stage = _MusaidStage.subCards;
      });
      return;
    }

    await _resolveLeafSubCard(parent: parent, leafCard: level2Card, isLevel3: false);
  }

  Future<void> _onSelectLevel3(MusaidSubCard level3Card) async {
    final parent = _selectedLevel1;
    if (parent == null) return;
    await _resolveLeafSubCard(parent: parent, leafCard: level3Card, isLevel3: true);
  }

  Future<void> _resolveLeafSubCard({
    required MusaidSuggestion parent,
    required MusaidSubCard leafCard,
    required bool isLevel3,
  }) async {
    final config =
        ref.read(musaidConfigProvider).valueOrNull ?? MusaidConfig.defaults();
    final userId = ref.read(authProvider).user?.uid;

    setState(() {
      if (isLevel3) {
        _selectedLevel3 = leafCard;
      } else {
        _selectedLevel2 = leafCard;
        _selectedLevel3 = null;
      }
      _stage = _MusaidStage.searching;
      _helpfulVote = null;
      _postExerciseOutcome = null;
    });

    final appLocale = ref.read(languageProvider).language.code;
    await Future<void>.delayed(const Duration(milliseconds: 280));
    final result = await ref
        .read(musaidServiceProvider)
        .resolveSubCardLeaf(
          parentSuggestion: parent,
          leafCard: leafCard,
          config: config,
          userId: userId,
          locale: appLocale,
        );

    if (!mounted) return;
    setState(() {
      _result = result;
      _stage = result.isDanger ? _MusaidStage.safety : _MusaidStage.guidance;
    });
  }

  void _stepBackSubCards() {
    if (_stage == _MusaidStage.guidance) {
      if (_selectedLevel3 != null && _selectedLevel2 != null) {
        setState(() {
          _selectedLevel3 = null;
          _result = null;
          _stage = _MusaidStage.subCards;
        });
        return;
      }
      if (_selectedLevel2 != null && _selectedLevel1 != null) {
        setState(() {
          _selectedLevel2 = null;
          _result = null;
          _stage = _MusaidStage.subCards;
        });
        return;
      }
      _resetToListening();
      return;
    }

    if (_selectedLevel2 != null) {
      setState(() {
        _selectedLevel2 = null;
        _selectedLevel3 = null;
      });
    } else {
      _resetToListening();
    }
  }

  /// Opens the dedicated AI free-text chat in a NEW WINDOW («أكتب بنفسي»).
  /// Preserves the user's current card level underneath when pressing Back,
  /// and resets to Level 1 if the user taps «الرجوع للرئيسية».
  Future<void> _openAiChatView({String? initialPrompt}) async {
    final resetToHome = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => MusaidAiChatScreen(initialPrompt: initialPrompt),
      ),
    );
    if (!mounted) return;
    await _loadDailyUsage();
    if (!mounted) return;
    if (resetToHome == true) {
      _resetToListening();
    }
  }

  void _openSanadSupport() {
    ref.read(musaidServiceProvider).logConversionClick('support_chat');
    context.push(AppRoutes.userSupportChat);
  }

  Future<void> _onSubmitFreeText({String? overrideText}) async {
    final raw = (overrideText ?? _inputController.text).trim();
    if (raw.isEmpty || _isAiChatTyping) return;

    if (overrideText == null) {
      _inputController.clear();
      await _openAiChatView(initialPrompt: raw);
      return;
    }

    final config =
        ref.read(musaidConfigProvider).valueOrNull ?? MusaidConfig.defaults();
    final auth = ref.read(authProvider);
    final isPremium = ref.read(isPremiumProvider);
    final isAr = ref.read(languageProvider).language == AppLanguage.arabic;
    final userName = _resolveDisplayUserName(isAr);

    // Snapshot previous conversation history before appending the new turn
    final previousHistory = _chatMessages
        .where((m) => !m.isError)
        .toList(growable: false);

    _chatInputController.clear();

    setState(() {
      _stage = _MusaidStage.aiChat;
      _isAiChatTyping = true;
      _chatQuotaExceeded = false;
      _chatMonthlyCapReached = false;
      _chatMessages.add(
        MusaidChatMessage(
          role: 'user',
          content: raw,
          timestamp: DateTime.now(),
        ),
      );
    });
    _scrollChatToBottom();

    final turn = await ref
        .read(musaidServiceProvider)
        .sendFreeTextChatMessage(
          rawInput: raw,
          history: previousHistory,
          config: config,
          userId: auth.user?.uid,
          userName: userName,
          isPremium: isPremium,
          isArabic: isAr,
        );

    if (!mounted) return;

    if (turn.isDanger) {
      setState(() {
        _isAiChatTyping = false;
        _stage = _MusaidStage.safety;
      });
      return;
    }

    setState(() {
      _isAiChatTyping = false;
      if (turn.usedToday > 0 || turn.quotaExceeded) {
        _usedAiToday = turn.usedToday;
      }
      if (turn.dailyLimit > 0) {
        _serverDailyLimit = turn.dailyLimit;
      }
      if (turn.awardedFirstUseCoin) {
        _chatAwardedFirstUseCoin = true;
      }

      if (turn.quotaExceeded) {
        _chatQuotaExceeded = true;
      } else if (turn.monthlyCapReached) {
        _chatMonthlyCapReached = true;
      } else if (turn.errorMessage != null && turn.errorMessage!.isNotEmpty) {
        _chatMessages.add(
          MusaidChatMessage(
            role: 'assistant',
            content: turn.errorMessage!,
            timestamp: DateTime.now(),
            isError: true,
          ),
        );
      } else if (turn.reply.isNotEmpty) {
        _chatMessages.add(
          MusaidChatMessage(
            role: 'assistant',
            content: turn.reply,
            timestamp: DateTime.now(),
          ),
        );
      }
    });
    _scrollChatToBottom();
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
      _selectedLevel1 = null;
      _selectedLevel2 = null;
      _selectedLevel3 = null;
      _result = null;
      _helpfulVote = null;
      _postExerciseOutcome = null;
      _isAiChatTyping = false;
      _chatQuotaExceeded = false;
      _chatMonthlyCapReached = false;
      _chatMessages.clear();
      _inputController.clear();
      _chatInputController.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final config =
        ref.watch(musaidConfigProvider).valueOrNull ?? MusaidConfig.defaults();
    final isAr = ref.watch(languageProvider).language == AppLanguage.arabic;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isPremium = ref.watch(isPremiumProvider);
    final gender = ref.watch(profileProvider).user?.gender;
    final tokens = SoftGlassTokens.of(context);

    final configDailyLimit = isPremium
        ? config.premiumDailyChatLimit
        : config.freeDailyChatLimit;
    final dailyLimit = _serverDailyLimit ?? configDailyLimit;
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
                isAr ? 'الرجوع للرئيسية' : 'Back to Home',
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
          bottom: !(_stage == _MusaidStage.listening ||
              _stage == _MusaidStage.subCards ||
              _stage == _MusaidStage.guidance),
          child: Column(
            children: [
              Expanded(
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
                      gender: gender,
                    ),
                    _MusaidStage.subCards => _buildSubCardsStage(
                      context,
                      isAr: isAr,
                      isDark: isDark,
                      gender: gender,
                    ),
                    _MusaidStage.searching => _buildSearchingStage(
                      isAr,
                      isDark,
                      gender,
                    ),
                    _MusaidStage.guidance => _buildGuidanceStage(
                      context,
                      isAr: isAr,
                      isDark: isDark,
                      isPremium: isPremium,
                      gender: gender,
                    ),
                    _MusaidStage.celebration => _buildCelebrationStage(
                      context,
                      config: config,
                      isAr: isAr,
                      isDark: isDark,
                      isPremium: isPremium,
                      gender: gender,
                    ),
                    _MusaidStage.safety => MusaidSafetyView(isArabic: isAr),
                    _MusaidStage.aiChat => _buildAiChatStage(
                      context,
                      config: config,
                      isAr: isAr,
                      isDark: isDark,
                      remainingAi: remainingAi,
                      dailyLimit: dailyLimit,
                      isPremium: isPremium,
                    ),
                  },
                ),
              ),
              if (_stage == _MusaidStage.listening ||
                  _stage == _MusaidStage.subCards ||
                  _stage == _MusaidStage.guidance)
                _buildPinnedFixedExitsBar(
                  context,
                  isAr: isAr,
                  isDark: isDark,
                ),
            ],
          ),
        ),
      ),
    );
  }

  String _adapt(String text, bool isAr, String? gender) =>
      isAr ? MusaidGenderText.adapt(text, gender: gender) : text;

  // ── Stage 2: Listening & Suggestions ──────────────────────────────────────

  Widget _buildListeningStage(
    BuildContext context, {
    required MusaidConfig config,
    required bool isAr,
    required bool isDark,
    required int remainingAi,
    required int dailyLimit,
    required bool isPremium,
    required String? gender,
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
            _adapt(config.question(isAr), isAr, gender),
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
                  _adapt(config.privacyLine(isAr), isAr, gender),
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

          // Free-text AI chat input box (max 600 chars, NO voice mic button)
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
                  maxLength: 600,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _onSubmitFreeText(),
                  decoration: InputDecoration(
                    hintText: _adapt(config.placeholder(isAr), isAr, gender),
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
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0EA5A4).withValues(
                      alpha: isDark ? 0.14 : 0.08,
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.auto_awesome_rounded,
                        size: 15,
                        color: Color(0xFF0EA5A4),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          isAr
                              ? 'البطاقات الجاهزة مجانية وبلا حدود · المحادثة الذكية المباشرة متاحة ضمن حدك اليومي'
                              : 'Pre-built cards are always free & unlimited · Live AI chat is available within your daily usage limit',
                          style: TextStyle(
                            fontSize: 11,
                            height: 1.35,
                            fontWeight: FontWeight.w600,
                            color: isDark
                                ? const Color(0xFF99F6E4)
                                : const Color(0xFF0F766E),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    ElevatedButton.icon(
                      key: const ValueKey('musaid_send_button'),
                      onPressed: _onSubmitFreeText,
                      icon: const Icon(Icons.arrow_upward_rounded, size: 17),
                      label: Text(isAr ? 'اسأل مساعد سند' : 'Ask Musaid'),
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
                          _adapt(suggestion.title(isAr), isAr, gender),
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

          if (remainingAi == 0) ...[
            const SizedBox(height: 18),
            _buildAiQuotaBanner(
              context,
              config: config,
              isAr: isAr,
              isDark: isDark,
              isPremium: isPremium,
              monthlyCapReached: false,
              showQuickCardsButton: false,
            ),
          ],
        ],
      ),
    );
  }

  /// Pinned bottom container housing the two fixed exits at EVERY level
  /// (Level 1, Level 2, Level 3, and Final Guidance card) so they never
  /// scroll off-screen.
  Widget _buildPinnedFixedExitsBar(
    BuildContext context, {
    required bool isAr,
    required bool isDark,
  }) {
    return Container(
      key: const ValueKey('musaid_pinned_fixed_exits_bar'),
      decoration: BoxDecoration(
        color: isDark
            ? const Color(0xFF0E1821).withValues(alpha: 0.96)
            : Colors.white.withValues(alpha: 0.96),
        border: Border(
          top: BorderSide(
            color: isDark
                ? const Color(0xFF223442)
                : const Color(0xFFD6E9E8),
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.24 : 0.06),
            blurRadius: 14,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(16, 10, 16, 12),
        child: _buildFixedExitsSection(
          context,
          isAr: isAr,
          isDark: isDark,
        ),
      ),
    );
  }

  /// Two fixed exits shown at EVERY level of the 3-level card journey:
  /// 1) «أكتب بنفسي» -> opens free-text AI chat in a new view
  /// 2) «أكلم فريق دعم سند» -> opens Sanad Support chat directly
  Widget _buildFixedExitsSection(
    BuildContext context, {
    required bool isAr,
    required bool isDark,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Material(
                color: isDark ? const Color(0xFF15242C) : Colors.white,
                borderRadius: BorderRadius.circular(16),
                child: InkWell(
                  key: const ValueKey('musaid_exit_write_myself'),
                  borderRadius: BorderRadius.circular(16),
                  onTap: _openAiChatView,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 13,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: const Color(0xFF0EA5A4).withValues(alpha: 0.45),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.edit_note_rounded,
                          size: 19,
                          color: Color(0xFF0EA5A4),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            isAr ? 'أكتب بنفسي' : 'Write myself',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: isDark
                                  ? const Color(0xFF99F6E4)
                                  : const Color(0xFF0F766E),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Material(
                color: isDark
                    ? const Color(0xFF1A2833)
                    : const Color(0xFFF0FDFA),
                borderRadius: BorderRadius.circular(16),
                child: InkWell(
                  key: const ValueKey('musaid_exit_talk_support'),
                  borderRadius: BorderRadius.circular(16),
                  onTap: _openSanadSupport,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 13,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: AppColors.primary.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.support_agent_rounded,
                          size: 19,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            isAr ? 'أكلم فريق دعم سند' : 'Talk to Sanad Support',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: isDark
                                  ? Colors.white
                                  : const Color(0xFF0F172A),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ── Stage 2b: Guided Sub-Cards (Level 2 & Level 3 — 0 AI Tokens) ─────────

  Widget _buildSubCardsStage(
    BuildContext context, {
    required bool isAr,
    required bool isDark,
    required String? gender,
  }) {
    final l1 = _selectedLevel1;
    if (l1 == null) return const SizedBox.shrink();

    final l2 = _selectedLevel2;
    final isLevel3 = l2 != null;
    final currentCards = isLevel3
        ? l2.activePopulatedChildren
        : l1.activePopulatedSubCards;
    final stepNumber = isLevel3 ? 3 : 2;

    return SingleChildScrollView(
      key: ValueKey('stage_subcards_level_$stepNumber'),
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Back + step progress row
          Row(
            children: [
              TextButton.icon(
                key: const ValueKey('musaid_subcards_back_button'),
                onPressed: _stepBackSubCards,
                icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 15),
                label: Text(isAr ? 'رجوع' : 'Back'),
                style: TextButton.styleFrom(
                  foregroundColor: isDark
                      ? const Color(0xFFCBD5E1)
                      : const Color(0xFF475569),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF0EA5A4).withValues(
                    alpha: isDark ? 0.18 : 0.10,
                  ),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  isAr ? 'الخطوة $stepNumber من 3' : 'Step $stepNumber of 3',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: isDark
                        ? const Color(0xFF99F6E4)
                        : const Color(0xFF0F766E),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 6),

          // Compact mascot + selected path breadcrumb card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF15242C) : Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isDark
                    ? const Color(0xFF28434A)
                    : const Color(0xFFCDE6E5),
              ),
            ),
            child: Row(
              children: [
                const MusaidMascot(
                  state: MusaidMascotState.listening,
                  size: 62,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            _adapt(l1.title(isAr), isAr, gender),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF0EA5A4),
                            ),
                          ),
                          if (isLevel3) ...[
                            Icon(
                              isAr
                                  ? Icons.chevron_left_rounded
                                  : Icons.chevron_right_rounded,
                              size: 14,
                              color: const Color(0xFF0EA5A4),
                            ),
                            Text(
                              _adapt(l2.title(isAr), isAr, gender),
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF0EA5A4),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        isLevel3
                            ? (isAr
                                  ? 'اختار الأقرب ليك عشان نعرض ليك الشرح والخطوة الأنسب:'
                                  : 'Pick what fits best to view your tailored guide:')
                            : (isAr
                                  ? 'حدّد أكتر عشان أوجهك بدقة (مجاني وفوري):'
                                  : 'Narrow it down so I can guide you better (always free):'),
                        style: TextStyle(
                          fontSize: 14.5,
                          height: 1.45,
                          fontWeight: FontWeight.w700,
                          color: isDark
                              ? Colors.white
                              : const Color(0xFF0F172A),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Sub-cards list (up to 4 or all active populated sub-cards)
          ...currentCards.map((subCard) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Material(
                color: isDark ? const Color(0xFF1A2833) : Colors.white,
                borderRadius: BorderRadius.circular(16),
                child: InkWell(
                  key: ValueKey('musaid_subcard_${subCard.id}'),
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => isLevel3
                      ? _onSelectLevel3(subCard)
                      : _onSelectLevel2(subCard),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 15,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isDark
                            ? const Color(0xFF28434A)
                            : const Color(0xFFD6E9E8),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(
                            alpha: isDark ? 0.14 : 0.03,
                          ),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: const Color(0xFF0EA5A4).withValues(
                              alpha: isDark ? 0.18 : 0.10,
                            ),
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: Icon(
                            isLevel3
                                ? Icons.auto_stories_rounded
                                : (isAr
                                      ? Icons.subdirectory_arrow_left_rounded
                                      : Icons.subdirectory_arrow_right_rounded),
                            size: 18,
                            color: const Color(0xFF0EA5A4),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            _adapt(subCard.title(isAr), isAr, gender),
                            style: TextStyle(
                              fontSize: 14.5,
                              height: 1.4,
                              fontWeight: FontWeight.w700,
                              color: isDark
                                  ? Colors.white
                                  : const Color(0xFF0F172A),
                            ),
                          ),
                        ),
                        Icon(
                          Icons.arrow_forward_ios_rounded,
                          size: 15,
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

          const SizedBox(height: 8),
        ],
      ),
    );
  }

  // ── Stage 3: Searching / Thinking ─────────────────────────────────────────

  Widget _buildSearchingStage(bool isAr, bool isDark, String? gender) {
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
              _adapt(
                isAr
                    ? 'بيجهز ليك خطوة هادية هسي...'
                    : 'Finding the calmest next step for you...',
                isAr,
                gender,
              ),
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
    required String? gender,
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
          if (_selectedLevel2 != null || _selectedLevel3 != null) ...[
            Row(
              children: [
                TextButton.icon(
                  onPressed: _stepBackSubCards,
                  icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 15),
                  label: Text(isAr ? 'رجوع' : 'Back'),
                  style: TextButton.styleFrom(
                    foregroundColor: isDark
                        ? const Color(0xFFCBD5E1)
                        : const Color(0xFF475569),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    [
                      if (_selectedLevel1 != null)
                        _adapt(_selectedLevel1!.title(isAr), isAr, gender),
                      if (_selectedLevel2 != null)
                        _adapt(_selectedLevel2!.title(isAr), isAr, gender),
                      if (_selectedLevel3 != null)
                        _adapt(_selectedLevel3!.title(isAr), isAr, gender),
                    ].join(' › '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF0EA5A4),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
          ],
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
                  _adapt(result.empathy(isAr), isAr, gender),
                  style: const TextStyle(
                    color: Color(0xFF0EA5A4),
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _adapt(result.summary(isAr), isAr, gender),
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
                    _adapt(result.notice(isAr)!, isAr, gender),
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
                            _adapt(result.primaryStep.title(isAr), isAr, gender),
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 15.5,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            _adapt(
                              result.primaryStep.subtitle(isAr),
                              isAr,
                              gender,
                            ),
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
                                  _adapt(alt.title(isAr), isAr, gender),
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                    color: isDark
                                        ? Colors.white
                                        : const Color(0xFF0F172A),
                                  ),
                                ),
                                Text(
                                  _adapt(alt.subtitle(isAr), isAr, gender),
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
                          _adapt(
                            isAr
                                ? 'لاحظنا إن الإحساس دا تكرر معاك الأسبوع دا. جلسة قصيرة ممكن تفرق معاك شديد.'
                                : 'We noticed this came up several times this week. A short session can make a real difference.',
                            isAr,
                            gender,
                          ),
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

          if (isPremium) ...[
            const SizedBox(height: 14),
            _buildWeeklyPlanCard(
              context,
              category: result.category,
              isAr: isAr,
              isDark: isDark,
              gender: gender,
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

          const SizedBox(height: 16),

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
    required MusaidConfig config,
    required bool isAr,
    required bool isDark,
    required bool isPremium,
    required String? gender,
  }) {
    final result = _result;
    final category = result?.category ?? MusaidCategory.other;
    final positiveOutcome =
        _postExerciseOutcome == 'better' || _postExerciseOutcome == 'slightly';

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
            _adapt(
              isAr ? 'أحسنت! خطوة ممتازة 🌿' : 'Well done! Great step 🌿',
              isAr,
              gender,
            ),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.w800,
              color: isDark ? Colors.white : const Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _adapt(
              isAr
                  ? 'كيف حاسس نفسك بعد التمرين هسي؟'
                  : 'How are you feeling after that step?',
              isAr,
              gender,
            ),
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
                label: _adapt(
                  isAr ? 'لسه متوتر' : 'Still tense',
                  isAr,
                  gender,
                ),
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

          // Positive post-exercise conversion / 7-day Premium plan (Spec 013 lines 75-77)
          if (positiveOutcome) ...[
            const SizedBox(height: 18),
            if (isPremium)
              _buildWeeklyPlanCard(
                context,
                category: category,
                isAr: isAr,
                isDark: isDark,
                gender: gender,
                initiallyExpanded: true,
              )
            else
              Container(
                key: const ValueKey('musaid_post_exercise_upgrade_card'),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: isDark
                        ? const [Color(0xFF152A32), Color(0xFF1A2230)]
                        : const [Color(0xFFECFDF5), Color(0xFFF0F9FF)],
                  ),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: const Color(0xFF0EA5A4).withValues(alpha: 0.4),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.workspace_premium_rounded,
                          color: Color(0xFF0EA5A4),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            MusaidConversionCopy.postExercisePrompt(
                              variant: config.conversionCopyVariant,
                              isArabic: isAr,
                              gender: gender,
                            ),
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                              height: 1.4,
                              color: isDark
                                  ? Colors.white
                                  : const Color(0xFF0F172A),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: () {
                        ref
                            .read(musaidServiceProvider)
                            .logConversionClick(
                              'subscription_variant_${config.conversionCopyVariant}',
                            );
                        context.push(AppRoutes.subscription);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Text(
                        MusaidConversionCopy.ctaLabel(
                          variant: config.conversionCopyVariant,
                          isArabic: isAr,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],

          // 3 optional post-exercise next steps (Spec 013)
          const SizedBox(height: 20),
          Text(
            isAr ? 'خطوات اختيارية لو حابب تكمل' : 'Optional next steps',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 13.5,
              color: isDark
                  ? const Color(0xFFCBD5E1)
                  : const Color(0xFF475569),
            ),
          ),
          const SizedBox(height: 10),
          _nextStepTile(
            key: const ValueKey('musaid_next_journal'),
            icon: Icons.menu_book_rounded,
            label: isAr ? 'كتابة في مذكرتي' : 'Write in My Journal',
            isDark: isDark,
            onTap: () => context.push(AppRoutes.journal),
          ),
          const SizedBox(height: 8),
          _nextStepTile(
            key: const ValueKey('musaid_next_community'),
            icon: Icons.groups_rounded,
            label: isAr
                ? 'مشاركة مجهولة في المجتمع'
                : 'Share Anonymously in Community',
            isDark: isDark,
            onTap: () => context.push(AppRoutes.community),
          ),
          const SizedBox(height: 8),
          _nextStepTile(
            key: const ValueKey('musaid_next_support'),
            icon: Icons.support_agent_rounded,
            label: isAr ? 'الكلام مع دعم سند' : 'Talk to Sanad Support',
            isDark: isDark,
            onTap: () => context.push(AppRoutes.userSupportChat),
          ),

          const SizedBox(height: 24),
          OutlinedButton(
            onPressed: () => context.pop(),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: Text(isAr ? 'الرجوع للرئيسية' : 'Back to Home'),
          ),
        ],
      ),
    );
  }

  Widget _nextStepTile({
    required Key key,
    required IconData icon,
    required String label,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return Material(
      color: isDark ? const Color(0xFF1A2833) : Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        key: key,
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isDark
                  ? const Color(0xFF28434A)
                  : const Color(0xFFE2E8F0),
            ),
          ),
          child: Row(
            children: [
              Icon(icon, size: 19, color: const Color(0xFF0EA5A4)),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                    color: isDark ? Colors.white : const Color(0xFF0F172A),
                  ),
                ),
              ),
              Icon(
                Icons.arrow_forward_ios_rounded,
                size: 13,
                color: isDark
                    ? const Color(0xFF64748B)
                    : const Color(0xFF94A3B8),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildWeeklyPlanCard(
    BuildContext context, {
    required MusaidCategory category,
    required bool isAr,
    required bool isDark,
    required String? gender,
    bool initiallyExpanded = false,
  }) {
    final days = MusaidWeeklyPlan.forCategory(category);
    return Container(
      key: const ValueKey('musaid_weekly_plan_card'),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF15242C) : const Color(0xFFF0FDFA),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFF0EA5A4).withValues(alpha: 0.4),
        ),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: initiallyExpanded,
          leading: const Icon(
            Icons.calendar_view_week_rounded,
            color: Color(0xFF0EA5A4),
          ),
          title: Text(
            isAr ? 'خطتك المخصصة لـ 7 أيام (بريميوم)' : 'Your 7-Day Guided Plan (Premium)',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 14,
              color: isDark ? Colors.white : const Color(0xFF0F172A),
            ),
          ),
          subtitle: Text(
            isAr
                ? 'خطوة يومية قصيرة داخل سند للمتابعة الهادئة'
                : 'One short daily step inside Sanad to keep your momentum',
            style: TextStyle(
              fontSize: 12,
              color: isDark
                  ? const Color(0xFF94A3B8)
                  : const Color(0xFF475569),
            ),
          ),
          childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          children: days.map((d) {
            return ListTile(
              dense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 6),
              leading: CircleAvatar(
                radius: 14,
                backgroundColor: const Color(0xFF0EA5A4).withValues(alpha: 0.16),
                child: Text(
                  '${d.day}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F766E),
                  ),
                ),
              ),
              title: Text(
                _adapt(d.title(isAr), isAr, gender),
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  color: isDark ? Colors.white : const Color(0xFF0F172A),
                ),
              ),
              subtitle: Text(
                _adapt(d.subtitle(isAr), isAr, gender),
                style: TextStyle(
                  fontSize: 11.5,
                  color: isDark
                      ? const Color(0xFF94A3B8)
                      : const Color(0xFF64748B),
                ),
              ),
              trailing: const Icon(Icons.chevron_right_rounded, size: 18),
              onTap: () => context.push(d.route),
            );
          }).toList(),
        ),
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

  // ── Stage 6: Real Gemini AI Chat (Free Text) ──────────────────────────────

  Widget _buildAiChatStage(
    BuildContext context, {
    required MusaidConfig config,
    required bool isAr,
    required bool isDark,
    required int remainingAi,
    required int dailyLimit,
    required bool isPremium,
  }) {
    final userName = _resolveDisplayUserName(isAr);
    final assistantLabel = config.title(isAr);
    final hasAssistantReply = _chatMessages.any((m) => !m.isUser && !m.isError);
    final mascotState = _isAiChatTyping
        ? MusaidMascotState.searching
        : (hasAssistantReply
              ? MusaidMascotState.guidance
              : MusaidMascotState.listening);
    final inputBlocked =
        _isAiChatTyping || _chatQuotaExceeded || _chatMonthlyCapReached;

    return Column(
      key: const ValueKey('stage_ai_chat'),
      children: [
        // Compact animated mascot header + remaining messages pill
        Container(
          margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF15242C) : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isDark
                  ? const Color(0xFF28434A)
                  : const Color(0xFFCDE6E5),
            ),
          ),
          child: Row(
            children: [
              MusaidMascot(state: mascotState, size: 64),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      assistantLabel,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: isDark ? Colors.white : const Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _isAiChatTyping
                          ? (isAr
                                ? 'يفكر ويكتب ردك الآن...'
                                : 'Thinking and writing your reply...')
                          : (isAr
                                ? 'محادثة خاصة بالذكاء الاصطناعي · خصوصيتك محفوظة'
                                : 'Private AI chat · Your privacy is protected'),
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: _isAiChatTyping
                            ? const Color(0xFF0EA5A4)
                            : (isDark
                                  ? const Color(0xFF94A3B8)
                                  : const Color(0xFF64748B)),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                key: const ValueKey('musaid_chat_quota_pill'),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF0EA5A4).withValues(
                    alpha: isDark ? 0.18 : 0.10,
                  ),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  isAr ? '$remainingAi/$dailyLimit' : '$remainingAi/$dailyLimit',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: isDark
                        ? const Color(0xFF99F6E4)
                        : const Color(0xFF0F766E),
                  ),
                ),
              ),
            ],
          ),
        ),

        if (_chatAwardedFirstUseCoin)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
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
                    size: 16,
                    color: Color(0xFFD97706),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    isAr
                        ? 'مكافأة أول استخدام: +1 عملة ذهبية!'
                        : 'First-use reward: +1 gold coin!',
                    style: const TextStyle(
                      color: Color(0xFF92400E),
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ),

        // Chat message list
        Expanded(
          child: ListView.builder(
            controller: _chatScrollController,
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            itemCount: _chatMessages.length + (_isAiChatTyping ? 1 : 0),
            itemBuilder: (context, index) {
              if (_isAiChatTyping && index == _chatMessages.length) {
                return _buildAiTypingBubble(
                  assistantLabel: assistantLabel,
                  isAr: isAr,
                  isDark: isDark,
                );
              }
              final msg = _chatMessages[index];
              return _buildAiChatBubble(
                message: msg,
                senderLabel: msg.isUser ? userName : assistantLabel,
                isDark: isDark,
              );
            },
          ),
        ),

        // Quota exceeded or monthly cap banner
        if (_chatQuotaExceeded || _chatMonthlyCapReached)
          _buildAiQuotaBanner(
            context,
            config: config,
            isAr: isAr,
            isDark: isDark,
            isPremium: isPremium,
            monthlyCapReached: _chatMonthlyCapReached,
          ),

        // Multi-turn composer bar
        Container(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF121D26) : Colors.white,
            border: Border(
              top: BorderSide(
                color: isDark
                    ? const Color(0xFF223442)
                    : const Color(0xFFE2E8F0),
              ),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: TextField(
                  key: const ValueKey('musaid_chat_input_field'),
                  controller: _chatInputController,
                  focusNode: _chatFocusNode,
                  enabled: !inputBlocked,
                  minLines: 1,
                  maxLines: 4,
                  maxLength: 600,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (val) => _onSubmitFreeText(overrideText: val),
                  decoration: InputDecoration(
                    counterText: '',
                    hintText: _chatQuotaExceeded
                        ? (isAr
                              ? 'وصلت لحد الاستخدام اليومي — يمكنك التواصل مع فريق الدعم'
                              : 'Daily usage limit reached — continue with Support')
                        : (isAr
                              ? 'اكتب ردك لمساعد سند...'
                              : 'Reply to Musaid Sanad...'),
                    filled: true,
                    fillColor: isDark
                        ? const Color(0xFF1A2934)
                        : const Color(0xFFF8FAFC),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 11,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(18),
                      borderSide: BorderSide(
                        color: isDark
                            ? const Color(0xFF28434A)
                            : const Color(0xFFCDE6E5),
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(18),
                      borderSide: BorderSide(
                        color: isDark
                            ? const Color(0xFF28434A)
                            : const Color(0xFFCDE6E5),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                height: 46,
                width: 46,
                child: ElevatedButton(
                  key: const ValueKey('musaid_chat_send_button'),
                  onPressed: inputBlocked
                      ? null
                      : () => _onSubmitFreeText(
                          overrideText: _chatInputController.text,
                        ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: isDark
                        ? const Color(0xFF263845)
                        : const Color(0xFFCBD5E1),
                    padding: EdgeInsets.zero,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: const Icon(Icons.arrow_upward_rounded, size: 22),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAiChatBubble({
    required MusaidChatMessage message,
    required String senderLabel,
    required bool isDark,
  }) {
    final isUser = message.isUser;
    final bubbleColor = isUser
        ? AppColors.primary
        : (message.isError
              ? (isDark ? const Color(0xFF3A1D22) : const Color(0xFFFEF2F2))
              : (isDark ? const Color(0xFF15242C) : Colors.white));
    final textColor = isUser
        ? Colors.white
        : (isDark ? Colors.white : const Color(0xFF0F172A));
    final headerColor = isUser
        ? Colors.white.withValues(alpha: 0.85)
        : (message.isError
              ? const Color(0xFFEF4444)
              : const Color(0xFF0EA5A4));

    return Align(
      alignment: isUser
          ? AlignmentDirectional.centerEnd
          : AlignmentDirectional.centerStart,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 340),
        child: Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
          decoration: BoxDecoration(
            color: bubbleColor,
            borderRadius: BorderRadiusDirectional.only(
              topStart: const Radius.circular(18),
              topEnd: const Radius.circular(18),
              bottomStart: Radius.circular(isUser ? 18 : 6),
              bottomEnd: Radius.circular(isUser ? 6 : 18),
            ),
            border: isUser
                ? null
                : Border.all(
                    color: message.isError
                        ? const Color(0xFFFCA5A5)
                        : (isDark
                              ? const Color(0xFF28434A)
                              : const Color(0xFFCDE6E5)),
                  ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.16 : 0.04),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    isUser
                        ? Icons.person_outline_rounded
                        : Icons.auto_awesome_rounded,
                    size: 13,
                    color: headerColor,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    senderLabel,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: headerColor,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              if (isUser || message.isError)
                Text(
                  message.content,
                  style: TextStyle(
                    fontSize: 14.5,
                    height: 1.55,
                    color: textColor,
                    fontWeight: FontWeight.w500,
                  ),
                )
              else
                MarkdownBody(
                  data: message.content,
                  selectable: true,
                  styleSheet: MarkdownStyleSheet(
                    p: TextStyle(
                      fontSize: 14.5,
                      height: 1.65,
                      color: textColor,
                    ),
                    listBullet: TextStyle(
                      fontSize: 14.5,
                      height: 1.6,
                      color: textColor,
                    ),
                    strong: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: textColor,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAiTypingBubble({
    required String assistantLabel,
    required bool isAr,
    required bool isDark,
  }) {
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Container(
        key: const ValueKey('musaid_chat_typing_indicator'),
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF15242C) : Colors.white,
          borderRadius: const BorderRadiusDirectional.only(
            topStart: Radius.circular(18),
            topEnd: Radius.circular(18),
            bottomEnd: Radius.circular(18),
            bottomStart: Radius.circular(6),
          ),
          border: Border.all(
            color: isDark ? const Color(0xFF28434A) : const Color(0xFFCDE6E5),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2.2,
                color: Color(0xFF0EA5A4),
              ),
            ),
            const SizedBox(width: 10),
            Text(
              isAr
                  ? '$assistantLabel بيكتب هسي...'
                  : '$assistantLabel is typing...',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: isDark
                    ? const Color(0xFF99F6E4)
                    : const Color(0xFF0F766E),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAiQuotaBanner(
    BuildContext context, {
    required MusaidConfig config,
    required bool isAr,
    required bool isDark,
    required bool isPremium,
    required bool monthlyCapReached,
    bool showQuickCardsButton = true,
  }) {
    final headline = monthlyCapReached
        ? (isAr
              ? 'نعتذر، المحادثة الذكية متوقفة مؤقتاً هسي 🌿'
              : 'Sorry, AI chat is temporarily paused right now 🌿')
        : (isAr
              ? 'نعتذر منك، وصلت لحد الاستخدام اليومي لمحادثات الذكاء الاصطناعي 🌿'
              : 'We’re sorry — you’ve reached today’s AI chat usage limit 🌿');

    final body = monthlyCapReached
        ? (isAr
              ? 'يسعدنا نكمل معاك الحديث مباشرة مع فريق دعم سند ثيرابي — اضغط على البطاقة دي لفتح الدردشة مع الفريق هسي.'
              : 'You can continue directly with the Sanad Therapy Support team — tap this card to open support chat right now.')
        : (isAr
              ? 'وصلت لحد الاستخدام اليومي لمحادثات الذكاء الاصطناعي. يسعدنا نكمل معاك الحديث هسي مع فريق دعم سند ثيرابي — اضغط على البطاقة دي لفتح الدردشة مباشرة.'
              : 'You have reached today’s AI chat usage limit. Continue chatting with the Sanad Therapy Support team right now — tap this card to open support chat directly.');

    return Padding(
      key: const ValueKey('musaid_chat_quota_banner'),
      padding: showQuickCardsButton
          ? const EdgeInsets.fromLTRB(16, 0, 16, 8)
          : EdgeInsets.zero,
      child: Material(
        color: isDark ? const Color(0xFF15242C) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        elevation: 0,
        child: InkWell(
          key: const ValueKey('musaid_quota_support_card'),
          borderRadius: BorderRadius.circular(18),
          onTap: _openSanadSupport,
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              gradient: LinearGradient(
                begin: AlignmentDirectional.topStart,
                end: AlignmentDirectional.bottomEnd,
                colors: isDark
                    ? [
                        const Color(0xFF132A33),
                        const Color(0xFF172330),
                      ]
                    : [
                        const Color(0xFFF0FDFA),
                        const Color(0xFFFFFFFF),
                      ],
              ),
              border: Border.all(
                color: const Color(0xFF0EA5A4).withValues(alpha: 0.45),
                width: 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF0EA5A4).withValues(
                    alpha: isDark ? 0.14 : 0.08,
                  ),
                  blurRadius: 14,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: const Color(0xFF0EA5A4).withValues(
                          alpha: isDark ? 0.22 : 0.14,
                        ),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        Icons.support_agent_rounded,
                        color: Color(0xFF0EA5A4),
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            headline,
                            style: TextStyle(
                              fontSize: 13.5,
                              height: 1.4,
                              fontWeight: FontWeight.w800,
                              color: isDark
                                  ? Colors.white
                                  : const Color(0xFF0F172A),
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            body,
                            style: TextStyle(
                              fontSize: 12.5,
                              height: 1.5,
                              fontWeight: FontWeight.w500,
                              color: isDark
                                  ? const Color(0xFFCBD5E1)
                                  : const Color(0xFF475569),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.chat_bubble_outline_rounded,
                        color: Colors.white,
                        size: 17,
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          isAr
                              ? 'استكمال الدردشة مع فريق دعم سند ثيرابي'
                              : 'Continue chatting with Sanad Therapy Support',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Icon(
                        Icons.arrow_forward_ios_rounded,
                        color: Colors.white,
                        size: 14,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (showQuickCardsButton)
                      OutlinedButton.icon(
                        onPressed: _resetToListening,
                        icon: const Icon(Icons.home_outlined, size: 15),
                        label: Text(
                          isAr ? 'الرجوع للرئيسية' : 'Back to Home',
                        ),
                      ),
                    if (!isPremium && !monthlyCapReached)
                      OutlinedButton.icon(
                        onPressed: () {
                          ref
                              .read(musaidServiceProvider)
                              .logConversionClick('subscription');
                          context.push(AppRoutes.subscription);
                        },
                        icon: const Icon(
                          Icons.workspace_premium_rounded,
                          size: 15,
                          color: Color(0xFF0EA5A4),
                        ),
                        label: Text(
                          isAr
                              ? 'ترقية لبريميوم لمساحة أكبر'
                              : 'Upgrade to Premium for more',
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

