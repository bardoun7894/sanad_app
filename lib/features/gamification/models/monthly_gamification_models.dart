import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

/// Monthly achievement badge tiers (exact thresholds: 100% / 66% / 50%).
enum MonthlyBadgeTier {
  none,
  bronze,
  silver,
  gold;

  static MonthlyBadgeTier fromWire(String? value) {
    switch ((value ?? '').toLowerCase()) {
      case 'gold':
        return MonthlyBadgeTier.gold;
      case 'silver':
        return MonthlyBadgeTier.silver;
      case 'bronze':
        return MonthlyBadgeTier.bronze;
      default:
        return MonthlyBadgeTier.none;
    }
  }

  String get wireValue => name;

  String get assetPath {
    switch (this) {
      case MonthlyBadgeTier.gold:
        return 'assets/icons/soft_glass/badge_gold.svg';
      case MonthlyBadgeTier.silver:
        return 'assets/icons/soft_glass/badge_silver.svg';
      case MonthlyBadgeTier.bronze:
        return 'assets/icons/soft_glass/badge_bronze.svg';
      case MonthlyBadgeTier.none:
        return 'assets/icons/soft_glass/badge_empty.svg';
    }
  }

  String title({required bool isArabic}) {
    switch (this) {
      case MonthlyBadgeTier.gold:
        return isArabic ? 'بطل الشهر' : 'Gold Master';
      case MonthlyBadgeTier.silver:
        return isArabic ? 'الملتزم النفسي' : 'Silver Achiever';
      case MonthlyBadgeTier.bronze:
        return isArabic ? 'خطوة السند' : 'Bronze Progress';
      case MonthlyBadgeTier.none:
        return isArabic ? 'بدون شارة' : 'No Badge';
    }
  }

  String tierLabel({required bool isArabic}) {
    switch (this) {
      case MonthlyBadgeTier.gold:
        return isArabic ? 'الشارة الذهبية' : 'Gold Tier';
      case MonthlyBadgeTier.silver:
        return isArabic ? 'الشارة الفضية' : 'Silver Tier';
      case MonthlyBadgeTier.bronze:
        return isArabic ? 'الشارة البرونزية' : 'Bronze Tier';
      case MonthlyBadgeTier.none:
        return isArabic ? 'قيد التقدم' : 'In Progress';
    }
  }

  int get thresholdPercent {
    switch (this) {
      case MonthlyBadgeTier.gold:
        return 100;
      case MonthlyBadgeTier.silver:
        return 66;
      case MonthlyBadgeTier.bronze:
        return 50;
      case MonthlyBadgeTier.none:
        return 0;
    }
  }

  List<Color> get ringGradient {
    switch (this) {
      case MonthlyBadgeTier.gold:
        return const [Color(0xFFF6D365), Color(0xFFD99B26), Color(0xFFFFE28A)];
      case MonthlyBadgeTier.silver:
        return const [Color(0xFFE2E8F0), Color(0xFF93C5FD), Color(0xFFCBD5E1)];
      case MonthlyBadgeTier.bronze:
        return const [Color(0xFFD99B66), Color(0xFFA8653A), Color(0xFFE6B589)];
      case MonthlyBadgeTier.none:
        return const [Color(0xFFCBD5E1), Color(0xFF94A3B8)];
    }
  }

  Color get accentColor {
    switch (this) {
      case MonthlyBadgeTier.gold:
        return const Color(0xFFD99B26);
      case MonthlyBadgeTier.silver:
        return const Color(0xFF3B82F6);
      case MonthlyBadgeTier.bronze:
        return const Color(0xFFB46B3C);
      case MonthlyBadgeTier.none:
        return const Color(0xFF64748B);
    }
  }
}

enum DailyChallengeLogStatus {
  notStarted,
  started,
  completed,
  expired;

  static DailyChallengeLogStatus fromWire(String? value) {
    switch ((value ?? '').toLowerCase()) {
      case 'started':
        return DailyChallengeLogStatus.started;
      case 'completed':
        return DailyChallengeLogStatus.completed;
      case 'expired':
        return DailyChallengeLogStatus.expired;
      default:
        return DailyChallengeLogStatus.notStarted;
    }
  }
}

/// Pure date and threshold calculations mirroring `functions/lib/monthlyGamification.js`.
class MonthlyGamificationMath {
  static const Duration tenHours = Duration(hours: 10);
  static const Duration twentyFourHours = Duration(hours: 24);

  static int daysInMonth(int year, int month) {
    return DateTime(year, month + 1, 0).day;
  }

  static String formatDateId(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static String formatYearMonth(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    return '$y-$m';
  }

  static MonthlyBadgeTier computeTier(int completedDays, int totalDays) {
    if (totalDays <= 0 || completedDays <= 0) return MonthlyBadgeTier.none;
    if (completedDays >= totalDays) return MonthlyBadgeTier.gold;
    final pct = (completedDays / totalDays) * 100.0;
    if (pct >= 66.0) return MonthlyBadgeTier.silver;
    if (pct >= 50.0) return MonthlyBadgeTier.bronze;
    return MonthlyBadgeTier.none;
  }

  static int requiredDaysForTier(int totalDays, MonthlyBadgeTier target) {
    if (totalDays <= 0) return 0;
    switch (target) {
      case MonthlyBadgeTier.gold:
        return totalDays;
      case MonthlyBadgeTier.silver:
        return (totalDays * 0.66).ceil();
      case MonthlyBadgeTier.bronze:
        return (totalDays * 0.50).ceil();
      case MonthlyBadgeTier.none:
        return 0;
    }
  }

  static MonthlyBadgeTier nextTargetTier(int completedDays, int totalDays) {
    final current = computeTier(completedDays, totalDays);
    switch (current) {
      case MonthlyBadgeTier.none:
        return MonthlyBadgeTier.bronze;
      case MonthlyBadgeTier.bronze:
        return MonthlyBadgeTier.silver;
      case MonthlyBadgeTier.silver:
        return MonthlyBadgeTier.gold;
      case MonthlyBadgeTier.gold:
        return MonthlyBadgeTier.gold;
    }
  }

  static int daysRemainingForTier(
    int completedDays,
    int totalDays,
    MonthlyBadgeTier target,
  ) {
    final req = requiredDaysForTier(totalDays, target);
    final diff = req - completedDays;
    return diff > 0 ? diff : 0;
  }

  static String formatMonthLabel(String yearMonth, {required bool isArabic}) {
    final parts = yearMonth.split('-');
    if (parts.length != 2) return yearMonth;
    final year = int.tryParse(parts[0]) ?? DateTime.now().year;
    final month = int.tryParse(parts[1]) ?? DateTime.now().month;
    const arMonths = [
      '',
      'يناير',
      'فبراير',
      'مارس',
      'أبريل',
      'مايو',
      'يونيو',
      'يوليو',
      'أغسطس',
      'سبتمبر',
      'أكتوبر',
      'نوفمبر',
      'ديسمبر',
    ];
    const enMonths = [
      '',
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    final safeMonth = month.clamp(1, 12);
    final label = isArabic ? arMonths[safeMonth] : enMonths[safeMonth];
    return '$label $year';
  }
}

DateTime? _parseTimestamp(dynamic value) {
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
  if (value is String) return DateTime.tryParse(value);
  return null;
}

class MonthlyChallengeLog {
  final String dateId;
  final String yearMonth;
  final String challengeId;
  final DailyChallengeLogStatus status;
  final DateTime? startedAt;
  final DateTime? unlockAt;
  final DateTime? completedAt;

  const MonthlyChallengeLog({
    required this.dateId,
    required this.yearMonth,
    required this.challengeId,
    required this.status,
    this.startedAt,
    this.unlockAt,
    this.completedAt,
  });

  factory MonthlyChallengeLog.fromFirestore(DocumentSnapshot doc) {
    final data = (doc.data() as Map<String, dynamic>?) ?? const {};
    return MonthlyChallengeLog.fromMap(data, fallbackId: doc.id);
  }

  factory MonthlyChallengeLog.fromMap(
    Map<String, dynamic> data, {
    String fallbackId = '',
  }) {
    final id = (data['date_key'] as String?) ?? fallbackId;
    final ym = (data['year_month'] as String?) ??
        (id.length >= 7 ? id.substring(0, 7) : '');
    final startedAt = _parseTimestamp(data['started_at']);
    final unlockAt = _parseTimestamp(data['unlock_at']) ??
        (startedAt?.add(MonthlyGamificationMath.tenHours));
    return MonthlyChallengeLog(
      dateId: id,
      yearMonth: ym,
      challengeId: (data['challenge_id'] as String?) ?? '',
      status: DailyChallengeLogStatus.fromWire(data['status'] as String?),
      startedAt: startedAt,
      unlockAt: unlockAt,
      completedAt: _parseTimestamp(data['completed_at']),
    );
  }

  /// Re-derives [unlockAt] from the challenge's current dashboard lock.
  MonthlyChallengeLog withLock(Duration lock) => MonthlyChallengeLog(
        dateId: dateId,
        yearMonth: yearMonth,
        challengeId: challengeId,
        status: status,
        startedAt: startedAt,
        unlockAt: startedAt?.add(lock) ?? unlockAt,
        completedAt: completedAt,
      );

  bool get isCompleted => status == DailyChallengeLogStatus.completed;
  bool get isStarted => status == DailyChallengeLogStatus.started;

  Duration remainingToUnlock(DateTime now) {
    if (!isStarted || unlockAt == null) return Duration.zero;
    final diff = unlockAt!.difference(now);
    return diff.isNegative ? Duration.zero : diff;
  }

  bool isExpiredAt(DateTime now) {
    if (status == DailyChallengeLogStatus.expired) return true;
    if (!isStarted || startedAt == null) return false;
    return now.difference(startedAt!) > MonthlyGamificationMath.twentyFourHours;
  }

  bool isReadyToCompleteAt(DateTime now) {
    if (!isStarted || unlockAt == null) return false;
    if (isExpiredAt(now)) return false;
    return !now.isBefore(unlockAt!);
  }

  /// Returns 0.0..1.0 progress across the verification lock window.
  double unlockProgress(DateTime now) {
    if (isCompleted) return 1.0;
    if (!isStarted || startedAt == null) return 0.0;
    final elapsedMs = now.difference(startedAt!).inMilliseconds;
    final totalMs = (unlockAt?.difference(startedAt!) ??
            MonthlyGamificationMath.tenHours)
        .inMilliseconds;
    if (elapsedMs <= 0) return 0.0;
    if (elapsedMs >= totalMs) return 1.0;
    return elapsedMs / totalMs;
  }
}

class MonthlyBadge {
  final String yearMonth;
  final MonthlyBadgeTier tier;
  final int completedDays;
  final int totalDays;
  final double completionPct;
  final DateTime? awardedAt;
  final bool isEquipped;
  final bool celebrated;

  const MonthlyBadge({
    required this.yearMonth,
    required this.tier,
    required this.completedDays,
    required this.totalDays,
    required this.completionPct,
    this.awardedAt,
    this.isEquipped = false,
    this.celebrated = false,
  });

  factory MonthlyBadge.fromFirestore(DocumentSnapshot doc) {
    final data = (doc.data() as Map<String, dynamic>?) ?? const {};
    return MonthlyBadge.fromMap(data, fallbackId: doc.id);
  }

  factory MonthlyBadge.fromMap(
    Map<String, dynamic> data, {
    String fallbackId = '',
  }) {
    final ym = (data['year_month'] as String?) ?? fallbackId;
    final completed = (data['completed_days'] as num?)?.toInt() ?? 0;
    final total = (data['total_days'] as num?)?.toInt() ?? 30;
    final pct = (data['completion_pct'] as num?)?.toDouble() ??
        (total > 0 ? (completed / total) * 100.0 : 0.0);
    return MonthlyBadge(
      yearMonth: ym,
      tier: MonthlyBadgeTier.fromWire(data['tier'] as String?),
      completedDays: completed,
      totalDays: total,
      completionPct: pct,
      awardedAt: _parseTimestamp(data['awarded_at']),
      isEquipped: (data['is_equipped'] as bool?) ?? false,
      celebrated: (data['celebrated'] as bool?) ?? false,
    );
  }
}

class GamificationSummary {
  final int currentStreak;
  final int longestStreak;
  final int totalChallengesCompleted;
  final String currentYearMonth;
  final int currentMonthCompleted;
  final int currentMonthTotalDays;
  final int goldCoins;
  final int currentMonthCoins;
  final bool badgePublicVisible;
  final MonthlyBadgeTier equippedBadgeTier;
  final String? equippedBadgeMonth;
  final String? pendingCelebrationMonth;
  final MonthlyBadgeTier pendingCelebrationTier;
  final String? lastCompletedDate;

  const GamificationSummary({
    this.currentStreak = 0,
    this.longestStreak = 0,
    this.totalChallengesCompleted = 0,
    this.currentYearMonth = '',
    this.currentMonthCompleted = 0,
    this.currentMonthTotalDays = 30,
    this.goldCoins = 0,
    this.currentMonthCoins = 0,
    this.badgePublicVisible = true,
    this.equippedBadgeTier = MonthlyBadgeTier.none,
    this.equippedBadgeMonth,
    this.pendingCelebrationMonth,
    this.pendingCelebrationTier = MonthlyBadgeTier.none,
    this.lastCompletedDate,
  });

  factory GamificationSummary.empty({DateTime? now}) {
    final ref = now ?? DateTime.now();
    return GamificationSummary(
      currentYearMonth: MonthlyGamificationMath.formatYearMonth(ref),
      currentMonthTotalDays: MonthlyGamificationMath.daysInMonth(
        ref.year,
        ref.month,
      ),
    );
  }

  factory GamificationSummary.fromFirestore(DocumentSnapshot doc) {
    if (!doc.exists) return GamificationSummary.empty();
    final data = (doc.data() as Map<String, dynamic>?) ?? const {};
    return GamificationSummary.fromMap(data);
  }

  factory GamificationSummary.fromMap(Map<String, dynamic> data) {
    final now = DateTime.now();
    final fallbackYm = MonthlyGamificationMath.formatYearMonth(now);
    final ym =
        (data['current_year_month'] as String?) ??
        (data['current_month'] as String?) ??
        fallbackYm;
    final parts = ym.split('-');
    final y = parts.length == 2 ? int.tryParse(parts[0]) ?? now.year : now.year;
    final m =
        parts.length == 2 ? int.tryParse(parts[1]) ?? now.month : now.month;
    final defaultTotal = MonthlyGamificationMath.daysInMonth(y, m);
    final totalCompleted =
        (data['total_challenges_completed'] as num?)?.toInt() ??
        (data['total_completed_all_time'] as num?)?.toInt() ??
        0;
    final monthTotal =
        (data['current_month_total_days'] as num?)?.toInt() ??
        (data['current_month_total'] as num?)?.toInt() ??
        defaultTotal;
    return GamificationSummary(
      currentStreak: (data['current_streak'] as num?)?.toInt() ?? 0,
      longestStreak: (data['longest_streak'] as num?)?.toInt() ?? 0,
      totalChallengesCompleted: totalCompleted,
      currentYearMonth: ym,
      currentMonthCompleted:
          (data['current_month_completed'] as num?)?.toInt() ?? 0,
      currentMonthTotalDays: monthTotal,
      goldCoins: (data['gold_coins'] as num?)?.toInt() ?? 0,
      currentMonthCoins: (data['current_month_coins'] as num?)?.toInt() ?? 0,
      badgePublicVisible: (data['badge_public_visible'] as bool?) ?? true,
      equippedBadgeTier: MonthlyBadgeTier.fromWire(
        data['equipped_badge_tier'] as String?,
      ),
      equippedBadgeMonth: data['equipped_badge_month'] as String?,
      pendingCelebrationMonth: data['pending_celebration_month'] as String?,
      pendingCelebrationTier: MonthlyBadgeTier.fromWire(
        data['pending_celebration_tier'] as String?,
      ),
      lastCompletedDate: data['last_completed_date'] as String?,
    );
  }

  GamificationSummary copyWith({
    int? currentStreak,
    int? longestStreak,
    int? totalChallengesCompleted,
    String? currentYearMonth,
    int? currentMonthCompleted,
    int? currentMonthTotalDays,
    int? goldCoins,
    int? currentMonthCoins,
    bool? badgePublicVisible,
    MonthlyBadgeTier? equippedBadgeTier,
    String? equippedBadgeMonth,
    String? pendingCelebrationMonth,
    MonthlyBadgeTier? pendingCelebrationTier,
    String? lastCompletedDate,
  }) {
    return GamificationSummary(
      currentStreak: currentStreak ?? this.currentStreak,
      longestStreak: longestStreak ?? this.longestStreak,
      totalChallengesCompleted:
          totalChallengesCompleted ?? this.totalChallengesCompleted,
      currentYearMonth: currentYearMonth ?? this.currentYearMonth,
      currentMonthCompleted:
          currentMonthCompleted ?? this.currentMonthCompleted,
      currentMonthTotalDays:
          currentMonthTotalDays ?? this.currentMonthTotalDays,
      goldCoins: goldCoins ?? this.goldCoins,
      currentMonthCoins: currentMonthCoins ?? this.currentMonthCoins,
      badgePublicVisible: badgePublicVisible ?? this.badgePublicVisible,
      equippedBadgeTier: equippedBadgeTier ?? this.equippedBadgeTier,
      equippedBadgeMonth: equippedBadgeMonth ?? this.equippedBadgeMonth,
      pendingCelebrationMonth:
          pendingCelebrationMonth ?? this.pendingCelebrationMonth,
      pendingCelebrationTier:
          pendingCelebrationTier ?? this.pendingCelebrationTier,
      lastCompletedDate: lastCompletedDate ?? this.lastCompletedDate,
    );
  }

  /// Badge tier to attach to public posts/comments (respects user privacy toggle).
  MonthlyBadgeTier get publicBadgeTier =>
      badgePublicVisible ? equippedBadgeTier : MonthlyBadgeTier.none;

  bool get hasPendingCelebration =>
      pendingCelebrationMonth != null &&
      pendingCelebrationMonth!.isNotEmpty &&
      pendingCelebrationTier != MonthlyBadgeTier.none;

  double get currentMonthProgress {
    if (currentMonthTotalDays <= 0) return 0.0;
    return (currentMonthCompleted / currentMonthTotalDays).clamp(0.0, 1.0);
  }

  MonthlyBadgeTier get projectedCurrentMonthTier =>
      MonthlyGamificationMath.computeTier(
        currentMonthCompleted,
        currentMonthTotalDays,
      );
}

/// Ledger entry in `users/{uid}/wallet_transactions/{txId}` for Sanad Gold Coins.
class WalletTransaction {
  final String id;
  final String type;
  final int amount;
  final String dateKey;
  final String yearMonth;
  final String challengeId;
  final String titleAr;
  final String titleEn;
  final String reason;
  final String actorUid;
  final String actorName;
  final int balanceAfter;
  final DateTime? createdAt;

  const WalletTransaction({
    required this.id,
    this.type = 'challenge_reward',
    required this.amount,
    this.dateKey = '',
    this.yearMonth = '',
    this.challengeId = '',
    this.titleAr = 'مكافأة إنجاز التحدي اليومي',
    this.titleEn = 'Daily Challenge Reward',
    this.reason = '',
    this.actorUid = '',
    this.actorName = '',
    this.balanceAfter = 0,
    this.createdAt,
  });

  factory WalletTransaction.fromFirestore(DocumentSnapshot doc) {
    final data = (doc.data() as Map<String, dynamic>?) ?? const {};
    return WalletTransaction.fromMap(data, fallbackId: doc.id);
  }

  factory WalletTransaction.fromMap(
    Map<String, dynamic> data, {
    required String fallbackId,
  }) {
    return WalletTransaction(
      id: fallbackId,
      type: (data['type'] as String?) ?? 'challenge_reward',
      amount: (data['amount'] as num?)?.toInt() ?? 0,
      dateKey: (data['date_key'] as String?) ?? fallbackId,
      yearMonth: (data['year_month'] as String?) ?? '',
      challengeId: (data['challenge_id'] as String?) ?? '',
      titleAr:
          (data['title_ar'] as String?) ?? 'مكافأة إنجاز التحدي اليومي',
      titleEn: (data['title_en'] as String?) ?? 'Daily Challenge Reward',
      reason: (data['reason'] as String?) ?? '',
      actorUid: (data['actor_uid'] as String?) ?? '',
      actorName: (data['actor_name'] as String?) ?? '',
      balanceAfter: (data['balance_after'] as num?)?.toInt() ?? 0,
      createdAt: _parseTimestamp(data['created_at']),
    );
  }

  String localizedTitle({required bool isArabic}) =>
      isArabic ? titleAr : titleEn;
}

