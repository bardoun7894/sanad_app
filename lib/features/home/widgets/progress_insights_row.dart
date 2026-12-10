import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/soft_glass_tokens.dart';
import '../../../core/l10n/language_provider.dart';
import '../../../routes/app_routes.dart';
import '../../engagement/providers/streak_provider.dart';
import '../../gamification/providers/monthly_gamification_provider.dart';
import '../../mood/providers/mood_tracker_provider.dart';

/// Horizontal scrolling row of insight stat cards
class ProgressInsightsRow extends ConsumerWidget {
  const ProgressInsightsRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final streakData = ref.watch(streakProvider);
    final unifiedStreak = ref.watch(unifiedStreakCountProvider);
    final unifiedChallenges = ref.watch(unifiedChallengesCompletedProvider);
    final goldCoins = ref.watch(sanadGoldCoinsProvider);
    final moodState = ref.watch(moodTrackerProvider);
    final isArabic = ref.watch(languageProvider).language == AppLanguage.arabic;
    final s = ref.watch(stringsProvider);

    // Calculate mood trend
    final weeklyMoods = moodState.weeklyEntries;
    final moodTrend = _calculateMoodTrend(weeklyMoods.length);

    return SizedBox(
      height: 125,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppTheme.spacingXl),
        children: [
          // Sanad Gold Coin Wallet Card
          _InsightCard(
            icon: Icons.monetization_on_rounded,
            svgAsset: 'assets/icons/soft_glass/sanad_gold_coin.svg',
            iconColor: const Color(0xFFD97706),
            title: isArabic ? 'محفظة سند' : 'Wallet',
            value: '$goldCoins',
            subtitle: isArabic ? 'عملة ذهبية' : 'Gold Coins',
            onTap: () => context.push(AppRoutes.wallet),
          ),
          const SizedBox(width: 12),

          // Mood Trend Card
          _InsightCard(
            icon: Icons.insights_rounded,
            iconColor: const Color(0xFF8B5CF6),
            title: s.moodTrend,
            value: weeklyMoods.isEmpty ? '-' : '${weeklyMoods.length}',
            subtitle: s.thisWeek,
            trend: moodTrend,
          ),
          const SizedBox(width: 12),

          // Streak Card
          _InsightCard(
            icon: Icons.local_fire_department_rounded,
            iconColor: const Color(0xFFF97316),
            title: s.streak,
            value: '$unifiedStreak',
            subtitle: unifiedStreak == 1 ? s.day : s.days,
            showFireEffect: unifiedStreak >= 7,
          ),
          const SizedBox(width: 12),

          // Sessions Card
          _InsightCard(
            icon: Icons.video_camera_front_rounded,
            iconColor: const Color(0xFF3B82F6),
            title: s.sessions,
            value: '${streakData.totalSessions}',
            subtitle: s.total,
          ),
          const SizedBox(width: 12),

          // Challenges Card
          _InsightCard(
            icon: Icons.flag_rounded,
            iconColor: const Color(0xFF10B981),
            title: s.challenges,
            value: '$unifiedChallenges',
            subtitle: s.completed,
            onTap: () => context.push(AppRoutes.badges),
          ),
        ],
      ),
    );
  }

  String _calculateMoodTrend(int moodCount) {
    if (moodCount == 0) return 'neutral';
    if (moodCount >= 5) return 'up';
    if (moodCount >= 3) return 'stable';
    return 'down';
  }
}

class _InsightCard extends StatelessWidget {
  final IconData icon;
  final String? svgAsset;
  final Color iconColor;
  final String title;
  final String value;
  final String subtitle;
  final String? trend;
  final bool showFireEffect;
  final VoidCallback? onTap;

  const _InsightCard({
    required this.icon,
    this.svgAsset,
    required this.iconColor,
    required this.title,
    required this.value,
    required this.subtitle,
    this.trend,
    this.showFireEffect = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tokens = SoftGlassTokens.of(context);

    final card = Container(
      width: 108,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: tokens.glassSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: svgAsset != null
              ? const Color(0xFFF59E0B).withValues(alpha: 0.45)
              : tokens.glassBorder,
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: tokens.glassShadow,
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                padding: svgAsset != null ? const EdgeInsets.all(4) : null,
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: isDark ? 0.18 : 0.12),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: iconColor.withValues(alpha: 0.22),
                    width: 1,
                  ),
                ),
                child: svgAsset != null
                    ? SvgPicture.asset(svgAsset!)
                    : Icon(icon, size: 17, color: iconColor),
              ),
              if (trend != null || showFireEffect) const Spacer(),
              if (trend != null) _TrendIndicator(trend: trend!),
              if (showFireEffect) const _FireBadge(),
            ],
          ),
          const Spacer(),
          Text(
            value,
            style: AppTypography.headingSmall.copyWith(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: isDark ? Colors.white : const Color(0xFF0F2933),
            ),
          ),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.caption.copyWith(
              fontSize: 11,
              color: isDark ? Colors.white60 : const Color(0xFF56707A),
            ),
          ),
        ],
      ),
    );

    if (onTap == null) return card;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: card,
      ),
    );
  }
}

class _TrendIndicator extends StatelessWidget {
  final String trend;

  const _TrendIndicator({required this.trend});

  @override
  Widget build(BuildContext context) {
    IconData icon;
    Color color;

    switch (trend) {
      case 'up':
        icon = Icons.trending_up_rounded;
        color = const Color(0xFF10B981);
        break;
      case 'down':
        icon = Icons.trending_down_rounded;
        color = const Color(0xFFEF4444);
        break;
      default:
        icon = Icons.trending_flat_rounded;
        color = const Color(0xFFF59E0B);
    }

    return Icon(icon, size: 16, color: color);
  }
}

class _FireBadge extends StatelessWidget {
  const _FireBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFFBBF24), Color(0xFFF97316)],
        ),
        borderRadius: BorderRadius.circular(6),
      ),
      child: const Icon(Icons.whatshot_rounded, size: 12, color: Colors.white),
    );
  }
}
