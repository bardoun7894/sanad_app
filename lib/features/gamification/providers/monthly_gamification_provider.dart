import 'dart:async';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../auth/providers/auth_provider.dart';
import '../../engagement/providers/streak_provider.dart';
import '../models/monthly_gamification_models.dart';
import '../repositories/monthly_gamification_repository.dart';

/// Maps raw Firebase Functions codes / exceptions into friendly localized copy
/// so technical codes like `NOT_FOUND` are never surfaced directly to users.
String friendlyGamificationErrorMessage(
  String? errorCode, {
  required bool isArabic,
}) {
  final normalized = (errorCode ?? '').trim().toLowerCase();
  switch (normalized) {
    case 'not-found':
    case 'not_found':
    case 'unimplemented':
      return isArabic
          ? 'خدمة التحديات قيد التحديث حالياً، يرجى المحاولة بعد قليل'
          : 'Challenges service is currently updating, please try again shortly';
    case 'failed-precondition':
    case 'locked_10h':
      return isArabic
          ? 'يُفتح زر الإنجاز بعد مرور 10 ساعات من بدء التحدي'
          : 'Completion unlocks 10 hours after starting';
    case 'deadline-exceeded':
    case 'expired_24h':
      return isArabic
          ? 'انتهت مهلة هذا التحدي (24 ساعة)، يمكنك بدء تحدي اليوم الجديد'
          : 'The 24-hour completion window has expired';
    case 'unauthenticated':
    case 'permission-denied':
      return isArabic
          ? 'يرجى تسجيل الدخول للمتابعة'
          : 'Please sign in to continue';
    case 'unavailable':
    case 'network':
      return isArabic
          ? 'تعذّر الاتصال حالياً، تحقق من الإنترنت وحاول مجدداً'
          : 'Connection unavailable, please check your internet and try again';
    default:
      return isArabic
          ? 'تعذّر تنفيذ الطلب حالياً، يرجى المحاولة لاحقاً'
          : 'Could not complete the request right now, please try again later';
  }
}

@immutable
class MonthlyGamificationState {
  final GamificationSummary summary;
  final List<MonthlyChallengeLog> currentMonthLogs;
  final List<MonthlyBadge> badges;
  final List<WalletTransaction> walletTransactions;
  final Set<String> journalVisitedKeys;
  final bool isLoading;
  final bool isBusy;
  final String? errorCode;
  final String? errorMessage;

  const MonthlyGamificationState({
    required this.summary,
    this.currentMonthLogs = const [],
    this.badges = const [],
    this.walletTransactions = const [],
    this.journalVisitedKeys = const {},
    this.isLoading = false,
    this.isBusy = false,
    this.errorCode,
    this.errorMessage,
  });

  factory MonthlyGamificationState.initial({DateTime? now}) {
    return MonthlyGamificationState(
      summary: GamificationSummary.empty(now: now),
    );
  }

  static String journalVisitKey(String challengeId, {DateTime? now}) {
    final dateId = MonthlyGamificationMath.formatDateId(now ?? DateTime.now());
    return '$dateId|$challengeId';
  }

  bool hasVisitedJournalFor(String challengeId, {DateTime? now}) {
    return journalVisitedKeys.contains(
      journalVisitKey(challengeId, now: now),
    );
  }

  MonthlyChallengeLog? logForDate(DateTime date) {
    final targetId = MonthlyGamificationMath.formatDateId(date);
    for (final log in currentMonthLogs) {
      if (log.dateId == targetId) return log;
    }
    return null;
  }

  MonthlyChallengeLog? get todayLog => logForDate(DateTime.now());

  Set<int> get completedDayNumbers {
    final set = <int>{};
    for (final log in currentMonthLogs) {
      if (!log.isCompleted) continue;
      final parts = log.dateId.split('-');
      if (parts.length == 3) {
        final d = int.tryParse(parts[2]);
        if (d != null) set.add(d);
      }
    }
    return set;
  }

  String? localizedError({required bool isArabic}) {
    if (errorCode == null && errorMessage == null) return null;
    if (errorCode != null) {
      return friendlyGamificationErrorMessage(errorCode, isArabic: isArabic);
    }
    return friendlyGamificationErrorMessage(errorMessage, isArabic: isArabic);
  }

  MonthlyGamificationState copyWith({
    GamificationSummary? summary,
    List<MonthlyChallengeLog>? currentMonthLogs,
    List<MonthlyBadge>? badges,
    List<WalletTransaction>? walletTransactions,
    Set<String>? journalVisitedKeys,
    bool? isLoading,
    bool? isBusy,
    String? errorCode,
    String? errorMessage,
    bool clearError = false,
  }) {
    return MonthlyGamificationState(
      summary: summary ?? this.summary,
      currentMonthLogs: currentMonthLogs ?? this.currentMonthLogs,
      badges: badges ?? this.badges,
      walletTransactions: walletTransactions ?? this.walletTransactions,
      journalVisitedKeys: journalVisitedKeys ?? this.journalVisitedKeys,
      isLoading: isLoading ?? this.isLoading,
      isBusy: isBusy ?? this.isBusy,
      errorCode: clearError ? null : (errorCode ?? this.errorCode),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class MonthlyGamificationNotifier
    extends StateNotifier<MonthlyGamificationState> {
  static const _journalVisitedPrefKey = 'sanad_challenge_journal_visited_v1';

  final MonthlyGamificationRepository _repository;
  final String? _uid;

  StreamSubscription<GamificationSummary>? _summarySub;
  StreamSubscription<List<MonthlyChallengeLog>>? _logsSub;
  StreamSubscription<List<MonthlyBadge>>? _badgesSub;
  StreamSubscription<List<WalletTransaction>>? _walletSub;

  MonthlyGamificationNotifier({
    required MonthlyGamificationRepository repository,
    required String? uid,
  }) : _repository = repository,
       _uid = uid,
       super(MonthlyGamificationState.initial()) {
    _loadJournalVisitedKeys();
    if (_uid != null && _uid.isNotEmpty) {
      _subscribe(_uid);
    }
  }

  Future<void> _loadJournalVisitedKeys() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final stored = prefs.getStringList(_journalVisitedPrefKey) ?? const [];
      if (stored.isEmpty || !mounted) return;
      final todayPrefix =
          '${MonthlyGamificationMath.formatDateId(DateTime.now())}|';
      final todayOnly = stored
          .where((k) => k.startsWith(todayPrefix))
          .toSet();
      if (todayOnly.isNotEmpty) {
        state = state.copyWith(journalVisitedKeys: todayOnly);
      }
    } catch (e) {
      debugPrint('Failed loading challenge journal visit cache: $e');
    }
  }

  Future<void> recordJournalVisit(String challengeId) async {
    final key = MonthlyGamificationState.journalVisitKey(challengeId);
    final updated = Set<String>.from(state.journalVisitedKeys)..add(key);
    state = state.copyWith(journalVisitedKeys: updated);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_journalVisitedPrefKey, updated.toList());
    } catch (e) {
      debugPrint('Failed saving challenge journal visit cache: $e');
    }
  }

  void _subscribe(String uid) {
    final ym = MonthlyGamificationMath.formatYearMonth(DateTime.now());
    state = state.copyWith(isLoading: true, clearError: true);

    _summarySub = _repository.watchSummary(uid).listen(
      (summary) {
        state = state.copyWith(summary: summary, isLoading: false);
      },
      onError: (Object err) {
        debugPrint('MonthlyGamification summary stream error: $err');
        state = state.copyWith(isLoading: false);
      },
    );

    _logsSub = _repository.watchMonthLogs(uid, ym).listen(
      (logs) {
        state = state.copyWith(currentMonthLogs: logs);
      },
      onError: (Object err) {
        debugPrint('MonthlyGamification logs stream error: $err');
      },
    );

    _badgesSub = _repository.watchBadges(uid).listen(
      (badges) {
        state = state.copyWith(badges: badges);
      },
      onError: (Object err) {
        debugPrint('MonthlyGamification badges stream error: $err');
      },
    );

    _walletSub = _repository.watchWalletTransactions(uid).listen(
      (txs) {
        state = state.copyWith(walletTransactions: txs);
      },
      onError: (Object err) {
        debugPrint('MonthlyGamification wallet stream error: $err');
      },
    );
  }

  String _extractErrorCode(Object error) {
    if (error is FirebaseFunctionsException) {
      final details = error.details;
      if (details is Map && details['reason'] is String) {
        return details['reason'] as String;
      }
      return error.code;
    }
    final raw = error.toString().toLowerCase();
    if (raw.contains('not_found') || raw.contains('not-found')) {
      return 'not-found';
    }
    if (raw.contains('unavailable') || raw.contains('socket')) {
      return 'unavailable';
    }
    return 'unknown';
  }

  Future<bool> startTodayChallenge(String challengeId) async {
    if (_uid == null || _uid.isEmpty || state.isBusy) return false;
    state = state.copyWith(isBusy: true, clearError: true);
    try {
      await _repository.startDailyChallenge(challengeId: challengeId);
      state = state.copyWith(isBusy: false);
      return true;
    } catch (e) {
      final code = _extractErrorCode(e);
      state = state.copyWith(
        isBusy: false,
        errorCode: code,
        errorMessage: friendlyGamificationErrorMessage(code, isArabic: true),
      );
      return false;
    }
  }

  Future<bool> completeTodayChallenge({
    String? dateId,
    bool selfConfirmed = true,
    bool journalVisited = false,
  }) async {
    if (_uid == null || _uid.isEmpty || state.isBusy) return false;
    final resolvedDateId =
        dateId ?? MonthlyGamificationMath.formatDateId(DateTime.now());
    state = state.copyWith(isBusy: true, clearError: true);
    try {
      await _repository.completeDailyChallenge(
        dateId: resolvedDateId,
        selfConfirmed: selfConfirmed,
        journalVisited: journalVisited,
      );
      state = state.copyWith(isBusy: false);
      return true;
    } catch (e) {
      final code = _extractErrorCode(e);
      state = state.copyWith(
        isBusy: false,
        errorCode: code,
        errorMessage: friendlyGamificationErrorMessage(code, isArabic: true),
      );
      return false;
    }
  }

  Future<bool> equipBadge(String? yearMonth) async {
    if (_uid == null || _uid.isEmpty || state.isBusy) return false;
    state = state.copyWith(isBusy: true, clearError: true);
    try {
      await _repository.equipMonthlyBadge(yearMonth);
      state = state.copyWith(isBusy: false);
      return true;
    } catch (e) {
      final code = _extractErrorCode(e);
      state = state.copyWith(
        isBusy: false,
        errorCode: code,
        errorMessage: friendlyGamificationErrorMessage(code, isArabic: true),
      );
      return false;
    }
  }

  Future<bool> setBadgePublicVisibility(bool visible) async {
    if (_uid == null || _uid.isEmpty || state.isBusy) return false;
    final previous = state.summary.badgePublicVisible;
    state = state.copyWith(
      isBusy: true,
      clearError: true,
      summary: state.summary.copyWith(badgePublicVisible: visible),
    );
    try {
      await _repository.setBadgeVisibility(visible);
      state = state.copyWith(isBusy: false);
      return true;
    } catch (e) {
      final code = _extractErrorCode(e);
      state = state.copyWith(
        isBusy: false,
        summary: state.summary.copyWith(badgePublicVisible: previous),
        errorCode: code,
        errorMessage: friendlyGamificationErrorMessage(code, isArabic: true),
      );
      return false;
    }
  }

  Future<void> markCelebrated(String yearMonth) async {
    if (_uid == null || _uid.isEmpty) return;
    try {
      await _repository.markBadgeCelebrated(yearMonth);
    } catch (e) {
      debugPrint('markBadgeCelebrated error: $e');
    }
  }

  void clearError() {
    if (state.errorMessage != null || state.errorCode != null) {
      state = state.copyWith(clearError: true);
    }
  }

  @override
  void dispose() {
    _summarySub?.cancel();
    _logsSub?.cancel();
    _badgesSub?.cancel();
    _walletSub?.cancel();
    super.dispose();
  }
}

final monthlyGamificationRepositoryProvider =
    Provider<MonthlyGamificationRepository>(
      (ref) => MonthlyGamificationRepository(),
    );

final monthlyGamificationProvider = StateNotifierProvider<
  MonthlyGamificationNotifier,
  MonthlyGamificationState
>((ref) {
  final repo = ref.watch(monthlyGamificationRepositoryProvider);
  if (Firebase.apps.isEmpty) {
    return MonthlyGamificationNotifier(repository: repo, uid: null);
  }
  final user = ref.watch(currentUserProvider);
  final uid = (user != null && !user.isGuest) ? user.uid : null;
  return MonthlyGamificationNotifier(repository: repo, uid: uid);
});

/// Single source of truth for streak count across Home and Profile.
final unifiedStreakCountProvider = Provider<int>((ref) {
  final monthly = ref.watch(monthlyGamificationProvider).summary;
  final legacy = ref.watch(streakProvider);
  if (monthly.currentStreak > 0 || monthly.totalChallengesCompleted > 0) {
    return monthly.currentStreak;
  }
  return legacy.currentStreak;
});

/// Single source of truth for completed challenges count across Home and Profile.
final unifiedChallengesCompletedProvider = Provider<int>((ref) {
  final monthly = ref.watch(monthlyGamificationProvider).summary;
  final legacy = ref.watch(streakProvider);
  if (monthly.totalChallengesCompleted > 0) {
    return monthly.totalChallengesCompleted;
  }
  return legacy.challengesCompleted;
});

/// Single source of truth for Sanad Gold Coins balance.
final sanadGoldCoinsProvider = Provider<int>((ref) {
  return ref.watch(monthlyGamificationProvider).summary.goldCoins;
});
