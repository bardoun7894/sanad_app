import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/soft_glass_tokens.dart';
import '../../../core/services/sanad_sound_service.dart';
import '../../../core/l10n/arabic_plurals.dart';
import '../../../core/l10n/language_provider.dart';
import '../models/psychological_test.dart';
import '../providers/content_provider.dart';
import 'test_intro_screen.dart';
import '../../../core/widgets/glass_card.dart';
import '../../../core/widgets/sanad_glass_background.dart';
import '../../../core/widgets/loading_state_widget.dart';
import '../../../core/widgets/error_state_widget.dart';
import '../../../core/widgets/empty_state_widget.dart';
import '../../subscription/providers/feature_gating_provider.dart';
import '../../subscription/widgets/paywall_overlay.dart';

class PsychologicalTestsScreen extends ConsumerWidget {
  const PsychologicalTestsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final s = ref.watch(stringsProvider);
    final lang = ref.watch(languageProvider).language;
    final testsAsync = ref.watch(psychTestsProvider);
    final hasAccess = ref.watch(isFeatureAccessibleProvider('psychological_tests'));

    if (!hasAccess) {
      return Scaffold(
        extendBodyBehindAppBar: true,
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: Text(
            s.psychologicalTests,
            style: AppTypography.displayMedium.copyWith(
              color: isDark ? Colors.white : AppColors.textPrimary,
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
          centerTitle: true,
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
        ),
        body: SanadGlassBackground(
          child: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: GlassCard(
                  borderRadius: 24,
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(22),
                        ),
                        child: const Icon(
                          Icons.lock_outline_rounded,
                          size: 34,
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        s.subscriptionRequired,
                        style: AppTypography.headingSmall.copyWith(
                          color: isDark ? Colors.white : AppColors.textPrimary,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        s.psychTestsRequireSubscription,
                        style: AppTypography.bodySmall.copyWith(
                          color: AppColors.textSecondary,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 24),
                      ElevatedButton(
                        onPressed: () => showPaywallOverlay(
                          context,
                          featureName: s.psychologicalTests,
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(999),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 32,
                            vertical: 14,
                          ),
                        ),
                        child: Text(s.upgradeToPremium),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(
          s.psychologicalTests,
          style: AppTypography.displayMedium.copyWith(
            color: isDark ? Colors.white : AppColors.textPrimary,
            fontSize: 20,
            fontWeight: FontWeight.w800,
          ),
        ),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      body: SanadGlassBackground(
        child: SafeArea(
          child: testsAsync.when(
            loading: () => LoadingStateWidget(message: s.loadingContent),
            error: (e, _) => ErrorStateWidget(
              message: s.errorLoadingData,
              retryLabel: s.retry,
              onRetry: () => ref.invalidate(psychTestsProvider),
            ),
            data: (tests) {
              if (tests.isEmpty) {
                return EmptyStateWidget(
                  icon: Icons.assignment_outlined,
                  message: s.noContentYet,
                  description: s.contentComingSoon,
                  iconColor: AppColors.primary,
                );
              }
              return RefreshIndicator(
                color: AppColors.primary,
                onRefresh: () async => ref.invalidate(psychTestsProvider),
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                  itemCount: tests.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 14),
                  itemBuilder: (context, index) => _buildTestCard(
                    context,
                    ref,
                    tests[index],
                    index,
                    isDark,
                    lang,
                    s,
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  // Alternating Teal and warm Terracotta accents (Page 9 Soft Glass spec).
  Color _getTestAccentColor(
    String type,
    int index,
    SoftGlassTokens tokens,
  ) {
    if (type == 'anxiety') return const Color(0xFFEA6A3D);
    return index.isOdd ? const Color(0xFFEA6A3D) : tokens.tealPrimary;
  }

  Widget _buildTestCard(
    BuildContext context,
    WidgetRef ref,
    PsychologicalTest test,
    int index,
    bool isDark,
    AppLanguage lang,
    S s,
  ) {
    final tokens = SoftGlassTokens.of(context);
    final accentColor = _getTestAccentColor(test.type, index, tokens);
    final isArabic = lang == AppLanguage.arabic;
    final title = isArabic ? test.title : test.titleEn;
    final description = isArabic ? test.description : test.descriptionEn;

    final titleColor = isDark ? Colors.white : AppColors.textPrimary;
    final subtitleColor = isDark
        ? Colors.white.withValues(alpha: 0.72)
        : AppColors.textSecondary;
    final badgeColor = isDark
        ? Colors.white.withValues(alpha: 0.65)
        : AppColors.textSecondary;

    void openIntro() {
      ref.read(sanadSoundServiceProvider).play(SanadSoundCue.tap);
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => TestIntroScreen(test: test),
        ),
      );
    }

    return GlassCard(
      borderRadius: 22,
      padding: const EdgeInsets.all(18),
      onTap: openIntro,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: isDark ? 0.22 : 0.12),
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(
                    color: accentColor.withValues(alpha: 0.25),
                  ),
                ),
                child: Icon(
                  Icons.assignment_outlined,
                  color: accentColor,
                  size: 24,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTypography.headingSmall.copyWith(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: titleColor,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      description,
                      style: AppTypography.bodySmall.copyWith(
                        color: subtitleColor,
                        height: 1.4,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _buildBadge(
                Icons.timer_outlined,
                ArabicPlurals.minutes(
                  test.durationMinutes,
                  isArabic: isArabic,
                ),
                badgeColor,
              ),
              const SizedBox(width: 12),
              _buildBadge(
                Icons.format_list_numbered_rounded,
                ArabicPlurals.questions(
                  test.questionsCount,
                  isArabic: isArabic,
                ),
                badgeColor,
              ),
              const Spacer(),
              ElevatedButton(
                onPressed: openIntro,
                style: ElevatedButton.styleFrom(
                  backgroundColor: accentColor,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(999),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 10,
                  ),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  s.startTest,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBadge(IconData icon, String text, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 4),
        Text(
          text,
          style: TextStyle(
            color: color,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
