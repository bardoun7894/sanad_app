import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/l10n/language_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../providers/admin_gamification_provider.dart';
import 'patient_coin_adjust_dialog.dart';
import 'patient_wallet_ledger_section.dart';
import 'patient_wallet_models.dart';

export 'patient_wallet_models.dart';

/// Displays a patient's Gold Coin Wallet, Monthly Challenge streak & badges,
/// Hooked notification opt-in state, full audit coin ledger, and admin-only
/// "Deduct / Adjust Coins" actions backed by `adminAdjustUserGoldCoins`.
class PatientGamificationCard extends ConsumerStatefulWidget {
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
  ConsumerState<PatientGamificationCard> createState() =>
      _PatientGamificationCardState();
}

class _PatientGamificationCardState
    extends ConsumerState<PatientGamificationCard> {
  bool _showAllLedger = false;

  @override
  Widget build(BuildContext context) {
    final isAr = ref.watch(languageProvider).language == AppLanguage.arabic;
    final snapAsync = ref.watch(patientGamificationProvider(widget.userId));
    final ledgerAsync = ref.watch(patientWalletLedgerProvider(widget.userId));
    final pushEnabled = widget.userData['notifications_enabled'] != false;
    final dailyReminders = widget.userData['daily_reminders'] != false;
    final reminderTime = (widget.userData['reminder_time'] as String?) ?? '09:00';
    final currentBalance = snapAsync.valueOrNull?.summary.goldCoins ?? 0;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: widget.isDark ? AppColors.adminSurface : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: widget.isDark ? AppColors.adminBorder : AppColors.borderLight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.monetization_on_rounded,
                    size: 20,
                    color: Color(0xFFD97706),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    isAr
                        ? 'محفظة العملات والتحديات والاستبقاء'
                        : 'Gold Coin Wallet, Challenges & Retention',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: widget.isDark ? Colors.white : AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FilledButton.icon(
                    onPressed: currentBalance <= 0
                        ? null
                        : () => showPatientCoinAdjustDialog(
                              context,
                              ref,
                              userId: widget.userId,
                              isAr: isAr,
                              currentBalance: currentBalance,
                              initialDeduct: true,
                            ),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFD97706),
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.redeem_rounded, size: 16),
                    label: Text(isAr ? 'خصم عملات (استرداد)' : 'Redeem / Deduct'),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: () => showPatientCoinAdjustDialog(
                      context,
                      ref,
                      userId: widget.userId,
                      isAr: isAr,
                      currentBalance: currentBalance,
                      initialDeduct: false,
                    ),
                    icon: const Icon(Icons.tune_rounded, size: 16),
                    label: Text(isAr ? 'إضافة / تعديل' : 'Adjust Coins'),
                  ),
                ],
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
                        isDark: widget.isDark,
                      ),
                      _StatBadge(
                        label: isAr ? 'السلسلة الحالية' : 'Streak',
                        value: '${s.currentStreak} (max ${s.longestStreak})',
                        color: AppColors.primary,
                        isDark: widget.isDark,
                      ),
                      _StatBadge(
                        label: isAr ? 'تقدّم الشهر' : 'Month Progress',
                        value:
                            '${s.currentMonthCompleted}/${s.currentMonthTotalDays}',
                        color: AppColors.statusInfo,
                        isDark: widget.isDark,
                      ),
                      _StatBadge(
                        label: isAr ? 'الإشعارات' : 'Notifications',
                        value: pushEnabled
                            ? (dailyReminders
                                  ? '${isAr ? 'مفعّلة' : 'On'} ($reminderTime)'
                                  : (isAr
                                      ? 'بدون تذكير يومي'
                                      : 'Push on, daily off'))
                            : (isAr ? 'متوقفة' : 'Opted out'),
                        color: pushEnabled
                            ? AppColors.statusSuccess
                            : AppColors.statusWarning,
                        isDark: widget.isDark,
                      ),
                    ],
                  ),
                  if (s.goldCoins >= 15) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFD97706).withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: const Color(0xFFD97706).withValues(alpha: 0.35),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.workspace_premium_rounded,
                            color: Color(0xFFD97706),
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              s.goldCoins >= 60
                                  ? (isAr
                                      ? 'العميل مؤهل لجلسة مجانية (٦٠ عملة) — استخدم زر "خصم عملات" بعد إتمام الجلسة.'
                                      : 'Eligible for a Free Session (60 coins).')
                                  : s.goldCoins >= 30
                                      ? (isAr
                                          ? 'العميل مؤهل لخصم ٢٠٪ على جلسة (٣٠ عملة).'
                                          : 'Eligible for 20% discount (30 coins).')
                                      : (isAr
                                          ? 'العميل مؤهل لخصم ١٠٪ على جلسة (١٥ عملة).'
                                          : 'Eligible for 10% discount (15 coins).'),
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: widget.isDark
                                    ? Colors.amber.shade200
                                    : const Color(0xFF92400E),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (snap.badges.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Text(
                      isAr ? 'الأوسمة المكتسبة' : 'Earned Monthly Badges',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: widget.isDark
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
                  const SizedBox(height: 16),
                  PatientWalletLedgerSection(
                    ledgerAsync: ledgerAsync,
                    isAr: isAr,
                    isDark: widget.isDark,
                    showAll: _showAllLedger,
                    onToggleShowAll: () =>
                        setState(() => _showAllLedger = !_showAllLedger),
                  ),
                ],
              );
            },
          ),
        ],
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
