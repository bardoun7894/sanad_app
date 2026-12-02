import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import '../../../core/l10n/arabic_plurals.dart';
import '../../../core/l10n/language_provider.dart';
import '../../../core/services/sanad_sound_service.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/sanad_motion.dart';
import '../../../core/theme/soft_glass_tokens.dart';
import '../../../core/widgets/glass_card.dart';
import '../../../core/widgets/sanad_glass_background.dart';
import '../../../routes/app_routes.dart';
import '../models/monthly_gamification_models.dart';
import '../providers/monthly_gamification_provider.dart';
import '../widgets/monthly_celebration_modal.dart';
import '../widgets/monthly_challenge_kpis.dart';

/// Soft-Glass Badge Cabinet ("بيانات التحديات والشارات" / "Badge Cabinet").
class BadgeCabinetScreen extends ConsumerWidget {
  const BadgeCabinetScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = ref.watch(languageProvider).language == AppLanguage.arabic;
    final state = ref.watch(monthlyGamificationProvider);
    final tokens = SoftGlassTokens.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryText = isDark ? Colors.white : const Color(0xFF0F2933);
    final secondaryText = isDark ? Colors.white70 : const Color(0xFF4F6B75);

    final summary = state.summary;
    final completedDays = state.completedDayNumbers;
    final completedCount = completedDays.length > summary.currentMonthCompleted
        ? completedDays.length
        : summary.currentMonthCompleted;
    final totalDays = summary.currentMonthTotalDays;
    final nextTarget = MonthlyGamificationMath.nextTargetTier(
      completedCount,
      totalDays,
    );
    final remaining = MonthlyGamificationMath.daysRemainingForTier(
      completedCount,
      totalDays,
      nextTarget,
    );
    final currentMonthLabel = MonthlyGamificationMath.formatMonthLabel(
      summary.currentYearMonth,
      isArabic: isArabic,
    );

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        title: Text(
          isArabic ? 'بيانات التحديات والشارات' : 'Challenges & Badges',
          style: AppTypography.headingSmall.copyWith(
            color: primaryText,
            fontWeight: FontWeight.w800,
          ),
        ),
        actions: [
          IconButton(
            tooltip: isArabic
                ? 'تفاصيل التحديات الشهرية'
                : 'Monthly Challenge Details',
            onPressed: () {
              showMonthlyDetailsSheet(
                context: context,
                yearMonth: summary.currentYearMonth,
                completedDays: completedCount,
                totalDays: totalDays,
                tier: summary.projectedCurrentMonthTier,
                completedDayNumbers: completedDays,
                isArabic: isArabic,
                onCelebrate:
                    summary.projectedCurrentMonthTier != MonthlyBadgeTier.none
                    ? () {
                        showMonthlyCelebrationModal(
                          context: context,
                          ref: ref,
                          tier: summary.projectedCurrentMonthTier,
                          yearMonth: summary.currentYearMonth,
                          completedDays: completedCount,
                          totalDays: totalDays,
                        );
                      }
                    : null,
              );
            },
            icon: Icon(Icons.calendar_month_rounded, color: primaryText),
          ),
        ],
      ),
      body: SanadGlassBackground(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            children: [
              // 1. Current Month Hero Progress Card
              SanadStaggeredEntrance(
                index: 0,
                child: GlassCard(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 58,
                            height: 58,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                colors: summary.projectedCurrentMonthTier
                                    .ringGradient,
                              ),
                            ),
                            child: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: isDark
                                    ? const Color(0xFF14242D)
                                    : Colors.white,
                              ),
                              child: SvgPicture.asset(
                                summary.projectedCurrentMonthTier.assetPath,
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isArabic
                                      ? 'تحديات $currentMonthLabel'
                                      : '$currentMonthLabel Challenges',
                                  style: AppTypography.caption.copyWith(
                                    color: tokens.tealPrimary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  summary.projectedCurrentMonthTier.title(
                                    isArabic: isArabic,
                                  ),
                                  style: AppTypography.headingSmall.copyWith(
                                    color: primaryText,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  isArabic
                                      ? '$completedCount من $totalDays ${ArabicPlurals.days(totalDays)}'
                                      : '$completedCount / $totalDays days completed',
                                  style: AppTypography.bodySmall.copyWith(
                                    color: secondaryText,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                '${summary.currentStreak}',
                                style: AppTypography.headingMedium.copyWith(
                                  color: tokens.tealPrimary,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                isArabic ? 'أيام متتالية' : 'Streak',
                                style: AppTypography.caption.copyWith(
                                  color: secondaryText,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: totalDays > 0
                              ? (completedCount / totalDays).clamp(0.0, 1.0)
                              : 0.0,
                          minHeight: 10,
                          backgroundColor: isDark
                              ? Colors.white12
                              : tokens.tealPrimary.withValues(alpha: 0.14),
                          valueColor: AlwaysStoppedAnimation<Color>(
                            tokens.tealPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        completedCount >= totalDays
                            ? (isArabic
                                  ? 'أتممت جميع تحديات هذا الشهر — بطل الشهر الذهبي'
                                  : '100% complete — Gold Master unlocked for this month')
                            : (isArabic
                                  ? 'المتبقي ${ArabicPlurals.days(remaining)} للوصول إلى ${nextTarget.tierLabel(isArabic: true)}'
                                  : '$remaining days left to reach ${nextTarget.tierLabel(isArabic: false)}'),
                        style: AppTypography.caption.copyWith(
                          color: secondaryText,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // 1b. Sanad Gold Coins Wallet Banner
              SanadStaggeredEntrance(
                index: 1,
                child: GlassCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  borderColor: const Color(0xFFF59E0B).withValues(alpha: 0.55),
                  onTap: () {
                    ref.read(sanadSoundServiceProvider).play(SanadSoundCue.tap);
                    context.push(AppRoutes.wallet);
                  },
                  child: Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: const Color(0xFFF59E0B).withValues(alpha: 0.16),
                        ),
                        child: SvgPicture.asset(
                          'assets/icons/soft_glass/sanad_wallet_stack.svg',
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isArabic ? 'محفظة سند الذهبية' : 'Sanad Gold Wallet',
                              style: AppTypography.labelLarge.copyWith(
                                color: primaryText,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              isArabic
                                  ? 'رصيدك: ${summary.goldCoins} عملة ذهبية — اضغط لعرض السجل والمزايا'
                                  : 'Balance: ${summary.goldCoins} gold coins — Tap for history & perks',
                              style: AppTypography.caption.copyWith(
                                color: secondaryText,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right_rounded,
                        color: Color(0xFFD97706),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),

              // 2. Three Official Monthly Badge Tiers
              Text(
                isArabic ? 'مستويات الأوسمة الشهرية' : 'Monthly Badge Tiers',
                style: AppTypography.labelLarge.copyWith(
                  color: primaryText,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              SanadStaggeredEntrance(
                index: 1,
                child: Row(
                  children: [
                    Expanded(
                      child: _TierSummaryTile(
                        tier: MonthlyBadgeTier.bronze,
                        isUnlocked:
                            summary.projectedCurrentMonthTier.index >=
                            MonthlyBadgeTier.bronze.index,
                        isArabic: isArabic,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _TierSummaryTile(
                        tier: MonthlyBadgeTier.silver,
                        isUnlocked:
                            summary.projectedCurrentMonthTier.index >=
                            MonthlyBadgeTier.silver.index,
                        isArabic: isArabic,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _TierSummaryTile(
                        tier: MonthlyBadgeTier.gold,
                        isUnlocked:
                            summary.projectedCurrentMonthTier ==
                            MonthlyBadgeTier.gold,
                        isArabic: isArabic,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // 3. Monthly 3-KPI Summary Strip ("مكتملة" | "متبقية" | "نسبة الإكمال")
              Row(
                children: [
                  Expanded(
                    child: Text(
                      isArabic
                          ? 'ملخص التحديات الشهرية'
                          : 'Monthly Progress Summary',
                      style: AppTypography.labelLarge.copyWith(
                        color: primaryText,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => showMonthlyDetailsSheet(
                      context: context,
                      yearMonth: summary.currentYearMonth,
                      completedDays: completedCount,
                      totalDays: totalDays,
                      tier: summary.projectedCurrentMonthTier,
                      completedDayNumbers: completedDays,
                      isArabic: isArabic,
                      onCelebrate:
                          summary.projectedCurrentMonthTier !=
                              MonthlyBadgeTier.none
                          ? () {
                              showMonthlyCelebrationModal(
                                context: context,
                                ref: ref,
                                tier: summary.projectedCurrentMonthTier,
                                yearMonth: summary.currentYearMonth,
                                completedDays: completedCount,
                                totalDays: totalDays,
                              );
                            }
                          : null,
                    ),
                    child: Text(
                      isArabic ? 'التفاصيل' : 'Details',
                      style: AppTypography.caption.copyWith(
                        color: tokens.tealPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              SanadStaggeredEntrance(
                index: 2,
                child: MonthlyChallengeKpiStrip(
                  completedDays: completedCount,
                  totalDays: totalDays,
                  isArabic: isArabic,
                ),
              ),
              const SizedBox(height: 20),

              // 4. Monthly Day Grid (28..31 days)
              Text(
                isArabic ? 'سجل أيام الشهر الحالي' : 'This Month Daily Tracker',
                style: AppTypography.labelLarge.copyWith(
                  color: primaryText,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              SanadStaggeredEntrance(
                index: 3,
                child: GlassCard(
                  padding: const EdgeInsets.all(14),
                  child: _MonthCalendarGrid(
                    totalDays: totalDays,
                    completedDays: completedDays,
                    todayDay: DateTime.now().day,
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // 4b. Badge Public Visibility Toggle
              GlassCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: tokens.tealPrimary.withValues(alpha: 0.14),
                      ),
                      child: Icon(
                        summary.badgePublicVisible
                            ? Icons.visibility_rounded
                            : Icons.visibility_off_rounded,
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
                            isArabic
                                ? 'إظهار الوسام للمستخدمين الآخرين'
                                : 'Show Badge Publicly',
                            style: AppTypography.labelMedium.copyWith(
                              color: primaryText,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            isArabic
                                ? 'عند التفعيل يظهر وسامك بجانب اسمك في المجتمع والتعليقات'
                                : 'When enabled, your badge appears next to your name in Community',
                            style: AppTypography.caption.copyWith(
                              color: secondaryText,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Switch.adaptive(
                      value: summary.badgePublicVisible,
                      activeTrackColor: tokens.tealPrimary,
                      onChanged: state.isBusy
                          ? null
                          : (visible) async {
                              ref
                                  .read(sanadSoundServiceProvider)
                                  .play(SanadSoundCue.tap);
                              await ref
                                  .read(monthlyGamificationProvider.notifier)
                                  .setBadgePublicVisibility(visible);
                            },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // 5. Historical Earned Badges Archive (with 1-tap manual equip)
              Text(
                isArabic ? 'الأوسمة المكتسبة' : 'Earned Monthly Badges',
                style: AppTypography.labelLarge.copyWith(
                  color: primaryText,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              if (state.badges.isEmpty)
                GlassCard(
                  padding: const EdgeInsets.all(20),
                  child: Row(
                    children: [
                      SvgPicture.asset(
                        MonthlyBadgeTier.none.assetPath,
                        width: 44,
                        height: 44,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          isArabic
                              ? 'أتمّ 50% على الأقل من تحديات الشهر ليظهر وسامك هنا في نهاية الشهر وتعلّقه على ملفك الشخصي.'
                              : 'Complete at least 50% of this month\'s challenges to earn your first monthly badge at month-end.',
                          style: AppTypography.bodySmall.copyWith(
                            color: secondaryText,
                            height: 1.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              else
                ...state.badges.asMap().entries.map((entry) {
                  final badge = entry.value;
                  final isEquipped =
                      summary.equippedBadgeMonth == badge.yearMonth &&
                      summary.equippedBadgeTier == badge.tier;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _ArchiveBadgeRow(
                      badge: badge,
                      isEquipped: isEquipped,
                      isBusy: state.isBusy,
                      isArabic: isArabic,
                      onEquipToggle: () async {
                        final targetMonth = isEquipped ? null : badge.yearMonth;
                        final ok = await ref
                            .read(monthlyGamificationProvider.notifier)
                            .equipBadge(targetMonth);
                        if (ok) {
                          ref
                              .read(sanadSoundServiceProvider)
                              .play(SanadSoundCue.badgeEquip);
                        }
                      },
                      onCelebratePreview: () {
                        showMonthlyDetailsSheet(
                          context: context,
                          yearMonth: badge.yearMonth,
                          completedDays: badge.completedDays,
                          totalDays: badge.totalDays,
                          tier: badge.tier,
                          completedDayNumbers: const {},
                          isArabic: isArabic,
                          onCelebrate: () {
                            showMonthlyCelebrationModal(
                              context: context,
                              ref: ref,
                              tier: badge.tier,
                              yearMonth: badge.yearMonth,
                              completedDays: badge.completedDays,
                              totalDays: badge.totalDays,
                            );
                          },
                        );
                      },
                    ),
                  );
                }),
              const SizedBox(height: 12),
              MonthlyEncouragementBanner(
                isArabic: isArabic,
                isComplete: completedCount >= totalDays,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TierSummaryTile extends StatelessWidget {
  final MonthlyBadgeTier tier;
  final bool isUnlocked;
  final bool isArabic;

  const _TierSummaryTile({
    required this.tier,
    required this.isUnlocked,
    required this.isArabic,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryText = isDark ? Colors.white : const Color(0xFF0F2933);
    final secondaryText = isDark ? Colors.white60 : const Color(0xFF56707A);

    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
      borderColor: isUnlocked
          ? tier.accentColor.withValues(alpha: 0.65)
          : null,
      child: Column(
        children: [
          Opacity(
            opacity: isUnlocked ? 1.0 : 0.45,
            child: SvgPicture.asset(tier.assetPath, width: 38, height: 38),
          ),
          const SizedBox(height: 8),
          Text(
            tier.title(isArabic: isArabic),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.caption.copyWith(
              color: primaryText,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '${tier.thresholdPercent}%',
            style: AppTypography.caption.copyWith(
              color: isUnlocked ? tier.accentColor : secondaryText,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _MonthCalendarGrid extends StatelessWidget {
  final int totalDays;
  final Set<int> completedDays;
  final int todayDay;

  const _MonthCalendarGrid({
    required this.totalDays,
    required this.completedDays,
    required this.todayDay,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = SoftGlassTokens.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 7,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
      ),
      itemCount: totalDays,
      itemBuilder: (context, idx) {
        final day = idx + 1;
        final isDone = completedDays.contains(day);
        final isToday = day == todayDay;
        return Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isDone
                ? tokens.tealPrimary
                : isToday
                ? tokens.tealPrimary.withValues(alpha: 0.16)
                : (isDark
                      ? Colors.white.withValues(alpha: 0.06)
                      : Colors.white.withValues(alpha: 0.65)),
            border: Border.all(
              color: isDone || isToday
                  ? tokens.tealPrimary
                  : tokens.glassBorder,
              width: isToday ? 1.8 : 1.0,
            ),
          ),
          alignment: Alignment.center,
          child: isDone
              ? const Icon(Icons.check_rounded, size: 16, color: Colors.white)
              : Text(
                  '$day',
                  style: AppTypography.caption.copyWith(
                    color: isToday
                        ? tokens.tealPrimary
                        : (isDark ? Colors.white70 : const Color(0xFF395560)),
                    fontWeight: isToday ? FontWeight.w800 : FontWeight.w600,
                  ),
                ),
        );
      },
    );
  }
}

class _ArchiveBadgeRow extends StatelessWidget {
  final MonthlyBadge badge;
  final bool isEquipped;
  final bool isBusy;
  final bool isArabic;
  final VoidCallback onEquipToggle;
  final VoidCallback onCelebratePreview;

  const _ArchiveBadgeRow({
    required this.badge,
    required this.isEquipped,
    required this.isBusy,
    required this.isArabic,
    required this.onEquipToggle,
    required this.onCelebratePreview,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = SoftGlassTokens.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryText = isDark ? Colors.white : const Color(0xFF0F2933);
    final secondaryText = isDark ? Colors.white70 : const Color(0xFF4F6B75);
    final monthLabel = MonthlyGamificationMath.formatMonthLabel(
      badge.yearMonth,
      isArabic: isArabic,
    );

    return GlassCard(
      padding: const EdgeInsets.all(14),
      borderColor: isEquipped
          ? badge.tier.accentColor.withValues(alpha: 0.75)
          : null,
      child: Row(
        children: [
          GestureDetector(
            onTap: onCelebratePreview,
            child: SvgPicture.asset(
              badge.tier.assetPath,
              width: 46,
              height: 46,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$monthLabel — ${badge.tier.title(isArabic: isArabic)}',
                  style: AppTypography.labelLarge.copyWith(
                    color: primaryText,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${badge.completedDays}/${badge.totalDays} (${badge.completionPct.round()}%)',
                  style: AppTypography.caption.copyWith(color: secondaryText),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            onPressed: isBusy ? null : onEquipToggle,
            style: TextButton.styleFrom(
              backgroundColor: isEquipped
                  ? tokens.tealPrimary.withValues(alpha: 0.14)
                  : tokens.tealPrimary,
              foregroundColor: isEquipped ? tokens.tealDeep : Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(
              isEquipped
                  ? (isArabic ? 'معلّقة' : 'Pinned')
                  : (isArabic ? 'تثبيت' : 'Pin'),
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}
