import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/sanad_motion.dart';
import '../../../core/theme/soft_glass_tokens.dart';
import '../../../core/widgets/glass_card.dart';

const String kChallengeGoldCoinAsset =
    'assets/icons/soft_glass/sanad_gold_coin.svg';
const String kChallengeJournalIconAsset =
    'assets/icons/soft_glass/header_journal.svg';

/// Header row with animated progress ring, +1 gold coin pill, title, and month counter.
class DailyChallengeHeaderRow extends StatelessWidget {
  final double progress;
  final Color accentColor;
  final IconData icon;
  final String eyebrow;
  final String title;
  final String monthProgress;
  final Color primaryText;
  final VoidCallback onOpenBadges;

  const DailyChallengeHeaderRow({
    super.key,
    required this.progress,
    required this.accentColor,
    required this.icon,
    required this.eyebrow,
    required this.title,
    required this.monthProgress,
    required this.primaryText,
    required this.onOpenBadges,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = SoftGlassTokens.of(context);
    return Row(
      children: [
        DailyChallengeProgressRing(
          progress: progress,
          accentColor: accentColor,
          icon: icon,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    eyebrow,
                    style: AppTypography.caption.copyWith(
                      color: tokens.tealPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF59E0B).withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SvgPicture.asset(
                          kChallengeGoldCoinAsset,
                          width: 13,
                          height: 13,
                        ),
                        const SizedBox(width: 3),
                        Text(
                          '+1',
                          style: AppTypography.caption.copyWith(
                            color: const Color(0xFFB45309),
                            fontWeight: FontWeight.w800,
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                title,
                style: AppTypography.labelLarge.copyWith(
                  color: primaryText,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onOpenBadges,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: tokens.tealPrimary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              monthProgress,
              style: AppTypography.caption.copyWith(
                color: tokens.tealDeep,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Info banner showing the 10-hour completion lock countdown.
class DailyChallengeLockBanner extends StatelessWidget {
  final String text;
  final Color primaryText;

  const DailyChallengeLockBanner({
    super.key,
    required this.text,
    required this.primaryText,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = SoftGlassTokens.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: tokens.tealPrimary.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(
            Icons.hourglass_bottom_rounded,
            size: 18,
            color: tokens.tealPrimary,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: AppTypography.caption.copyWith(
                color: primaryText,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Honest self-confirmation checkbox shown once the 10h timer & journal gate pass.
class DailyChallengeConfirmTile extends StatelessWidget {
  final bool value;
  final bool isArabic;
  final Color primaryText;
  final ValueChanged<bool> onChanged;

  const DailyChallengeConfirmTile({
    super.key,
    required this.value,
    required this.isArabic,
    required this.primaryText,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = SoftGlassTokens.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => onChanged(!value),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: value
              ? AppColors.success.withValues(alpha: 0.11)
              : tokens.tealPrimary.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: value
                ? AppColors.success.withValues(alpha: 0.45)
                : tokens.glassBorder,
          ),
        ),
        child: Row(
          children: [
            Checkbox(
              value: value,
              activeColor: AppColors.success,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(5),
              ),
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              visualDensity: VisualDensity.compact,
              onChanged: (v) => onChanged(v ?? false),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                isArabic
                    ? 'أؤكد أنني أتممت تحدي اليوم بصدق'
                    : 'I confirm I truly completed today\'s challenge',
                style: AppTypography.caption.copyWith(
                  color: primaryText,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Amber warning notice for friendly gamification error messages.
class DailyChallengeNoticeBanner extends StatelessWidget {
  final String message;
  final bool isDark;

  const DailyChallengeNoticeBanner({
    super.key,
    required this.message,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF59E0B).withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFFF59E0B).withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.info_outline_rounded,
            size: 16,
            color: Color(0xFFB45309),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: AppTypography.caption.copyWith(
                color: isDark
                    ? const Color(0xFFFDE68A)
                    : const Color(0xFF92400E),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Deep-link gate shown when today's challenge involves journaling.
class DailyChallengeJournalGate extends StatelessWidget {
  final bool isArabic;
  final bool isDark;
  final bool hasVisited;
  final VoidCallback onOpenJournal;

  const DailyChallengeJournalGate({
    super.key,
    required this.isArabic,
    required this.isDark,
    required this.hasVisited,
    required this.onOpenJournal,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = SoftGlassTokens.of(context);
    final primaryText = isDark ? Colors.white : const Color(0xFF0F2933);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: hasVisited
            ? AppColors.success.withValues(alpha: 0.10)
            : tokens.tealPrimary.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: hasVisited
              ? AppColors.success.withValues(alpha: 0.4)
              : tokens.tealPrimary.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        children: [
          SvgPicture.asset(kChallengeJournalIconAsset, width: 26, height: 26),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              hasVisited
                  ? (isArabic
                        ? 'تمت زيارة مذكرتي اليوم بنجاح'
                        : 'Visited My Journal today')
                  : (isArabic
                        ? 'هذا التحدي مرتبط بمذكرتي — افتحها للتدوين أولاً'
                        : 'Linked to My Journal — open it to write first'),
              style: AppTypography.caption.copyWith(
                color: primaryText,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            onPressed: onOpenJournal,
            style: TextButton.styleFrom(
              foregroundColor: tokens.tealPrimary,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              hasVisited
                  ? (isArabic ? 'فتح' : 'Open')
                  : (isArabic ? 'افتح مذكرتي' : 'Open Journal'),
              style: AppTypography.caption.copyWith(
                color: tokens.tealPrimary,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Smoothly animated circular progress ring around the challenge icon.
class DailyChallengeProgressRing extends StatelessWidget {
  final double progress;
  final Color accentColor;
  final IconData icon;

  const DailyChallengeProgressRing({
    super.key,
    required this.progress,
    required this.accentColor,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final target = progress.clamp(0.0, 1.0);
    return SizedBox(
      width: 44,
      height: 44,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(end: target),
        duration: SanadMotion.reduceMotion(context)
            ? Duration.zero
            : SanadMotion.expressive,
        curve: SanadMotion.calmOut,
        builder: (context, animatedValue, _) => Stack(
          alignment: Alignment.center,
          children: [
            CircularProgressIndicator(
              value: animatedValue,
              strokeWidth: 3,
              backgroundColor: accentColor.withValues(alpha: 0.16),
              valueColor: AlwaysStoppedAnimation<Color>(accentColor),
            ),
            Icon(icon, color: accentColor, size: 20),
          ],
        ),
      ),
    );
  }
}

/// Calm skipped-for-today state with one-tap restore (never fakes coin credit).
class SkippedDailyChallengeCard extends StatelessWidget {
  final bool isDark;
  final bool isArabic;
  final VoidCallback onRestore;

  const SkippedDailyChallengeCard({
    super.key,
    required this.isDark,
    required this.isArabic,
    required this.onRestore,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = SoftGlassTokens.of(context);
    final primaryText = isDark ? Colors.white : const Color(0xFF0F2933);
    final secondaryText = isDark ? Colors.white70 : const Color(0xFF4F6B75);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppTheme.spacingXl),
      child: GlassCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: tokens.tealPrimary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(
                Icons.pause_circle_outline_rounded,
                color: tokens.tealPrimary,
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isArabic
                        ? 'تم تأجيل تحدي اليوم'
                        : 'Today\'s challenge paused',
                    style: AppTypography.labelLarge.copyWith(
                      color: primaryText,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    isArabic
                        ? 'يمكنك العودة إليه في أي وقت اليوم أو البدء غداً'
                        : 'You can bring it back anytime today or start fresh tomorrow',
                    style: AppTypography.caption.copyWith(color: secondaryText),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            TextButton(
              onPressed: onRestore,
              style: TextButton.styleFrom(
                foregroundColor: tokens.tealPrimary,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(
                isArabic ? 'استعادة' : 'Restore',
                style: AppTypography.caption.copyWith(
                  color: tokens.tealPrimary,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Server-verified completed card with animated checkmark and wallet pill.
class CompletedDailyChallengeCard extends StatelessWidget {
  final bool isDark;
  final bool isArabic;
  final int completedThisMonth;
  final int totalMonthDays;
  final int goldCoins;
  final VoidCallback onOpenCabinet;
  final VoidCallback onOpenWallet;

  const CompletedDailyChallengeCard({
    super.key,
    required this.isDark,
    required this.isArabic,
    required this.completedThisMonth,
    required this.totalMonthDays,
    required this.goldCoins,
    required this.onOpenCabinet,
    required this.onOpenWallet,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = SoftGlassTokens.of(context);
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final primaryText = isDark ? Colors.white : const Color(0xFF0F2933);
    final secondaryText = isDark ? Colors.white70 : const Color(0xFF4F6B75);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppTheme.spacingXl),
      child: GlassCard(
        padding: const EdgeInsets.all(16),
        borderColor: AppColors.success.withValues(alpha: 0.45),
        onTap: onOpenCabinet,
        child: Row(
          children: [
            const SanadAnimatedCheckmark(
              size: 40,
              color: AppColors.success,
              completed: true,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isArabic
                        ? 'تم إنجاز تحدي اليوم بنجاح (+1 عملة ذهبية)'
                        : 'Today\'s Challenge Completed (+1 Gold Coin)',
                    style: AppTypography.labelLarge.copyWith(
                      color: primaryText,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    isArabic
                        ? 'إنجاز الشهر: $completedThisMonth من $totalMonthDays — اضغط لعرض خزينة الأوسمة'
                        : 'Monthly progress: $completedThisMonth/$totalMonthDays — Tap for Badge Cabinet',
                    style: AppTypography.caption.copyWith(color: secondaryText),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: onOpenWallet,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFF59E0B).withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SvgPicture.asset(
                      kChallengeGoldCoinAsset,
                      width: 16,
                      height: 16,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '$goldCoins',
                      style: AppTypography.caption.copyWith(
                        color: const Color(0xFFB45309),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              isRtl
                  ? Icons.chevron_left_rounded
                  : Icons.chevron_right_rounded,
              color: tokens.tealPrimary,
            ),
          ],
        ),
      ),
    );
  }
}
