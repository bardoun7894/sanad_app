import 'dart:async';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../auth/providers/auth_provider.dart';
import '../../engagement/providers/streak_provider.dart';
import '../models/monthly_gamification_models.dart';
import '../repositories/monthly_gamification_repository.dart';

@immutable
class MonthlyGamificationState {
  final GamificationSummary summary;
  final List<MonthlyChallengeLog> currentMonthLogs;
  final List<MonthlyBadge> badges;
  final bool isLoading;
  final bool isBusy;
  final String? errorMessage;

  const MonthlyGamificationState({
    required this.summary,
    this.currentMonthLogs = const [],
    this.badges = const [],
    this.isLoading = false,
    this.isBusy = false,
    this.errorMessage,
  });

  factory MonthlyGamificationState.initial({DateTime? now}) {
    return MonthlyGamificationState(
      summary: GamificationSummary.empty(now: now),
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

  MonthlyGamificationState copyWith({
    GamificationSummary? summary,
    List<MonthlyChallengeLog>? currentMonthLogs,
    List<MonthlyBadge>? badges,
    bool? isLoading,
    bool? isBusy,
    String? errorMessage,
    bool clearError = false,
  }) {
    return MonthlyGamificationState(
      summary: summary ?? this.summary,
      currentMonthLogs: currentMonthLogs ?? this.currentMonthLogs,
      badges: badges ?? this.badges,
      isLoading: isLoading ?? this.isLoading,
      isBusy: isBusy ?? this.isBusy,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class MonthlyGamificationNotifier
    extends StateNotifier<MonthlyGamificationState> {
  final MonthlyGamificationRepository _repository;
  final String? _uid;

  StreamSubscription<GamificationSummary>? _summarySub;
  StreamSubscription<List<MonthlyChallengeLog>>? _logsSub;
  StreamSubscription<List<MonthlyBadge>>? _badgesSub;

  MonthlyGamificationNotifier({
    required MonthlyGamificationRepository repository,
    required String? uid,
  }) : _repository = repository,
       _uid = uid,
       super(MonthlyGamificationState.initial()) {
    if (_uid != null && _uid.isNotEmpty) {
      _subscribe(_uid);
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
  }

  Future<bool> startTodayChallenge(String challengeId) async {
    if (_uid == null || _uid.isEmpty || state.isBusy) return false;
    state = state.copyWith(isBusy: true, clearError: true);
    try {
      await _repository.startDailyChallenge(challengeId: challengeId);
      state = state.copyWith(isBusy: false);
      return true;
    } on FirebaseFunctionsException catch (e) {
      state = state.copyWith(
        isBusy: false,
        errorMessage: e.message ?? e.code,
      );
      return false;
    } catch (e) {
      state = state.copyWith(isBusy: false, errorMessage: e.toString());
      return false;
    }
  }

  Future<bool> completeTodayChallenge({String? dateId}) async {
    if (_uid == null || _uid.isEmpty || state.isBusy) return false;
    final resolvedDateId =
        dateId ?? MonthlyGamificationMath.formatDateId(DateTime.now());
    state = state.copyWith(isBusy: true, clearError: true);
    try {
      await _repository.completeDailyChallenge(dateId: resolvedDateId);
      state = state.copyWith(isBusy: false);
      return true;
    } on FirebaseFunctionsException catch (e) {
      state = state.copyWith(
        isBusy: false,
        errorMessage: e.message ?? e.code,
      );
      return false;
    } catch (e) {
      state = state.copyWith(isBusy: false, errorMessage: e.toString());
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
    } on FirebaseFunctionsException catch (e) {
      state = state.copyWith(
        isBusy: false,
        errorMessage: e.message ?? e.code,
      );
      return false;
    } catch (e) {
      state = state.copyWith(isBusy: false, errorMessage: e.toString());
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
    if (state.errorMessage != null) {
      state = state.copyWith(clearError: true);
    }
  }

  @override
  void dispose() {
    _summarySub?.cancel();
    _logsSub?.cancel();
    _badgesSub?.cancel();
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
