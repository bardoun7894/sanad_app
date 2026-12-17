import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../gamification/models/monthly_gamification_models.dart';

class CoinHolderSummary {
  final String uid;
  final String name;
  final int goldCoins;
  final int currentStreak;
  final int monthCompleted;
  final String equippedBadgeTier;

  const CoinHolderSummary({
    required this.uid,
    required this.name,
    required this.goldCoins,
    required this.currentStreak,
    required this.monthCompleted,
    required this.equippedBadgeTier,
  });

  factory CoinHolderSummary.fromMap(Map<String, dynamic> map) {
    return CoinHolderSummary(
      uid: (map['uid'] as String?) ?? '',
      name: (map['name'] as String?) ?? '',
      goldCoins: (map['goldCoins'] as num?)?.toInt() ?? 0,
      currentStreak: (map['currentStreak'] as num?)?.toInt() ?? 0,
      monthCompleted: (map['monthCompleted'] as num?)?.toInt() ?? 0,
      equippedBadgeTier: (map['equippedBadgeTier'] as String?) ?? 'none',
    );
  }
}

class RetentionHealthStats {
  final int totalUsers;
  final int pushOptInCount;
  final int pushOptInRate;
  final int dailyRemindersOptInCount;
  final int dailyRemindersOptInRate;
  final int morningAnchorsSentToday;
  final int comebackD7Sent;
  final int comebackD14Sent;

  const RetentionHealthStats({
    this.totalUsers = 0,
    this.pushOptInCount = 0,
    this.pushOptInRate = 0,
    this.dailyRemindersOptInCount = 0,
    this.dailyRemindersOptInRate = 0,
    this.morningAnchorsSentToday = 0,
    this.comebackD7Sent = 0,
    this.comebackD14Sent = 0,
  });

  factory RetentionHealthStats.fromMap(Map<String, dynamic> map) {
    return RetentionHealthStats(
      totalUsers: (map['totalUsers'] as num?)?.toInt() ?? 0,
      pushOptInCount: (map['pushOptInCount'] as num?)?.toInt() ?? 0,
      pushOptInRate: (map['pushOptInRate'] as num?)?.toInt() ?? 0,
      dailyRemindersOptInCount:
          (map['dailyRemindersOptInCount'] as num?)?.toInt() ?? 0,
      dailyRemindersOptInRate:
          (map['dailyRemindersOptInRate'] as num?)?.toInt() ?? 0,
      morningAnchorsSentToday:
          (map['morningAnchorsSentToday'] as num?)?.toInt() ?? 0,
      comebackD7Sent: (map['comebackD7Sent'] as num?)?.toInt() ?? 0,
      comebackD14Sent: (map['comebackD14Sent'] as num?)?.toInt() ?? 0,
    );
  }
}

class GamificationOverview {
  final String yearMonth;
  final String todayKey;
  final int totalGoldCoins;
  final int monthGoldCoins;
  final int activeCoinHolders;
  final List<CoinHolderSummary> topHolders;
  final List<CoinHolderSummary> milestoneHolders;
  final int startedToday;
  final int completedToday;
  final int monthCompletions;
  final int monthActiveParticipants;
  final int activeStreaks;
  final int goldBadges;
  final int silverBadges;
  final int bronzeBadges;
  final int totalBadges;
  final int totalReels;
  final int publishedReels;
  final int totalReelViews;
  final int totalReelLikes;
  final int officialPostsCount;
  final int communityPostsCount;
  final RetentionHealthStats retention;

  const GamificationOverview({
    this.yearMonth = '',
    this.todayKey = '',
    this.totalGoldCoins = 0,
    this.monthGoldCoins = 0,
    this.activeCoinHolders = 0,
    this.topHolders = const [],
    this.milestoneHolders = const [],
    this.startedToday = 0,
    this.completedToday = 0,
    this.monthCompletions = 0,
    this.monthActiveParticipants = 0,
    this.activeStreaks = 0,
    this.goldBadges = 0,
    this.silverBadges = 0,
    this.bronzeBadges = 0,
    this.totalBadges = 0,
    this.totalReels = 0,
    this.publishedReels = 0,
    this.totalReelViews = 0,
    this.totalReelLikes = 0,
    this.officialPostsCount = 0,
    this.communityPostsCount = 0,
    this.retention = const RetentionHealthStats(),
  });

  factory GamificationOverview.fromMap(Map<String, dynamic> map) {
    Map<String, dynamic> sub(String key) {
      final raw = map[key];
      if (raw is Map) {
        return raw.map((k, v) => MapEntry(k.toString(), v));
      }
      return const {};
    }

    final coins = sub('coins');
    final challenges = sub('challenges');
    final badges = sub('badges');
    final reels = sub('reels');
    final community = sub('community');
    final retention = sub('retention');

    final holdersRaw = (coins['topHolders'] as List?) ?? const [];
    final holders = holdersRaw
        .whereType<Map>()
        .map(
          (m) => CoinHolderSummary.fromMap(
            m.map((k, v) => MapEntry(k.toString(), v)),
          ),
        )
        .toList();

    final milestoneRaw = (coins['milestoneHolders'] as List?) ?? const [];
    final milestoneHolders = milestoneRaw.isNotEmpty
        ? milestoneRaw
            .whereType<Map>()
            .map(
              (m) => CoinHolderSummary.fromMap(
                m.map((k, v) => MapEntry(k.toString(), v)),
              ),
            )
            .toList()
        : holders.where((h) => h.goldCoins >= 15).toList();

    return GamificationOverview(
      yearMonth: (map['yearMonth'] as String?) ?? '',
      todayKey: (map['todayKey'] as String?) ?? '',
      totalGoldCoins: (coins['totalGoldCoins'] as num?)?.toInt() ?? 0,
      monthGoldCoins: (coins['monthGoldCoins'] as num?)?.toInt() ?? 0,
      activeCoinHolders: (coins['activeCoinHolders'] as num?)?.toInt() ?? 0,
      topHolders: holders,
      milestoneHolders: milestoneHolders,
      startedToday: (challenges['startedToday'] as num?)?.toInt() ?? 0,
      completedToday: (challenges['completedToday'] as num?)?.toInt() ?? 0,
      monthCompletions: (challenges['monthCompletions'] as num?)?.toInt() ?? 0,
      monthActiveParticipants:
          (challenges['monthActiveParticipants'] as num?)?.toInt() ?? 0,
      activeStreaks: (challenges['activeStreaks'] as num?)?.toInt() ?? 0,
      goldBadges: (badges['gold'] as num?)?.toInt() ?? 0,
      silverBadges: (badges['silver'] as num?)?.toInt() ?? 0,
      bronzeBadges: (badges['bronze'] as num?)?.toInt() ?? 0,
      totalBadges: (badges['total'] as num?)?.toInt() ?? 0,
      totalReels: (reels['total'] as num?)?.toInt() ?? 0,
      publishedReels: (reels['published'] as num?)?.toInt() ?? 0,
      totalReelViews: (reels['totalViews'] as num?)?.toInt() ?? 0,
      totalReelLikes: (reels['totalLikes'] as num?)?.toInt() ?? 0,
      officialPostsCount: (community['officialPostsCount'] as num?)?.toInt() ?? 0,
      communityPostsCount:
          (community['communityPostsCount'] as num?)?.toInt() ?? 0,
      retention: RetentionHealthStats.fromMap(retention),
    );
  }
}

class PatientGamificationSnapshot {
  final GamificationSummary summary;
  final List<MonthlyBadge> badges;
  final List<WalletTransaction> recentTransactions;

  const PatientGamificationSnapshot({
    this.summary = const GamificationSummary(),
    this.badges = const [],
    this.recentTransactions = const [],
  });
}

/// Calls `adminGetGamificationOverview` Cloud Function for live dashboard KPIs.
final adminGamificationOverviewProvider =
    FutureProvider.autoDispose<GamificationOverview>((ref) async {
      final callable = FirebaseFunctions.instanceFor(region: 'us-central1')
          .httpsCallable(
            'adminGetGamificationOverview',
            options: HttpsCallableOptions(
              timeout: const Duration(seconds: 30),
            ),
          );
      final result = await callable.call<dynamic>(const <String, dynamic>{});
      final raw = result.data;
      if (raw is Map) {
        return GamificationOverview.fromMap(
          raw.map((k, v) => MapEntry(k.toString(), v)),
        );
      }
      return const GamificationOverview();
    });

/// Loads a single patient's Gold Coin wallet, streak summary, monthly badges,
/// and recent wallet ledger entries for `ClinicPatientProfileScreen`.
final patientGamificationProvider = FutureProvider.autoDispose
    .family<PatientGamificationSnapshot, String>((ref, userId) async {
      final db = FirebaseFirestore.instance;
      final userRef = db.collection('users').doc(userId);

      final results = await Future.wait([
        userRef.collection('gamification').doc('summary').get(),
        userRef
            .collection('monthly_badges')
            .orderBy('year_month', descending: true)
            .limit(12)
            .get(),
        userRef
            .collection('wallet_transactions')
            .orderBy('created_at', descending: true)
            .limit(8)
            .get(),
      ]);

      final summaryDoc = results[0] as DocumentSnapshot;
      final badgesSnap = results[1] as QuerySnapshot;
      final txSnap = results[2] as QuerySnapshot;

      final summary = summaryDoc.exists
          ? GamificationSummary.fromFirestore(summaryDoc)
          : const GamificationSummary();
      final badges = badgesSnap.docs
          .map((d) => MonthlyBadge.fromFirestore(d))
          .toList();
      final txs = txSnap.docs
          .map((d) => WalletTransaction.fromFirestore(d))
          .toList();

      return PatientGamificationSnapshot(
        summary: summary,
        badges: badges,
        recentTransactions: txs,
      );
    });

class AdminGamificationActions {
  final FirebaseFunctions _functions;

  AdminGamificationActions({FirebaseFunctions? functions})
    : _functions =
          functions ?? FirebaseFunctions.instanceFor(region: 'us-central1');

  Future<Map<String, dynamic>> adjustUserGoldCoins({
    required String userId,
    required int delta,
    required String reason,
    bool notifyUser = false,
  }) async {
    final callable = _functions.httpsCallable('adminAdjustUserGoldCoins');
    final res = await callable.call<dynamic>({
      'userId': userId,
      'delta': delta,
      'reason': reason,
      'notifyUser': notifyUser,
    });
    final raw = res.data;
    if (raw is Map) {
      return raw.map((k, v) => MapEntry(k.toString(), v));
    }
    return const {};
  }

  Future<Map<String, dynamic>> seedMonthlyChallenges({
    required String yearMonth,
    bool overwrite = false,
  }) async {
    final callable = _functions.httpsCallable('adminSeedMonthlyChallenges');
    final res = await callable.call<dynamic>({
      'yearMonth': yearMonth,
      'overwrite': overwrite,
    });
    final raw = res.data;
    if (raw is Map) {
      return raw.map((k, v) => MapEntry(k.toString(), v));
    }
    return const {};
  }

  Future<Map<String, dynamic>> triggerMonthlyBadgeEvaluation({
    required String yearMonth,
  }) async {
    final callable = _functions.httpsCallable(
      'adminTriggerMonthlyBadgeEvaluation',
    );
    final res = await callable.call<dynamic>({'yearMonth': yearMonth});
    final raw = res.data;
    if (raw is Map) {
      return raw.map((k, v) => MapEntry(k.toString(), v));
    }
    return const {};
  }
}

final adminGamificationActionsProvider = Provider<AdminGamificationActions>(
  (ref) => AdminGamificationActions(),
);
