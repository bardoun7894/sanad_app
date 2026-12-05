import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import '../../../core/l10n/coaching_wording.dart';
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
import '../widgets/gold_vault_hero.dart';

const String _kGoldCoinAsset = 'assets/icons/soft_glass/sanad_gold_coin.svg';

/// Sanad Gold Coin Wallet Screen ("محفظة سند" / "Sanad Wallet").
/// Displays the user's tactile 24K gold vault balance earned from daily
/// challenges, upcoming session-discount reward milestones, and the coin ledger.
class SanadWalletScreen extends ConsumerWidget {
  const SanadWalletScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = ref.watch(languageProvider).language == AppLanguage.arabic;
    final state = ref.watch(monthlyGamificationProvider);
    final summary = state.summary;
    final tokens = SoftGlassTokens.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryText = isDark ? Colors.white : const Color(0xFF0F2933);
    final secondaryText = isDark ? Colors.white70 : const Color(0xFF4F6B75);

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        title: Text(
          isArabic ? 'محفظة سند' : 'Sanad Wallet',
          style: AppTypography.headingSmall.copyWith(
            color: primaryText,
            fontWeight: FontWeight.w800,
          ),
        ),
        actions: [
          IconButton(
            tooltip: isArabic ? 'خزينة الأوسمة' : 'Badge Cabinet',
            onPressed: () {
              ref.read(sanadSoundServiceProvider).play(SanadSoundCue.tap);
              context.push(AppRoutes.badges);
            },
            icon: Icon(Icons.workspace_premium_rounded, color: primaryText),
          ),
        ],
      ),
      body: SanadGlassBackground(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            children: [
              // 1. Tactile 24K Gold Vault Hero Card
              SanadStaggeredEntrance(
                index: 0,
                child: GoldVaultHeroCard(
                  goldCoins: summary.goldCoins,
                  monthCoins: summary.currentMonthCoins,
                  completedThisMonth: summary.currentMonthCompleted,
                  totalMonthDays: summary.currentMonthTotalDays,
                  isArabic: isArabic,
                ),
              ),
              const SizedBox(height: 18),

              // 2. Upcoming Discount & Perks Roadmap
              Text(
                isArabic
                    ? 'مزايا وخصومات عملة سند الذهبية'
                    : 'Sanad Gold Coin Rewards',
                style: AppTypography.labelLarge.copyWith(
                  color: primaryText,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              SanadStaggeredEntrance(
                index: 1,
                child: GlassCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isArabic
                            ? 'تكسب عملة سند ذهبية واحدة مقابل كل تحدٍّ يومي تُنجزه لتتبع تقدّمك نحو مزايا الجلسات والأوسمة الشهرية.'
                            : 'Earn 1 Sanad Gold Coin for every daily challenge you complete to track your progress toward session perks and monthly badges.',
                        style: AppTypography.bodySmall.copyWith(
                          color: secondaryText,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 14),
                      _RewardTierRow(
                        coinsRequired: 15,
                        currentCoins: summary.goldCoins,
                        title: isArabic
                            ? 'خصم 10% على جلسة استشارية'
                            : '10% Off a Session',
                        isArabic: isArabic,
                        isDark: isDark,
                      ),
                      const SizedBox(height: 10),
                      _RewardTierRow(
                        coinsRequired: 30,
                        currentCoins: summary.goldCoins,
                        title: isArabic
                            ? 'خصم 20% على جلسة استشارية'
                            : '20% Off a Session',
                        isArabic: isArabic,
                        isDark: isDark,
                      ),
                      const SizedBox(height: 10),
                      _RewardTierRow(
                        coinsRequired: 60,
                        currentCoins: summary.goldCoins,
                        title: CoachingWording.any(
                          isArabic
                              ? 'جلسة دعم نفسي مميزة'
                              : 'Complimentary Wellness Session',
                        ),
                        isArabic: isArabic,
                        isDark: isDark,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),

              // 3. Shortcut to Badge Cabinet
              SanadStaggeredEntrance(
                index: 2,
                child: GlassCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  onTap: () {
                    ref.read(sanadSoundServiceProvider).play(SanadSoundCue.tap);
                    context.push(AppRoutes.badges);
                  },
                  child: Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          color: tokens.tealPrimary.withValues(alpha: 0.14),
                        ),
                        child: SvgPicture.asset(
                          summary.projectedCurrentMonthTier !=
                                  MonthlyBadgeTier.none
                              ? summary.projectedCurrentMonthTier.assetPath
                              : MonthlyBadgeTier.gold.assetPath,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isArabic
                                  ? 'خزينة الأوسمة الشهرية'
                                  : 'Monthly Badge Cabinet',
                              style: AppTypography.labelLarge.copyWith(
                                color: primaryText,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              isArabic
                                  ? 'استعرض أوسمتك وتحكّم في ظهورها للمستخدمين'
                                  : 'View your monthly badges & visibility settings',
                              style: AppTypography.caption.copyWith(
                                color: secondaryText,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        color: tokens.tealPrimary,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // 4. Transaction Ledger
              Text(
                isArabic ? 'سجل العملات الذهبية' : 'Gold Coin History',
                style: AppTypography.labelLarge.copyWith(
                  color: primaryText,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              if (state.walletTransactions.isEmpty)
                GlassCard(
                  padding: const EdgeInsets.all(20),
                  child: Row(
                    children: [
                      SvgPicture.asset(_kGoldCoinAsset, width: 44, height: 44),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          isArabic
                              ? 'أنجز تحدي اليوم لتكسب أول عملة سند ذهبية وتبدأ رحلة تجميع مكافآتك.'
                              : 'Complete today\'s daily challenge to earn your very first Sanad Gold Coin.',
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
                ...state.walletTransactions.map(
                  (tx) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _WalletTransactionTile(
                      tx: tx,
                      isArabic: isArabic,
                      isDark: isDark,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RewardTierRow extends StatelessWidget {
  final int coinsRequired;
  final int currentCoins;
  final String title;
  final bool isArabic;
  final bool isDark;

  const _RewardTierRow({
    required this.coinsRequired,
    required this.currentCoins,
    required this.title,
    required this.isArabic,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final progress = (currentCoins / coinsRequired).clamp(0.0, 1.0);
    final reached = currentCoins >= coinsRequired;
    const goldColor = Color(0xFFD97706);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: isDark
            ? Colors.white.withValues(alpha: 0.05)
            : const Color(0xFFFFFBEB),
        border: Border.all(
          color: goldColor.withValues(alpha: reached ? 0.55 : 0.22),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SvgPicture.asset(_kGoldCoinAsset, width: 24, height: 24),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: AppTypography.labelMedium.copyWith(
                    color: isDark ? Colors.white : const Color(0xFF0F2933),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: (reached ? const Color(0xFF059669) : goldColor)
                      .withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  reached
                      ? (isArabic ? 'مؤهّل' : 'Eligible')
                      : (isArabic ? 'قيد التقدم' : 'In Progress'),
                  style: AppTypography.caption.copyWith(
                    color: reached ? const Color(0xFF059669) : goldColor,
                    fontWeight: FontWeight.w800,
                    fontSize: 10,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 6,
                    backgroundColor: goldColor.withValues(alpha: 0.16),
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      Color(0xFFF59E0B),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                '${currentCoins.clamp(0, coinsRequired)}/$coinsRequired',
                style: AppTypography.caption.copyWith(
                  color: isDark ? Colors.white70 : const Color(0xFF92400E),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _WalletTransactionTile extends StatelessWidget {
  final WalletTransaction tx;
  final bool isArabic;
  final bool isDark;

  const _WalletTransactionTile({
    required this.tx,
    required this.isArabic,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final primaryText = isDark ? Colors.white : const Color(0xFF0F2933);
    final secondaryText = isDark ? Colors.white60 : const Color(0xFF56707A);

    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          SvgPicture.asset(_kGoldCoinAsset, width: 34, height: 34),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tx.localizedTitle(isArabic: isArabic),
                  style: AppTypography.labelMedium.copyWith(
                    color: primaryText,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (tx.dateKey.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    tx.dateKey,
                    style: AppTypography.caption.copyWith(color: secondaryText),
                  ),
                ],
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: const Color(0xFFF59E0B).withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              '+${tx.amount}',
              style: AppTypography.labelMedium.copyWith(
                color: const Color(0xFFB45309),
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
