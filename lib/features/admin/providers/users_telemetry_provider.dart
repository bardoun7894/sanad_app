import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Lightweight per-user telemetry hydrated alongside `AdminUsersState` without
/// modifying `admin_users_provider.dart` (keeps parallel branches conflict-free).
class UserTelemetry {
  final int goldCoins;
  final DateTime? lastActiveAt;
  final int profileReminderCount;

  const UserTelemetry({
    this.goldCoins = 0,
    this.lastActiveAt,
    this.profileReminderCount = 0,
  });
}

/// Reward tier label for a user's current Gold Coin balance.
/// Returns null below 15 coins.
String? coinMilestoneLabel(int coins, {required bool isAr}) {
  if (coins >= 60) {
    return isAr ? 'جلسة مجانية (٦٠+)' : 'Free Session (60+)';
  }
  if (coins >= 30) {
    return isAr ? 'خصم ٢٠٪ (٣٠+)' : '20% Discount (30+)';
  }
  if (coins >= 15) {
    return isAr ? 'خصم ١٠٪ (١٥+)' : '10% Discount (15+)';
  }
  return null;
}

/// Formats a user's last activity timestamp as a concise Arabic/English label.
String formatRelativeActivity(
  DateTime? dt, {
  required bool isAr,
  DateTime? now,
}) {
  if (dt == null) return '—';
  final refNow = now ?? DateTime.now();
  final diff = refNow.difference(dt);
  if (diff.inMinutes < 1) {
    return isAr ? 'الآن' : 'Just now';
  }
  if (diff.inMinutes < 60) {
    return isAr ? 'منذ ${diff.inMinutes} د' : '${diff.inMinutes}m ago';
  }
  if (diff.inHours < 24) {
    return isAr ? 'منذ ${diff.inHours} س' : '${diff.inHours}h ago';
  }
  if (diff.inDays < 7) {
    return isAr ? 'منذ ${diff.inDays} ي' : '${diff.inDays}d ago';
  }
  return '${dt.day}/${dt.month}/${dt.year}';
}

DateTime? _parseTs(dynamic raw) {
  if (raw == null) return null;
  if (raw is Timestamp) return raw.toDate();
  if (raw is DateTime) return raw;
  if (raw is String) return DateTime.tryParse(raw);
  if (raw is int) return DateTime.fromMillisecondsSinceEpoch(raw);
  return null;
}

/// Loads Gold Coin balances and last-activity timestamps for all users.
final usersTelemetryProvider =
    FutureProvider.autoDispose<Map<String, UserTelemetry>>((ref) async {
  final db = FirebaseFirestore.instance;

  final coinsByUid = <String, int>{};
  final lastActiveByUid = <String, DateTime>{};
  final reminderCountByUid = <String, int>{};

  // 1. Authoritative Gold Coins from users/{uid}/gamification/summary
  try {
    final gamSnap = await db.collectionGroup('gamification').get();
    for (final doc in gamSnap.docs) {
      if (doc.id != 'summary') continue;
      final parentUserId = doc.reference.parent.parent?.id;
      if (parentUserId == null || parentUserId.isEmpty) continue;
      final data = doc.data();
      final coins = (data['gold_coins'] as num?)?.toInt() ?? 0;
      coinsByUid[parentUserId] = coins < 0 ? 0 : coins;
      final updated = _parseTs(data['updated_at']);
      if (updated != null) {
        final prev = lastActiveByUid[parentUserId];
        if (prev == null || updated.isAfter(prev)) {
          lastActiveByUid[parentUserId] = updated;
        }
      }
    }
  } catch (_) {
    // Graceful fallback if collectionGroup index or permission is unavailable.
  }

  // 2. Last activity & reminder count from users/{uid}
  try {
    final usersSnap = await db.collection('users').get();
    for (final doc in usersSnap.docs) {
      final data = doc.data();
      final uid = doc.id;
      final candidates = <DateTime?>[
        _parseTs(data['last_active_at']),
        _parseTs(data['last_seen_at']),
        _parseTs(data['last_login_at']),
        _parseTs(data['updated_at']),
        _parseTs(data['created_at']),
      ].whereType<DateTime>();
      if (candidates.isNotEmpty) {
        candidates.reduce((a, b) => a.isAfter(b) ? a : b);
        final latest = candidates.reduce((a, b) => a.isAfter(b) ? a : b);
        final prev = lastActiveByUid[uid];
        if (prev == null || latest.isAfter(prev)) {
          lastActiveByUid[uid] = latest;
        }
      }
      final rem = (data['profile_reminder_count'] as num?)?.toInt() ?? 0;
      if (rem > 0) {
        reminderCountByUid[uid] = rem;
      }
      if (!coinsByUid.containsKey(uid)) {
        final fallbackCoins = (data['gold_coins'] as num?)?.toInt() ?? 0;
        if (fallbackCoins > 0) coinsByUid[uid] = fallbackCoins;
      }
    }
  } catch (_) {
    // Fallback to empty map entries.
  }

  final allUids = <String>{
    ...coinsByUid.keys,
    ...lastActiveByUid.keys,
    ...reminderCountByUid.keys,
  };
  return {
    for (final uid in allUids)
      uid: UserTelemetry(
        goldCoins: coinsByUid[uid] ?? 0,
        lastActiveAt: lastActiveByUid[uid],
        profileReminderCount: reminderCountByUid[uid] ?? 0,
      ),
  };
});
