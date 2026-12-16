import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/l10n/language_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../providers/admin_gamification_provider.dart';

/// Standard Gold Coin redemption thresholds defined by Sanad policy.
class CoinRedemptionPreset {
  final int coins;
  final String labelAr;
  final String labelEn;
  final String defaultReasonAr;
  final String defaultReasonEn;

  const CoinRedemptionPreset({
    required this.coins,
    required this.labelAr,
    required this.labelEn,
    required this.defaultReasonAr,
    required this.defaultReasonEn,
  });
}

const List<CoinRedemptionPreset> kCoinRedemptionPresets = [
  CoinRedemptionPreset(
    coins: 15,
    labelAr: '١٥ عملة (خصم ١٠٪)',
    labelEn: '15 coins (10% off)',
    defaultReasonAr: 'استخدام خصم ١٠٪ على جلسة',
    defaultReasonEn: 'Redeemed 10% session discount',
  ),
  CoinRedemptionPreset(
    coins: 30,
    labelAr: '٣٠ عملة (خصم ٢٠٪)',
    labelEn: '30 coins (20% off)',
    defaultReasonAr: 'استخدام خصم ٢٠٪ على جلسة',
    defaultReasonEn: 'Redeemed 20% session discount',
  ),
  CoinRedemptionPreset(
    coins: 60,
    labelAr: '٦٠ عملة (جلسة مجانية)',
    labelEn: '60 coins (Free session)',
    defaultReasonAr: 'استرداد جلسة مجانية',
    defaultReasonEn: 'Redeemed free session',
  ),
];

/// Validates coin deduction/grant input before showing the confirmation dialog.
/// Returns a localized error message or null if valid.
String? validateCoinAdjustmentInput({
  required int currentBalance,
  required int amount,
  required bool isDeduct,
  required String reason,
  required bool isAr,
}) {
  if (amount <= 0) {
    return isAr
        ? 'أدخل عدداً صحيحاً موجباً من العملات'
        : 'Enter a positive integer coin amount';
  }
  if (isDeduct && amount > currentBalance) {
    return isAr
        ? 'لا يمكن خصم $amount عملة لأن الرصيد المتاح هو $currentBalance عملة فقط'
        : 'Cannot deduct $amount coins — available balance is $currentBalance';
  }
  if (reason.trim().length < 3) {
    return isAr
        ? 'السبب إلزامي للتدقيق (٣ أحرف على الأقل)'
        : 'Reason is required for audit (min 3 characters)';
  }
  return null;
}

/// Audit-enriched wallet transaction entry read directly from Firestore so
/// reason and actor fields are always visible in the user's profile ledger.
class _WalletLedgerEntry {
  final String id;
  final int amount;
  final int balanceAfter;
  final String titleAr;
  final String titleEn;
  final String reason;
  final String actorName;
  final String dateKey;
  final DateTime? createdAt;

  const _WalletLedgerEntry({
    required this.id,
    required this.amount,
    required this.balanceAfter,
    required this.titleAr,
    required this.titleEn,
    required this.reason,
    required this.actorName,
    required this.dateKey,
    this.createdAt,
  });

  factory _WalletLedgerEntry.fromDoc(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final d = doc.data();
    final ts = d['created_at'];
    DateTime? created;
    if (ts is Timestamp) {
      created = ts.toDate();
    } else if (ts is String) {
      created = DateTime.tryParse(ts);
    }
    return _WalletLedgerEntry(
      id: doc.id,
      amount: (d['amount'] as num?)?.toInt() ?? 0,
      balanceAfter: (d['balance_after'] as num?)?.toInt() ?? 0,
      titleAr: (d['title_ar'] as String?) ?? 'حركة عملات ذهبية',
      titleEn: (d['title_en'] as String?) ?? 'Gold Coin Transaction',
      reason: (d['reason'] as String?) ?? '',
      actorName:
          (d['actor_name'] as String?) ?? (d['actor_uid'] as String?) ?? '',
      dateKey: (d['date_key'] as String?) ?? '',
      createdAt: created,
    );
  }
}

final _patientWalletLedgerProvider =
    StreamProvider.autoDispose.family<List<_WalletLedgerEntry>, String>((
  ref,
  userId,
) {
  return FirebaseFirestore.instance
      .collection('users')
      .doc(userId)
      .collection('wallet_transactions')
      .orderBy('created_at', descending: true)
      .limit(30)
      .snapshots()
      .map((snap) => snap.docs.map(_WalletLedgerEntry.fromDoc).toList());
});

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
    final ledgerAsync = ref.watch(_patientWalletLedgerProvider(widget.userId));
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
                        : () => _openAdjustDialog(
                              context,
                              ref,
                              isAr,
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
                    onPressed: () => _openAdjustDialog(
                      context,
                      ref,
                      isAr,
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
              final ledgerEntries = ledgerAsync.valueOrNull ?? const [];
              final visibleEntries = _showAllLedger
                  ? ledgerEntries
                  : ledgerEntries.take(6).toList();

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
                  if (visibleEntries.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Text(
                          isAr
                              ? 'سجل محفظة المستخدم (${ledgerEntries.length})'
                              : 'Wallet Audit Ledger (${ledgerEntries.length})',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: widget.isDark
                                ? AppColors.adminTextSecondary
                                : AppColors.textSecondary,
                          ),
                        ),
                        const Spacer(),
                        if (ledgerEntries.length > 6)
                          TextButton(
                            onPressed: () => setState(
                              () => _showAllLedger = !_showAllLedger,
                            ),
                            child: Text(
                              _showAllLedger
                                  ? (isAr ? 'عرض أقل' : 'Show less')
                                  : (isAr ? 'عرض الكل' : 'Show all'),
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ...visibleEntries.map((tx) {
                      final positive = tx.amount >= 0;
                      final dateLabel = tx.createdAt != null
                          ? DateFormat('yyyy/MM/dd HH:mm').format(tx.createdAt!)
                          : tx.dateKey;
                      final title = isAr ? tx.titleAr : tx.titleEn;
                      return Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: widget.isDark
                              ? Colors.white.withValues(alpha: 0.03)
                              : const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: widget.isDark
                                ? AppColors.adminBorder
                                : AppColors.borderLight,
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: (positive
                                        ? AppColors.statusSuccess
                                        : AppColors.statusDanger)
                                    .withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                '${positive ? '+' : ''}${tx.amount}',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12.5,
                                  color: positive
                                      ? AppColors.statusSuccess
                                      : AppColors.statusDanger,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    title,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: widget.isDark
                                          ? Colors.white
                                          : AppColors.textPrimary,
                                    ),
                                  ),
                                  if (tx.reason.isNotEmpty)
                                    Text(
                                      isAr
                                          ? 'السبب: ${tx.reason}'
                                          : 'Reason: ${tx.reason}',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: widget.isDark
                                            ? AppColors.adminTextSecondary
                                            : AppColors.textSecondary,
                                      ),
                                    ),
                                  if (tx.actorName.isNotEmpty)
                                    Text(
                                      isAr
                                          ? 'نفّذها: ${tx.actorName}'
                                          : 'By: ${tx.actorName}',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: widget.isDark
                                            ? Colors.white54
                                            : AppColors.textMuted,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  dateLabel,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: widget.isDark
                                        ? AppColors.adminTextSecondary
                                        : AppColors.textMuted,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  isAr
                                      ? 'الرصيد: ${tx.balanceAfter}'
                                      : 'Bal: ${tx.balanceAfter}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFFD97706),
                                  ),
                                ),
                              ],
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
    bool isAr, {
    required int currentBalance,
    required bool initialDeduct,
  }) async {
    final deltaCtrl = TextEditingController(
      text: initialDeduct ? (currentBalance >= 15 ? '15' : '$currentBalance') : '1',
    );
    final reasonCtrl = TextEditingController(
      text: initialDeduct && currentBalance >= 15
          ? (isAr
              ? kCoinRedemptionPresets.first.defaultReasonAr
              : kCoinRedemptionPresets.first.defaultReasonEn)
          : '',
    );
    bool isDeduct = initialDeduct;
    bool notifyUser = true;
    bool submitting = false;

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final parsedAmount = int.tryParse(deltaCtrl.text.trim()) ?? 0;
          final afterBalance = isDeduct
              ? currentBalance - parsedAmount
              : currentBalance + parsedAmount;
          final exceedsBalance = isDeduct && parsedAmount > currentBalance;

          return AlertDialog(
            title: Text(
              isAr
                  ? (isDeduct
                      ? 'خصم عملات ذهبية من رصيد العميل'
                      : 'تعديل رصيد العملات الذهبية')
                  : (isDeduct ? 'Redeem / Deduct Gold Coins' : 'Adjust Gold Coins'),
            ),
            content: SizedBox(
              width: 460,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFD97706).withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: const Color(0xFFD97706).withValues(alpha: 0.35),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            isAr ? 'الرصيد الحالي المتاح:' : 'Current Balance:',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          Text(
                            isAr ? '$currentBalance عملة ذهبية' : '$currentBalance coins',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: Color(0xFFD97706),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    SegmentedButton<bool>(
                      segments: [
                        ButtonSegment<bool>(
                          value: true,
                          label: Text(isAr ? 'خصم (-)' : 'Deduct (-)'),
                        ),
                        ButtonSegment<bool>(
                          value: false,
                          label: Text(isAr ? 'إضافة (+)' : 'Grant (+)'),
                        ),
                      ],
                      selected: {isDeduct},
                      onSelectionChanged: (s) =>
                          setDialogState(() => isDeduct = s.first),
                    ),
                    if (isDeduct) ...[
                      const SizedBox(height: 12),
                      Text(
                        isAr ? 'عتبات الخصم الجاهزة:' : 'Quick Redemption Thresholds:',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: kCoinRedemptionPresets.map((preset) {
                          final affordable = currentBalance >= preset.coins;
                          final selected = parsedAmount == preset.coins;
                          return ChoiceChip(
                            label: Text(isAr ? preset.labelAr : preset.labelEn),
                            selected: selected,
                            onSelected: affordable
                                ? (_) => setDialogState(() {
                                      deltaCtrl.text = '${preset.coins}';
                                      reasonCtrl.text = isAr
                                          ? preset.defaultReasonAr
                                          : preset.defaultReasonEn;
                                    })
                                : null,
                          );
                        }).toList(),
                      ),
                    ],
                    const SizedBox(height: 12),
                    TextField(
                      controller: deltaCtrl,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setDialogState(() {}),
                      decoration: InputDecoration(
                        labelText: isAr
                            ? 'المقدار (يمكن إدخال مقدار مخصص)'
                            : 'Coins amount (or custom)',
                        border: const OutlineInputBorder(),
                        errorText: exceedsBalance
                            ? (isAr
                                ? 'لا يسمح بخصم أكبر من الرصيد المتاح ($currentBalance)'
                                : 'Cannot exceed available balance ($currentBalance)')
                            : null,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: reasonCtrl,
                      maxLines: 2,
                      decoration: InputDecoration(
                        labelText: isAr
                            ? 'السبب (إلزامي ويُحفظ في سجل المحفظة)'
                            : 'Reason (required for wallet audit ledger)',
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    if (parsedAmount > 0 && !exceedsBalance) ...[
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          isAr
                              ? 'معاينة: $currentBalance ${isDeduct ? '-' : '+'} $parsedAmount = $afterBalance عملة'
                              : 'Preview: $currentBalance ${isDeduct ? '-' : '+'} $parsedAmount = $afterBalance coins',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 6),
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
            ),
            actions: [
              TextButton(
                onPressed: submitting ? null : () => Navigator.pop(dialogCtx),
                child: Text(isAr ? 'إلغاء' : 'Cancel'),
              ),
              ElevatedButton(
                onPressed: submitting || exceedsBalance
                    ? null
                    : () async {
                        final rawAmount =
                            int.tryParse(deltaCtrl.text.trim()) ?? 0;
                        final reason = reasonCtrl.text.trim();
                        final error = validateCoinAdjustmentInput(
                          currentBalance: currentBalance,
                          amount: rawAmount,
                          isDeduct: isDeduct,
                          reason: reason,
                          isAr: isAr,
                        );
                        if (error != null) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              backgroundColor: AppColors.statusDanger,
                              content: Text(error),
                            ),
                          );
                          return;
                        }

                        final nextBalance = isDeduct
                            ? currentBalance - rawAmount
                            : currentBalance + rawAmount;

                        // Explicit confirmation step showing Current / Delta / After balance.
                        final confirmed = await showDialog<bool>(
                          context: dialogCtx,
                          builder: (confirmCtx) => AlertDialog(
                            title: Text(
                              isAr
                                  ? (isDeduct
                                      ? 'تأكيد خصم العملات الذهبية'
                                      : 'تأكيد إضافة العملات الذهبية')
                                  : (isDeduct
                                      ? 'Confirm Gold Coin Deduction'
                                      : 'Confirm Gold Coin Credit'),
                            ),
                            content: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _ConfirmRow(
                                  label: isAr ? 'الرصيد الحالي:' : 'Current balance:',
                                  value: '$currentBalance',
                                ),
                                _ConfirmRow(
                                  label: isAr
                                      ? (isDeduct ? 'المقدار المخصوم:' : 'المقدار المضاف:')
                                      : (isDeduct ? 'Deducted amount:' : 'Added amount:'),
                                  value: '${isDeduct ? '-' : '+'}$rawAmount',
                                  valueColor: isDeduct
                                      ? AppColors.statusDanger
                                      : AppColors.statusSuccess,
                                ),
                                const Divider(),
                                _ConfirmRow(
                                  label: isAr ? 'الرصيد بعد العملية:' : 'Balance after:',
                                  value: '$nextBalance',
                                  bold: true,
                                  valueColor: const Color(0xFFD97706),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  isAr ? 'السبب: $reason' : 'Reason: $reason',
                                  style: const TextStyle(fontSize: 12.5),
                                ),
                              ],
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(confirmCtx, false),
                                child: Text(isAr ? 'تراجع' : 'Back'),
                              ),
                              FilledButton(
                                onPressed: () => Navigator.pop(confirmCtx, true),
                                style: FilledButton.styleFrom(
                                  backgroundColor: isDeduct
                                      ? AppColors.statusDanger
                                      : AppColors.primary,
                                ),
                                child: Text(isAr ? 'تأكيد التنفيذ' : 'Confirm'),
                              ),
                            ],
                          ),
                        );

                        if (confirmed != true) return;
                        setDialogState(() => submitting = true);
                        try {
                          final delta = isDeduct ? -rawAmount : rawAmount;
                          await ref
                              .read(adminGamificationActionsProvider)
                              .adjustUserGoldCoins(
                                userId: widget.userId,
                                delta: delta,
                                reason: reason,
                                notifyUser: notifyUser,
                              );
                          ref.invalidate(
                            patientGamificationProvider(widget.userId),
                          );
                          ref.invalidate(adminGamificationOverviewProvider);
                          if (dialogCtx.mounted) Navigator.pop(dialogCtx);
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                backgroundColor: AppColors.statusSuccess,
                                content: Text(
                                  isAr
                                      ? 'تم تحديث رصيد المحفظة وتسجيل العملية في السجل ($currentBalance → $nextBalance)'
                                      : 'Wallet updated ($currentBalance → $nextBalance)',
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
                  backgroundColor:
                      isDeduct ? const Color(0xFFD97706) : AppColors.primary,
                  foregroundColor: Colors.white,
                ),
                child: Text(isAr ? 'متابعة للتأكيد' : 'Review & Confirm'),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ConfirmRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;
  final bool bold;

  const _ConfirmRow({
    required this.label,
    required this.value,
    this.valueColor,
    this.bold = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label),
          Text(
            value,
            style: TextStyle(
              fontWeight: bold ? FontWeight.w800 : FontWeight.w700,
              fontSize: bold ? 15 : 13.5,
              color: valueColor,
            ),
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
