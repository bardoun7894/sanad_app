import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../providers/admin_gamification_provider.dart';
import 'patient_wallet_models.dart';

/// Opens the admin Gold Coin deduction / adjustment modal with preset
/// thresholds (15/30/60), balance check, mandatory reason, and confirmation step.
Future<void> showPatientCoinAdjustDialog(
  BuildContext context,
  WidgetRef ref, {
  required String userId,
  required bool isAr,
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
                          isAr
                              ? '$currentBalance عملة ذهبية'
                              : '$currentBalance coins',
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
                      isAr
                          ? 'عتبات الخصم الجاهزة:'
                          : 'Quick Redemption Thresholds:',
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
                                label: isAr
                                    ? 'الرصيد الحالي:'
                                    : 'Current balance:',
                                value: '$currentBalance',
                              ),
                              _ConfirmRow(
                                label: isAr
                                    ? (isDeduct
                                        ? 'المقدار المخصوم:'
                                        : 'المقدار المضاف:')
                                    : (isDeduct
                                        ? 'Deducted amount:'
                                        : 'Added amount:'),
                                value: '${isDeduct ? '-' : '+'}$rawAmount',
                                valueColor: isDeduct
                                    ? AppColors.statusDanger
                                    : AppColors.statusSuccess,
                              ),
                              const Divider(),
                              _ConfirmRow(
                                label: isAr
                                    ? 'الرصيد بعد العملية:'
                                    : 'Balance after:',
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
