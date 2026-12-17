import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_colors.dart';
import 'patient_wallet_models.dart';

/// Renders the user's full Gold Coin wallet transaction ledger below their
/// balance (date, signed amount, exact written reason, and executor).
class PatientWalletLedgerSection extends StatelessWidget {
  final AsyncValue<List<WalletLedgerEntry>> ledgerAsync;
  final bool isAr;
  final bool isDark;
  final bool showAll;
  final VoidCallback onToggleShowAll;

  const PatientWalletLedgerSection({
    super.key,
    required this.ledgerAsync,
    required this.isAr,
    required this.isDark,
    required this.showAll,
    required this.onToggleShowAll,
  });

  @override
  Widget build(BuildContext context) {
    return ledgerAsync.when(
      loading: () => Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            const SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: 8),
            Text(
              isAr
                  ? 'جاري تحميل سجل عمليات المحفظة...'
                  : 'Loading wallet transaction log...',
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
      error: (err, _) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: AppColors.statusDanger.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: AppColors.statusDanger.withValues(alpha: 0.3),
          ),
        ),
        child: Text(
          isAr
              ? 'تعذر تحميل سجل عمليات المحفظة: $err'
              : 'Failed to load wallet transaction log: $err',
          style: const TextStyle(
            fontSize: 12,
            color: AppColors.statusDanger,
          ),
        ),
      ),
      data: (ledgerEntries) {
        final visibleEntries =
            showAll ? ledgerEntries : ledgerEntries.take(10).toList();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  isAr
                      ? 'سجل عمليات المحفظة (${ledgerEntries.length})'
                      : 'Wallet Transaction Log (${ledgerEntries.length})',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: isDark
                        ? AppColors.adminTextSecondary
                        : AppColors.textSecondary,
                  ),
                ),
                const Spacer(),
                if (ledgerEntries.length > 10)
                  TextButton(
                    onPressed: onToggleShowAll,
                    child: Text(
                      showAll
                          ? (isAr ? 'عرض أقل' : 'Show less')
                          : (isAr
                              ? 'عرض السجل الكامل (${ledgerEntries.length})'
                              : 'Show all (${ledgerEntries.length})'),
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            if (ledgerEntries.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.02)
                      : const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isDark
                        ? AppColors.adminBorder
                        : AppColors.borderLight,
                  ),
                ),
                child: Text(
                  isAr
                      ? 'لا توجد عمليات مسجّلة في محفظة هذا المستخدم بعد.'
                      : 'No wallet transactions recorded for this user yet.',
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark
                        ? AppColors.adminTextSecondary
                        : AppColors.textSecondary,
                  ),
                ),
              )
            else
              ...visibleEntries.map((tx) {
                final positive = tx.amount >= 0;
                final dateLabel = tx.createdAt != null
                    ? DateFormat('yyyy/MM/dd HH:mm').format(tx.createdAt!)
                    : (tx.dateKey.isNotEmpty ? tx.dateKey : '—');
                final title = isAr ? tx.titleAr : tx.titleEn;
                final reasonText = tx.effectiveReason(isAr);
                final executorText = tx.executorLabel(isAr);

                return Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.03)
                        : const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isDark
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
                                color: isDark
                                    ? Colors.white
                                    : AppColors.textPrimary,
                              ),
                            ),
                            Text(
                              isAr
                                  ? 'السبب: $reasonText'
                                  : 'Reason: $reasonText',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: isDark
                                    ? AppColors.adminTextSecondary
                                    : AppColors.textSecondary,
                              ),
                            ),
                            Text(
                              isAr
                                  ? 'المنفّذ: $executorText'
                                  : 'Executed by: $executorText',
                              style: TextStyle(
                                fontSize: 11,
                                color: isDark
                                    ? Colors.white60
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
                              color: isDark
                                  ? AppColors.adminTextSecondary
                                  : AppColors.textMuted,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            isAr
                                ? 'الرصيد بعد العملية: ${tx.balanceAfter}'
                                : 'Balance after: ${tx.balanceAfter}',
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
        );
      },
    );
  }
}
