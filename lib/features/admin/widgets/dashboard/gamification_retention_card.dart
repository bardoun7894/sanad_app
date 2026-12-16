import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/l10n/language_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../providers/admin_gamification_provider.dart';

/// 2026 Bento card on AdminDashboardScreen surfacing live metrics for the new
/// Dec 2026 features: Gold Coins, Monthly Challenges & Badges, Sanad Reels,
/// Official Posts, and Hooked Retention Health.
class GamificationRetentionCard extends ConsumerWidget {
  const GamificationRetentionCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isAr = ref.watch(languageProvider).language == AppLanguage.arabic;
    final overviewAsync = ref.watch(adminGamificationOverviewProvider);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? AppColors.adminSurface : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark ? AppColors.adminBorder : const Color(0xFFE6ECF1),
        ),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: const Color(0xFF0F172A).withValues(alpha: 0.035),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final isNarrow = constraints.maxWidth < 520;
              final titleBlock = Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFD97706).withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.workspace_premium_rounded,
                      size: 18,
                      color: Color(0xFFD97706),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isAr
                              ? 'التحديات والعملات الذهبية وجودة الاستبقاء'
                              : 'Challenges, Gold Coins & Retention Health',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: isDark ? Colors.white : AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          isAr
                              ? 'متابعة التحديات اليومية، رصيد المحافظ، مساعد سند، ومعدلات تفعيل الإشعارات'
                              : 'Live monthly challenges, coin wallets, Musaid Sanad, and ethical push opt-in',
                          style: TextStyle(
                            fontSize: 12,
                            color: isDark
                                ? AppColors.adminTextSecondary
                                : AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              );
              final actions = Wrap(
                spacing: 4,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  TextButton(
                    onPressed: () => context.go('/admin/cms/challenges'),
                    child: Text(isAr ? 'التحديات' : 'Challenges'),
                  ),
                  TextButton(
                    onPressed: () => context.go('/admin/musaid-sanad'),
                    child: Text(isAr ? 'مساعد سند' : 'Musaid'),
                  ),
                  IconButton(
                    tooltip: isAr ? 'تحديث' : 'Refresh',
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    onPressed: () =>
                        ref.invalidate(adminGamificationOverviewProvider),
                  ),
                ],
              );

              if (isNarrow) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    titleBlock,
                    const SizedBox(height: 8),
                    actions,
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: titleBlock),
                  const SizedBox(width: 8),
                  actions,
                ],
              );
            },
          ),
          const SizedBox(height: 18),
          overviewAsync.when(
            loading: () => const SizedBox(
              height: 110,
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
            ),
            error: (err, _) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(
                isAr
                    ? 'تعذر تحميل مؤشرات التفاعل: $err'
                    : 'Unable to load engagement overview: $err',
                style: TextStyle(
                  fontSize: 12.5,
                  color: isDark
                      ? AppColors.adminTextSecondary
                      : AppColors.textSecondary,
                ),
              ),
            ),
            data: (data) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    _MetricTile(
                      icon: Icons.monetization_on_rounded,
                      accent: const Color(0xFFD97706),
                      label: isAr ? 'العملات الذهبية' : 'Gold Coins Minted',
                      value: '${data.totalGoldCoins}',
                      sub: isAr
                          ? '${data.activeCoinHolders} محفظة • +${data.monthGoldCoins} هذا الشهر'
                          : '${data.activeCoinHolders} wallets • +${data.monthGoldCoins} this month',
                      isDark: isDark,
                    ),
                    _MetricTile(
                      icon: Icons.flag_rounded,
                      accent: AppColors.primary,
                      label: isAr ? 'تحديات اليوم' : 'Today\'s Challenges',
                      value: '${data.completedToday} / ${data.startedToday}',
                      sub: isAr
                          ? '${data.monthCompletions} إنجاز شهري • ${data.activeStreaks} سلسلة نشطة'
                          : '${data.monthCompletions} month completions • ${data.activeStreaks} streaks',
                      isDark: isDark,
                    ),
                    _MetricTile(
                      icon: Icons.military_tech_rounded,
                      accent: const Color(0xFF0EA5E9),
                      label: isAr
                          ? 'أوسمة ${data.yearMonth}'
                          : 'Badges (${data.yearMonth})',
                      value: '${data.totalBadges}',
                      sub: isAr
                          ? 'ذهبي ${data.goldBadges} • فضي ${data.silverBadges} • برونزي ${data.bronzeBadges}'
                          : 'Gold ${data.goldBadges} • Silver ${data.silverBadges} • Bronze ${data.bronzeBadges}',
                      isDark: isDark,
                    ),
                    _MetricTile(
                      icon: Icons.smart_display_rounded,
                      accent: const Color(0xFF8B5CF6),
                      label: isAr ? 'سند ريلز والمنشورات' : 'Reels & Official Posts',
                      value: '${data.publishedReels} / ${data.totalReels}',
                      sub: isAr
                          ? '${data.totalReelViews} مشاهدة • ${data.officialPostsCount} منشور رسمي'
                          : '${data.totalReelViews} views • ${data.officialPostsCount} official posts',
                      isDark: isDark,
                    ),
                    _MetricTile(
                      icon: Icons.notifications_active_outlined,
                      accent: AppColors.statusSuccess,
                      label: isAr ? 'صحة الاستبقاء' : 'Hooked Retention',
                      value: '${data.retention.pushOptInRate}%',
                      sub: isAr
                          ? 'تذكير يومي ${data.retention.dailyRemindersOptInRate}% • صباح اليوم ${data.retention.morningAnchorsSentToday} • عودة ${data.retention.comebackD7Sent + data.retention.comebackD14Sent}'
                          : 'Daily ${data.retention.dailyRemindersOptInRate}% • Morning ${data.retention.morningAnchorsSentToday} • Comeback ${data.retention.comebackD7Sent + data.retention.comebackD14Sent}',
                      isDark: isDark,
                    ),
                  ],
                ),
                if (data.topHolders.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text(
                    isAr
                        ? 'أعلى أرصدة العملات الذهبية'
                        : 'Top Gold Coin Wallets',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: isDark
                          ? AppColors.adminTextSecondary
                          : AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: data.topHolders.take(5).map((holder) {
                      return ActionChip(
                        avatar: const Icon(
                          Icons.monetization_on_rounded,
                          size: 16,
                          color: Color(0xFFD97706),
                        ),
                        label: Text(
                          '${holder.name} • ${holder.goldCoins}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        onPressed: holder.uid.isNotEmpty
                            ? () => context.go('/admin/users/${holder.uid}')
                            : null,
                      );
                    }).toList(),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  final IconData icon;
  final Color accent;
  final String label;
  final String value;
  final String sub;
  final bool isDark;

  const _MetricTile({
    required this.icon,
    required this.accent,
    required this.label,
    required this.value,
    required this.sub,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 224,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark
            ? AppColors.adminGlass.withValues(alpha: 0.45)
            : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark ? AppColors.adminBorder : const Color(0xFFE2E8F0),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: accent),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: isDark
                        ? AppColors.adminTextSecondary
                        : AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
              color: isDark ? Colors.white : AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            sub,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              color: isDark
                  ? AppColors.adminTextSecondary
                  : AppColors.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}
