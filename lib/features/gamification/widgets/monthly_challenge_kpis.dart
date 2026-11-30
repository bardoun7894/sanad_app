import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../../core/l10n/arabic_plurals.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/sanad_motion.dart';
import '../../../core/theme/soft_glass_tokens.dart';
import '../../../core/widgets/glass_card.dart';
import '../models/monthly_gamification_models.dart';

/// 3-KPI summary strip matching PDF Page 3 ("مكتملة", "متبقية", "نسبة الإكمال").
class MonthlyChallengeKpiStrip extends StatelessWidget {
  final int completedDays;
  final int totalDays;
  final bool isArabic;

  const MonthlyChallengeKpiStrip({
    super.key,
    required this.completedDays,
    required this.totalDays,
    required this.isArabic,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = SoftGlassTokens.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryText = isDark ? Colors.white : const Color(0xFF0F2933);
    final secondaryText = isDark ? Colors.white60 : const Color(0xFF56707A);
    final safeTotal = totalDays > 0 ? totalDays : 30;
    final clampedCompleted = completedDays.clamp(0, safeTotal);
    final remaining = (safeTotal - clampedCompleted).clamp(0, safeTotal);
    final pct = ((clampedCompleted / safeTotal) * 100).round().clamp(0, 100);
    final progress = (clampedCompleted / safeTotal).clamp(0.0, 1.0);

    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
      child: Row(
        children: [
          // 1. Completed KPI
          Expanded(
            child: Column(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFF10B981).withValues(alpha: 0.16),
                  ),
                  child: const Icon(
                    Icons.check_circle_rounded,
                    color: Color(0xFF10B981),
                    size: 20,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '$clampedCompleted',
                  style: AppTypography.headingMedium.copyWith(
                    color: primaryText,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  isArabic ? 'مكتملة' : 'Completed',
                  style: AppTypography.caption.copyWith(
                    color: secondaryText,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          Container(width: 1, height: 52, color: tokens.glassBorder),
          // 2. Remaining KPI
          Expanded(
            child: Column(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFF6366F1).withValues(alpha: 0.14),
                  ),
                  child: const Icon(
                    Icons.event_note_rounded,
                    color: Color(0xFF6366F1),
                    size: 20,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '$remaining',
                  style: AppTypography.headingMedium.copyWith(
                    color: primaryText,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  isArabic ? 'متبقية' : 'Remaining',
                  style: AppTypography.caption.copyWith(
                    color: secondaryText,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          Container(width: 1, height: 52, color: tokens.glassBorder),
          // 3. Completion Percentage Ring KPI
          Expanded(
            child: Column(
              children: [
                SizedBox(
                  width: 46,
                  height: 46,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: progress),
                    duration: SanadMotion.reduceMotion(context)
                        ? Duration.zero
                        : SanadMotion.expressive,
                    curve: SanadMotion.calmOut,
                    builder: (context, val, _) => Stack(
                      alignment: Alignment.center,
                      children: [
                        CircularProgressIndicator(
                          value: val,
                          strokeWidth: 4.5,
                          backgroundColor: tokens.tealPrimary.withValues(
                            alpha: 0.16,
                          ),
                          valueColor: AlwaysStoppedAnimation<Color>(
                            tokens.tealPrimary,
                          ),
                        ),
                        Text(
                          '$pct%',
                          style: AppTypography.caption.copyWith(
                            color: primaryText,
                            fontWeight: FontWeight.w800,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  isArabic ? 'نسبة الإكمال' : 'Completion',
                  style: AppTypography.caption.copyWith(
                    color: secondaryText,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Encouraging footer message card matching PDF Page 3 (zero emojis).
class MonthlyEncouragementBanner extends StatelessWidget {
  final bool isArabic;
  final bool isComplete;

  const MonthlyEncouragementBanner({
    super.key,
    required this.isArabic,
    this.isComplete = false,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = SoftGlassTokens.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryText = isDark ? Colors.white : const Color(0xFF0F2933);
    final secondaryText = isDark ? Colors.white70 : const Color(0xFF4F6B75);

    final title = isComplete
        ? (isArabic ? 'إنجاز رائع!' : 'Remarkable Consistency!')
        : (isArabic
              ? 'استمر في تحدياتك القادمة'
              : 'Keep going on your upcoming challenges');
    final body = isComplete
        ? (isArabic
              ? 'أنت مثال للالتزام والعناية بنفسك هذا الشهر.'
              : 'You are a true example of self-care and daily commitment.')
        : (isArabic
              ? 'لتحقق المزيد من الإنجازات وتعلّق شارتك في ملفك الشخصي.'
              : 'Unlock more milestones and pin your monthly badge to your profile.');

    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      borderColor: tokens.tealPrimary.withValues(alpha: 0.3),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: tokens.tealPrimary.withValues(alpha: 0.14),
            ),
            child: Icon(
              isComplete
                  ? Icons.favorite_rounded
                  : Icons.lightbulb_outline_rounded,
              color: tokens.tealPrimary,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTypography.labelLarge.copyWith(
                    color: primaryText,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  body,
                  style: AppTypography.caption.copyWith(
                    color: secondaryText,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Modal detail sheet ("تفاصيل التحديات الشهرية") matching the right-hand screen
/// on Page 3 of `تحديثات التطبيق.pdf`.
Future<void> showMonthlyDetailsSheet({
  required BuildContext context,
  required String yearMonth,
  required int completedDays,
  required int totalDays,
  required MonthlyBadgeTier tier,
  required Set<int> completedDayNumbers,
  required bool isArabic,
  required VoidCallback? onCelebrate,
}) {
  final monthLabel = MonthlyGamificationMath.formatMonthLabel(
    yearMonth,
    isArabic: isArabic,
  );
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      final tokens = SoftGlassTokens.of(ctx);
      final isDark = Theme.of(ctx).brightness == Brightness.dark;
      final primaryText = isDark ? Colors.white : const Color(0xFF0F2933);
      final secondaryText = isDark ? Colors.white70 : const Color(0xFF4F6B75);

      return DraggableScrollableSheet(
        initialChildSize: 0.82,
        minChildSize: 0.55,
        maxChildSize: 0.94,
        builder: (sheetCtx, scrollController) => Container(
          decoration: BoxDecoration(
            color: tokens.canvasBase,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border.all(color: tokens.glassBorder, width: 1.2),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: secondaryText.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          isArabic
                              ? 'تفاصيل التحديات الشهرية'
                              : 'Monthly Challenge Details',
                          style: AppTypography.headingSmall.copyWith(
                            color: primaryText,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        icon: Icon(Icons.close_rounded, color: secondaryText),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    controller: scrollController,
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
                    children: [
                      // Hero Month Summary Card
                      GlassCard(
                        padding: const EdgeInsets.all(18),
                        child: Row(
                          children: [
                            Container(
                              width: 52,
                              height: 52,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(16),
                                color: tokens.tealPrimary.withValues(
                                  alpha: 0.14,
                                ),
                              ),
                              child: Icon(
                                Icons.calendar_month_rounded,
                                color: tokens.tealPrimary,
                                size: 28,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    isArabic
                                        ? 'تحديات $monthLabel'
                                        : '$monthLabel Challenges',
                                    style: AppTypography.labelLarge.copyWith(
                                      color: primaryText,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    isArabic
                                        ? 'أكملت $completedDays من $totalDays ${ArabicPlurals.days(totalDays)}'
                                        : 'Completed $completedDays of $totalDays days',
                                    style: AppTypography.bodySmall.copyWith(
                                      color: secondaryText,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // KPI Strip ("تفاصيل الإنجاز")
                      Text(
                        isArabic ? 'تفاصيل الإنجاز' : 'Progress Breakdown',
                        style: AppTypography.labelLarge.copyWith(
                          color: primaryText,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 10),
                      MonthlyChallengeKpiStrip(
                        completedDays: completedDays,
                        totalDays: totalDays,
                        isArabic: isArabic,
                      ),
                      const SizedBox(height: 18),

                      // Featured Badge Card ("أبرز الشارات المحققة")
                      Text(
                        isArabic ? 'أبرز الشارات المحققة' : 'Featured Badge',
                        style: AppTypography.labelLarge.copyWith(
                          color: primaryText,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 10),
                      GlassCard(
                        padding: const EdgeInsets.all(20),
                        borderColor: tier != MonthlyBadgeTier.none
                            ? tier.accentColor.withValues(alpha: 0.55)
                            : null,
                        child: Column(
                          children: [
                            SvgPicture.asset(
                              tier.assetPath,
                              width: 72,
                              height: 72,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              tier.title(isArabic: isArabic),
                              style: AppTypography.headingSmall.copyWith(
                                color: primaryText,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              tier == MonthlyBadgeTier.none
                                  ? (isArabic
                                        ? 'أكمل 50% من أيام الشهر لفتح شارة خطوة السند'
                                        : 'Reach 50% this month to unlock Bronze Progress')
                                  : (isArabic
                                        ? '${tier.tierLabel(isArabic: true)} — ${tier.thresholdPercent}%+'
                                        : '${tier.tierLabel(isArabic: false)} — ${tier.thresholdPercent}%+'),
                              style: AppTypography.caption.copyWith(
                                color: secondaryText,
                              ),
                            ),
                            if (tier != MonthlyBadgeTier.none &&
                                onCelebrate != null) ...[
                              const SizedBox(height: 12),
                              TextButton.icon(
                                onPressed: () {
                                  Navigator.of(ctx).pop();
                                  onCelebrate();
                                },
                                icon: Icon(
                                  Icons.workspace_premium_rounded,
                                  color: tokens.tealPrimary,
                                  size: 18,
                                ),
                                label: Text(
                                  isArabic
                                      ? 'عرض شاشة الاحتفاء والمشاركة'
                                      : 'View Celebration & Share',
                                  style: TextStyle(
                                    color: tokens.tealPrimary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Encouraging Closing Message
                      MonthlyEncouragementBanner(
                        isArabic: isArabic,
                        isComplete: completedDays >= totalDays,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
