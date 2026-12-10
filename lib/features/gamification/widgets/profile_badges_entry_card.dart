import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import '../../../core/l10n/language_provider.dart';
import '../../../core/services/sanad_sound_service.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/soft_glass_tokens.dart';
import '../../../core/widgets/glass_card.dart';
import '../../../routes/app_routes.dart';
import '../models/monthly_gamification_models.dart';
import '../providers/monthly_gamification_provider.dart';

/// Prominent Profile entry card for "بيانات التحديات والشارات" / Badge Cabinet.
class ProfileBadgesEntryCard extends ConsumerWidget {
  const ProfileBadgesEntryCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = ref.watch(languageProvider).language == AppLanguage.arabic;
    final tokens = SoftGlassTokens.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final summary = ref.watch(monthlyGamificationProvider).summary;
    final activeTier = summary.equippedBadgeTier != MonthlyBadgeTier.none
        ? summary.equippedBadgeTier
        : summary.projectedCurrentMonthTier;

    final primaryText = isDark ? Colors.white : const Color(0xFF0F2933);
    final secondaryText = isDark ? Colors.white70 : const Color(0xFF4F6B75);

    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      borderColor: activeTier != MonthlyBadgeTier.none
          ? activeTier.accentColor.withValues(alpha: 0.55)
          : null,
      onTap: () {
        ref.read(sanadSoundServiceProvider).play(SanadSoundCue.tap);
        context.push(AppRoutes.badges);
      },
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              color: (activeTier != MonthlyBadgeTier.none
                      ? activeTier.accentColor
                      : tokens.tealPrimary)
                  .withValues(alpha: 0.14),
            ),
            child: SvgPicture.asset(
              activeTier != MonthlyBadgeTier.none
                  ? activeTier.assetPath
                  : MonthlyBadgeTier.gold.assetPath,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isArabic
                      ? 'بيانات التحديات والشارات'
                      : 'Challenges & Badge Cabinet',
                  style: AppTypography.labelLarge.copyWith(
                    color: primaryText,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  isArabic
                      ? 'خزينة الأوسمة — إنجاز الشهر: ${summary.currentMonthCompleted}/${summary.currentMonthTotalDays}'
                      : 'Monthly progress: ${summary.currentMonthCompleted}/${summary.currentMonthTotalDays} days',
                  style: AppTypography.caption.copyWith(color: secondaryText),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          InkWell(
            borderRadius: BorderRadius.circular(999),
            onTap: () {
              ref.read(sanadSoundServiceProvider).play(SanadSoundCue.tap);
              context.push(AppRoutes.wallet);
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFFF59E0B).withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: const Color(0xFFF59E0B).withValues(alpha: 0.45),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SvgPicture.asset(
                    'assets/icons/soft_glass/sanad_gold_coin.svg',
                    width: 18,
                    height: 18,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    '${summary.goldCoins}',
                    style: AppTypography.caption.copyWith(
                      color: isDark
                          ? const Color(0xFFFDE68A)
                          : const Color(0xFF92400E),
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 4),
          Icon(
            Icons.chevron_right_rounded,
            color: tokens.tealPrimary,
          ),
        ],
      ),
    );
  }
}
