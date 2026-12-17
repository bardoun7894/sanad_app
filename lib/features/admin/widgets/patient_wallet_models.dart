import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
/// date, signed amount, mandatory reason, and executor (system vs named admin)
/// are always visible in the user's profile ledger.
class WalletLedgerEntry {
  final String id;
  final String type;
  final int amount;
  final int balanceAfter;
  final String titleAr;
  final String titleEn;
  final String reason;
  final String actorType;
  final String actorName;
  final String dateKey;
  final DateTime? createdAt;

  const WalletLedgerEntry({
    required this.id,
    this.type = '',
    required this.amount,
    required this.balanceAfter,
    required this.titleAr,
    required this.titleEn,
    required this.reason,
    this.actorType = '',
    required this.actorName,
    required this.dateKey,
    this.createdAt,
  });

  /// Effective sort timestamp: `createdAt` if present, else parsed `dateKey`.
  DateTime get sortTime {
    if (createdAt != null) return createdAt!;
    final parsed = DateTime.tryParse(dateKey);
    return parsed ?? DateTime.fromMillisecondsSinceEpoch(0);
  }

  /// Whether this entry was executed by an admin vs automatically by the system.
  bool get isAdminAction {
    if (actorType == 'admin') return true;
    if (actorType == 'system') return false;
    if (type == 'admin_grant' || type == 'admin_deduct') return true;
    return actorName.trim().isNotEmpty &&
        actorName.trim() != 'النظام تلقائياً' &&
        actorName.trim().toLowerCase() != 'system';
  }

  /// Localized executor label (named admin or automatic system).
  String executorLabel(bool isAr) {
    if (isAdminAction) {
      final name = actorName.trim();
      if (name.isNotEmpty) {
        return isAr ? 'مسؤول: $name' : 'Admin: $name';
      }
      return isAr ? 'مسؤول النظام' : 'Admin';
    }
    return isAr ? 'النظام تلقائياً' : 'System (auto)';
  }

  /// Effective reason text: exact written reason if present, else localized title.
  String effectiveReason(bool isAr) {
    final trimmed = reason.trim();
    if (trimmed.isNotEmpty) return trimmed;
    return isAr ? titleAr : titleEn;
  }

  factory WalletLedgerEntry.fromMap(String id, Map<String, dynamic> d) {
    final ts = d['created_at'];
    DateTime? created;
    if (ts is Timestamp) {
      created = ts.toDate();
    } else if (ts is DateTime) {
      created = ts;
    } else if (ts is String) {
      created = DateTime.tryParse(ts);
    }
    final rawAmount = (d['amount'] as num?) ?? (d['delta'] as num?);
    final rawType = (d['type'] as String?) ?? '';
    final rawActorType = (d['actor_type'] as String?) ?? '';
    final rawActorName = ((d['actor_name'] as String?) ??
            (d['actor_email'] as String?) ??
            (d['actor_uid'] as String?) ??
            '')
        .trim();

    return WalletLedgerEntry(
      id: id,
      type: rawType,
      amount: rawAmount?.toInt() ?? 0,
      balanceAfter: (d['balance_after'] as num?)?.toInt() ?? 0,
      titleAr: (d['title_ar'] as String?) ??
          (rawType == 'musaid_first_use'
              ? 'مكافأة أول استخدام لمساعد سند'
              : 'حركة عملات ذهبية'),
      titleEn: (d['title_en'] as String?) ??
          (rawType == 'musaid_first_use'
              ? 'First Musaid Sanad Use Reward'
              : 'Gold Coin Transaction'),
      reason: (d['reason'] as String?) ?? '',
      actorType: rawActorType,
      actorName: rawActorName,
      dateKey: (d['date_key'] as String?) ?? '',
      createdAt: created,
    );
  }

  factory WalletLedgerEntry.fromDoc(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    return WalletLedgerEntry.fromMap(doc.id, doc.data());
  }
}

final patientWalletLedgerProvider =
    StreamProvider.autoDispose.family<List<WalletLedgerEntry>, String>((
  ref,
  userId,
) {
  // Do NOT use `.orderBy('created_at')` or `.limit(30)`: Firestore silently
  // excludes legacy wallet docs missing `created_at` and caps full history.
  // Fetch the user's full wallet subcollection and sort newest-first locally.
  return FirebaseFirestore.instance
      .collection('users')
      .doc(userId)
      .collection('wallet_transactions')
      .snapshots()
      .map((snap) {
        final list = snap.docs.map(WalletLedgerEntry.fromDoc).toList()
          ..sort((a, b) => b.sortTime.compareTo(a.sortTime));
        return list;
      });
});
