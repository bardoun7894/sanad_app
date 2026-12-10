import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/l10n/language_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../providers/admin_gamification_provider.dart';

/// Displays a patient's Gold Coin Wallet, Monthly Challenge streak & badges,
/// Hooked notification opt-in state, recent coin ledger, and an admin-only
/// "Adjust Coins" action backed by `adminAdjustUserGoldCoins`.
class PatientGamificationCard extends ConsumerWidget {
  final String userId;
  final Map<String, dynamic> userData;
  final bool isDark;

  const PatientGamificationCard({
    super.key,
    required this.userId,
    required this.userData,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAr = ref.watch(languageProvider).language == AppLanguage.arabic;
    final snapAsync = ref.watch(patientGamificationProvider(userId));
    final pushEnabled = userData['notifications_enabled'] != false;
    final dailyReminders = userData['daily_reminders'] != false;
    final reminderTime = (userData['reminder_time'] as String?) ?? '09:00';

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? AppColors.adminSurface : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? AppColors.adminBorder : AppColors.borderLight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.monetization_on_rounded,
                size: 20,
                color: Color(0xFFD97706),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isAr
                      ? 'محفظة العملات والتحديات والاستبقاء'
                      : 'Gold Coin Wallet, Challenges & Retention',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: isDark ? Colors.white : AppColors.textPrimary,
                  ),
                ),
              ),
              OutlinedButton.icon(
                onPressed: () => _openAdjustDialog(context, ref, isAr),
                icon: const Icon(Icons.tune_rounded, size: 16),
                label: Text(isAr ? 'تعديل العملات' : 'Adjust Coins'),
              ),
            ],
          ),
          const SizedBox(height: 14),
          snapAsync.when(
            loading: () => const SizedBox(
              height: 80,
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
            ),
            error: (err, _) => Text(
              err.toString(),
              style: const TextStyle(color: AppColors.statusDanger, fontSize: 12),
            ),
            data: (snap) {
              final s = snap.summary;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      _StatBadge(
                        label: isAr ? 'الرصيد الذهبي' : 'Gold Coins',
                        value: '${s.goldCoins}',
                        color: const Color(0xFFD97706),
                        isDark: isDark,
                      ),
                      _StatBadge(
                        label: isAr ? 'السلسلة الحالية' : 'Streak',
                        value: '${s.currentStreak} (max ${s.longestStreak})',
                        color: AppColors.primary,
                        isDark: isDark,
                      ),
                      _StatBadge(
                        label: isAr ? 'تقدّم الشهر' : 'Month Progress',
                        value:
                            '${s.currentMonthCompleted}/${s.currentMonthTotalDays}',
                        color: AppColors.statusInfo,
                        isDark: isDark,
                      ),
                      _StatBadge(
                        label: isAr ? 'الإشعارات' : 'Notifications',
                        value: pushEnabled
                            ? (dailyReminders
                                  ? '${isAr ? 'مفعّلة' : 'On'} ($reminderTime)'
                                  : (isAr ? 'بدون تذكير يومي' : 'Push on, daily off'))
                            : (isAr ? 'متوقفة' : 'Opted out'),
                        color: pushEnabled
                            ? AppColors.statusSuccess
                            : AppColors.statusWarning,
                        isDark: isDark,
                      ),
                    ],
                  ),
                  if (snap.badges.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Text(
                      isAr ? 'الأوسمة المكتسبة' : 'Earned Monthly Badges',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: isDark
                            ? AppColors.adminTextSecondary
                            : AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: snap.badges.map((b) {
                        return Chip(
                          visualDensity: VisualDensity.compact,
                          label: Text(
                            '${b.yearMonth} · ${b.tier.name.toUpperCase()} (${b.completedDays}/${b.totalDays})',
                            style: const TextStyle(fontSize: 11.5),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                  if (snap.recentTransactions.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Text(
                      isAr ? 'آخر حركات المحفظة' : 'Recent Wallet Ledger',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: isDark
                            ? AppColors.adminTextSecondary
                            : AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    ...snap.recentTransactions.take(5).map((tx) {
                      final positive = tx.amount >= 0;
                      final dateLabel = tx.createdAt != null
                          ? DateFormat('MMM d, HH:mm').format(tx.createdAt!)
                          : tx.dateKey;
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            Text(
                              '${positive ? '+' : ''}${tx.amount}',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 12.5,
                                color: positive
                                    ? AppColors.statusSuccess
                                    : AppColors.statusDanger,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                tx.localizedTitle(isArabic: isAr),
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: isDark
                                      ? Colors.white
                                      : AppColors.textPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '$dateLabel • bal ${tx.balanceAfter}',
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
                    }),
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Future<void> _openAdjustDialog(
    BuildContext context,
    WidgetRef ref,
    bool isAr,
  ) async {
    final deltaCtrl = TextEditingController(text: '1');
    final reasonCtrl = TextEditingController();
    bool isDeduct = false;
    bool notifyUser = false;
    bool submitting = false;

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(isAr ? 'تعديل رصيد العملات الذهبية' : 'Adjust Gold Coins'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SegmentedButton<bool>(
                  segments: [
                    ButtonSegment<bool>(
                      value: false,
                      label: Text(isAr ? 'إضافة (+)' : 'Grant (+)'),
                    ),
                    ButtonSegment<bool>(
                      value: true,
                      label: Text(isAr ? 'خصم (-)' : 'Deduct (-)'),
                    ),
                  ],
                  selected: {isDeduct},
                  onSelectionChanged: (s) =>
                      setDialogState(() => isDeduct = s.first),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: deltaCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: isAr ? 'عدد العملات' : 'Coins amount',
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: reasonCtrl,
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText: isAr ? 'السبب (إلزامي للتدقيق)' : 'Reason (required for audit)',
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: notifyUser,
                  onChanged: (v) =>
                      setDialogState(() => notifyUser = v ?? false),
                  title: Text(
                    isAr ? 'إشعار المستخدم بالتحديث' : 'Notify user quietly',
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: submitting ? null : () => Navigator.pop(dialogCtx),
              child: Text(isAr ? 'إلغاء' : 'Cancel'),
            ),
            ElevatedButton(
              onPressed: submitting
                  ? null
                  : () async {
                      final rawAmount = int.tryParse(deltaCtrl.text.trim()) ?? 0;
                      final reason = reasonCtrl.text.trim();
                      if (rawAmount <= 0 || reason.length < 3) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              isAr
                                  ? 'أدخل عدداً صحيحاً موجباً وسبباً لا يقل عن 3 أحرف'
                                  : 'Enter a positive integer and a reason (min 3 chars)',
                            ),
                          ),
                        );
                        return;
                      }
                      setDialogState(() => submitting = true);
                      try {
                        final delta = isDeduct ? -rawAmount : rawAmount;
                        await ref
                            .read(adminGamificationActionsProvider)
                            .adjustUserGoldCoins(
                              userId: userId,
                              delta: delta,
                              reason: reason,
                              notifyUser: notifyUser,
                            );
                        ref.invalidate(patientGamificationProvider(userId));
                        ref.invalidate(adminGamificationOverviewProvider);
                        if (dialogCtx.mounted) Navigator.pop(dialogCtx);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                isAr
                                    ? 'تم تحديث رصيد المحفظة بنجاح'
                                    : 'Gold Coin wallet updated',
                              ),
                            ),
                          );
                        }
                      } catch (e) {
                        setDialogState(() => submitting = false);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              backgroundColor: AppColors.statusDanger,
                              content: Text('$e'),
                            ),
                          );
                        }
                      }
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
              ),
              child: Text(isAr ? 'تأكيد' : 'Confirm'),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatBadge extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final bool isDark;

  const _StatBadge({
    required this.label,
    required this.value,
    required this.color,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: isDark ? Colors.white70 : AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
