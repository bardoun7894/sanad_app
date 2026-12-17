import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/l10n/language_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../notification_bell.dart';

/// Persistent in-dashboard list of unresolved Gold Coin threshold alerts
/// (15 = 10% discount, 30 = 20% discount, 60 = free session).
///
/// Alerts remain visible here until an admin explicitly confirms handling via
/// "تأكيد المعالجة" / "Confirm Handled". Opening a user's profile never
/// silently dismisses the alert.
class CoinMilestoneAlertsCard extends ConsumerStatefulWidget {
  const CoinMilestoneAlertsCard({super.key});

  @override
  ConsumerState<CoinMilestoneAlertsCard> createState() =>
      _CoinMilestoneAlertsCardState();
}

class _CoinMilestoneAlertsCardState
    extends ConsumerState<CoinMilestoneAlertsCard> {
  final Set<String> _resolvingIds = {};

  Future<void> _confirmHandled(CoinMilestoneAlert alert) async {
    if (_resolvingIds.contains(alert.id)) return;
    setState(() => _resolvingIds.add(alert.id));
    try {
      // Matches firestore.rules: admin_coin_milestone_alerts allows updating
      // strictly ['acknowledged', 'acknowledged_at'].
      await FirebaseFirestore.instance
          .collection('admin_coin_milestone_alerts')
          .doc(alert.id)
          .update({
            'acknowledged': true,
            'acknowledged_at': FieldValue.serverTimestamp(),
          });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to confirm alert: $e'),
            backgroundColor: AppColors.statusDanger,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _resolvingIds.remove(alert.id));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isAr = ref.watch(languageProvider).language == AppLanguage.arabic;
    final alertsAsync = ref.watch(unreadCoinMilestoneAlertsProvider);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? AppColors.adminSurface : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: (alertsAsync.valueOrNull?.isNotEmpty ?? false)
              ? const Color(0xFFD97706).withValues(alpha: 0.45)
              : (isDark ? AppColors.adminBorder : const Color(0xFFE6ECF1)),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFD97706).withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.monetization_on_rounded,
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
                          ? 'تنبيهات استحقاق العملات الذهبية غير المعالجة (15 / 30 / 60)'
                          : 'Unresolved Gold Coin Milestone Alerts (15 / 30 / 60)',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        color: isDark ? Colors.white : AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isAr
                          ? 'تنبيه مرة واحدة لكل حد لكل مستخدم؛ يبقى ظاهراً حتى تأكيد المعالجة يدوياً.'
                          : 'Triggered once per threshold per user; remains visible until explicitly confirmed handled.',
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
              alertsAsync.maybeWhen(
                data: (list) => Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: list.isEmpty
                        ? AppColors.statusSuccess.withValues(alpha: 0.12)
                        : const Color(0xFFD97706),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    list.isEmpty
                        ? (isAr ? 'لا توجد تنبيهات معلّقة' : 'All handled')
                        : '${list.length}',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: list.isEmpty
                          ? AppColors.statusSuccess
                          : Colors.white,
                    ),
                  ),
                ),
                orElse: () => const SizedBox.shrink(),
              ),
            ],
          ),
          const SizedBox(height: 14),
          alertsAsync.when(
            loading: () => const SizedBox(
              height: 48,
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
            ),
            error: (err, _) => Text(
              isAr ? 'تعذر تحميل التنبيهات: $err' : 'Failed to load alerts: $err',
              style: const TextStyle(color: AppColors.statusDanger, fontSize: 12),
            ),
            data: (alerts) {
              if (alerts.isEmpty) {
                return Text(
                  isAr
                      ? 'لا يوجد حالياً مستخدمون بانتظار معالجة استحقاق العملات الذهبية (15 / 30 / 60).'
                      : 'No pending Gold Coin milestone alerts right now.',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: isDark
                        ? AppColors.adminTextSecondary
                        : AppColors.textSecondary,
                  ),
                );
              }

              return Column(
                children: alerts.map((alert) {
                  final resolving = _resolvingIds.contains(alert.id);
                  final reward = isAr
                      ? alert.rewardLabelAr
                      : alert.rewardLabelEn;
                  final dateText = DateFormat(
                    'yyyy/MM/dd HH:mm',
                  ).format(alert.createdAt);

                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.03)
                          : const Color(0xFFFFFBEB),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: const Color(0xFFD97706).withValues(alpha: 0.35),
                      ),
                    ),
                    child: Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      alignment: WrapAlignment.spaceBetween,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(
                                  0xFFD97706,
                                ).withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                isAr
                                    ? '${alert.coins} عملة (حد ${alert.threshold})'
                                    : '${alert.coins} coins (${alert.threshold} tier)',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12,
                                  color: Color(0xFFB45309),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  alert.userName,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: isDark
                                        ? Colors.white
                                        : AppColors.textPrimary,
                                  ),
                                ),
                                Text(
                                  isAr
                                      ? 'الاستحقاق: $reward · $dateText'
                                      : 'Entitlement: $reward · $dateText',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: isDark
                                        ? AppColors.adminTextSecondary
                                        : AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            OutlinedButton.icon(
                              onPressed: () =>
                                  context.go('/admin/users/${alert.uid}'),
                              icon: const Icon(
                                Icons.person_search_rounded,
                                size: 16,
                              ),
                              label: Text(isAr ? 'فتح الملف' : 'Open Profile'),
                            ),
                            FilledButton.icon(
                              onPressed: resolving
                                  ? null
                                  : () => _confirmHandled(alert),
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFFD97706),
                                foregroundColor: Colors.white,
                              ),
                              icon: resolving
                                  ? const SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.check_circle_outline_rounded,
                                      size: 16,
                                    ),
                              label: Text(
                                isAr ? 'تأكيد المعالجة' : 'Confirm Handled',
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }
}
