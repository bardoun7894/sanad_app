import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import '../models/monthly_gamification_models.dart';

/// Repository bridging Firestore streams and Cloud Functions callables for Spec 008.
class MonthlyGamificationRepository {
  final FirebaseFirestore? _firestoreOverride;
  final FirebaseFunctions? _functionsOverride;

  MonthlyGamificationRepository({
    FirebaseFirestore? firestore,
    FirebaseFunctions? functions,
  }) : _firestoreOverride = firestore,
       _functionsOverride = functions;

  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;

  FirebaseFunctions get _functions =>
      _functionsOverride ?? FirebaseFunctions.instance;

  DocumentReference<Map<String, dynamic>> _summaryDoc(String uid) {
    return _firestore
        .collection('users')
        .doc(uid)
        .collection('gamification')
        .doc('summary');
  }

  CollectionReference<Map<String, dynamic>> _logsCol(String uid) {
    return _firestore
        .collection('users')
        .doc(uid)
        .collection('monthly_challenge_logs');
  }

  CollectionReference<Map<String, dynamic>> _badgesCol(String uid) {
    return _firestore
        .collection('users')
        .doc(uid)
        .collection('monthly_badges');
  }

  CollectionReference<Map<String, dynamic>> _walletTxCol(String uid) {
    return _firestore
        .collection('users')
        .doc(uid)
        .collection('wallet_transactions');
  }

  Stream<GamificationSummary> watchSummary(String uid) {
    return _summaryDoc(uid).snapshots().map(GamificationSummary.fromFirestore);
  }

  Stream<List<MonthlyChallengeLog>> watchMonthLogs(
    String uid,
    String yearMonth,
  ) {
    return _logsCol(uid)
        .where('year_month', isEqualTo: yearMonth)
        .snapshots()
        .map((snap) {
          final items = snap.docs
              .map(MonthlyChallengeLog.fromFirestore)
              .toList(growable: false);
          items.sort((a, b) => a.dateId.compareTo(b.dateId));
          return items;
        });
  }

  Stream<List<MonthlyBadge>> watchBadges(String uid) {
    return _badgesCol(uid)
        .orderBy('year_month', descending: true)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map(MonthlyBadge.fromFirestore)
              .toList(growable: false),
        );
  }

  Stream<List<WalletTransaction>> watchWalletTransactions(
    String uid, {
    int limit = 50,
  }) {
    return _walletTxCol(uid)
        .orderBy('created_at', descending: true)
        .limit(limit)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map(WalletTransaction.fromFirestore)
              .toList(growable: false),
        );
  }

  Future<Map<String, dynamic>> startDailyChallenge({
    required String challengeId,
    int? tzOffsetMinutes,
  }) async {
    final offset = tzOffsetMinutes ?? DateTime.now().timeZoneOffset.inMinutes;
    final callable = _functions.httpsCallable('startDailyChallenge');
    final result = await callable.call<Map<String, dynamic>>({
      'challengeId': challengeId,
      'tzOffsetMinutes': offset,
    });
    return Map<String, dynamic>.from(result.data);
  }

  Future<Map<String, dynamic>> completeDailyChallenge({
    required String dateId,
    bool selfConfirmed = true,
    bool journalVisited = false,
    int? tzOffsetMinutes,
  }) async {
    final offset = tzOffsetMinutes ?? DateTime.now().timeZoneOffset.inMinutes;
    final callable = _functions.httpsCallable('completeDailyChallenge');
    final result = await callable.call<Map<String, dynamic>>({
      'dateKey': dateId,
      'selfConfirmed': selfConfirmed,
      'journalVisited': journalVisited,
      'tzOffsetMinutes': offset,
    });
    return Map<String, dynamic>.from(result.data);
  }

  Future<Map<String, dynamic>> equipMonthlyBadge(String? yearMonth) async {
    final callable = _functions.httpsCallable('equipMonthlyBadge');
    final result = await callable.call<Map<String, dynamic>>({
      'yearMonth': yearMonth,
    });
    return Map<String, dynamic>.from(result.data);
  }

  Future<Map<String, dynamic>> setBadgeVisibility(bool visible) async {
    final callable = _functions.httpsCallable('setBadgeVisibility');
    final result = await callable.call<Map<String, dynamic>>({
      'visible': visible,
    });
    return Map<String, dynamic>.from(result.data);
  }

  Future<void> markBadgeCelebrated(String yearMonth) async {
    final callable = _functions.httpsCallable('markBadgeCelebrated');
    await callable.call<Map<String, dynamic>>({'yearMonth': yearMonth});
  }
}
