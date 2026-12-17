import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/activity_log.dart';

/// Pure merge & chronological sort helper (newest first, deduplicated by id).
List<ActivityLog> mergeAndSortLogsChronologically(
  List<ActivityLog> primary,
  List<ActivityLog> secondary, {
  int? limit,
}) {
  final byId = <String, ActivityLog>{};
  for (final log in secondary) {
    byId[log.id] = log;
  }
  for (final log in primary) {
    byId[log.id] = log;
  }
  final merged = byId.values.toList()
    ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
  if (limit != null && merged.length > limit) {
    return merged.sublist(0, limit);
  }
  return merged;
}

/// Provider for recent activity logs on Dashboard (last 20 activities, chronological).
final recentActivityProvider = StreamProvider<List<ActivityLog>>((ref) {
  final firestore = FirebaseFirestore.instance;

  return firestore
      .collection('activity_logs')
      .orderBy('timestamp', descending: true)
      .limit(20)
      .snapshots()
      .map((snapshot) {
        if (snapshot.docs.isEmpty) return <ActivityLog>[];
        final logs = snapshot.docs
            .map((doc) => ActivityLog.fromFirestore(doc))
            .toList()
          ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
        return logs;
      })
      .handleError((error) {
        debugPrint('Error loading activity logs: $error');
        return <ActivityLog>[];
      });
});

/// Combined legacy provider (kept for backward compatibility; chronologically sorted).
final auditLogsProvider =
    StreamProvider.family<List<ActivityLog>, int>((ref, limit) {
  final firestore = FirebaseFirestore.instance;

  return firestore
      .collection('activity_logs')
      .orderBy('timestamp', descending: true)
      .limit(limit)
      .snapshots()
      .map((snapshot) {
        if (snapshot.docs.isEmpty) return <ActivityLog>[];
        final logs = snapshot.docs
            .map((doc) => ActivityLog.fromFirestore(doc))
            .toList()
          ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
        return logs;
      })
      .handleError((error) {
        debugPrint('Error loading audit logs: $error');
        return <ActivityLog>[];
      });
});

/// Separated chronological Admin Audit Log stream (Spec 018 #11).
/// Combines immutable `admin_audit_logs` + legacy admin-typed entries from
/// `activity_logs`, strictly sorted by `timestamp DESC`.
final adminAuditLogsProvider =
    StreamProvider.family<List<ActivityLog>, int>((ref, limit) {
  final firestore = FirebaseFirestore.instance;
  final controller = StreamController<List<ActivityLog>>();

  List<ActivityLog> dedicatedAdminLogs = const [];
  List<ActivityLog> legacyAdminLogs = const [];

  void emit() {
    if (controller.isClosed) return;
    controller.add(
      mergeAndSortLogsChronologically(
        dedicatedAdminLogs,
        legacyAdminLogs,
        limit: limit,
      ),
    );
  }

  final sub1 = firestore
      .collection('admin_audit_logs')
      .orderBy('timestamp', descending: true)
      .limit(limit)
      .snapshots()
      .listen(
        (snap) {
          dedicatedAdminLogs = snap.docs
              .map((doc) => ActivityLog.fromFirestore(doc, forceScope: 'admin'))
              .toList();
          emit();
        },
        onError: (Object err) {
          debugPrint('Error streaming admin_audit_logs: $err');
          emit();
        },
      );

  final sub2 = firestore
      .collection('activity_logs')
      .orderBy('timestamp', descending: true)
      .limit(limit)
      .snapshots()
      .listen(
        (snap) {
          legacyAdminLogs = snap.docs
              .map((doc) => ActivityLog.fromFirestore(doc))
              .where((log) => log.isAdminAction)
              .toList();
          emit();
        },
        onError: (Object err) {
          debugPrint('Error streaming legacy admin logs: $err');
          emit();
        },
      );

  ref.onDispose(() {
    sub1.cancel();
    sub2.cancel();
    controller.close();
  });

  return controller.stream;
});

/// Separated chronological End-User Activity Log stream (Spec 018 #11).
final endUserActivityLogsProvider =
    StreamProvider.family<List<ActivityLog>, int>((ref, limit) {
  final firestore = FirebaseFirestore.instance;

  return firestore
      .collection('activity_logs')
      .orderBy('timestamp', descending: true)
      .limit(limit)
      .snapshots()
      .map((snapshot) {
        if (snapshot.docs.isEmpty) return <ActivityLog>[];
        final logs = snapshot.docs
            .map((doc) => ActivityLog.fromFirestore(doc))
            .where((log) => !log.isAdminAction)
            .toList()
          ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
        return logs;
      })
      .handleError((error) {
        debugPrint('Error loading end-user activity logs: $error');
        return <ActivityLog>[];
      });
});

/// Service for logging end-user activities and immutable admin audit entries.
class ActivityLogService {
  final FirebaseFirestore _firestore;

  ActivityLogService({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  /// Writes an immutable administrative audit entry to `admin_audit_logs`.
  Future<void> logAdminAction({
    required ActivityType type,
    required String descriptionAr,
    String? descriptionEn,
    String? targetId,
    String? actorUid,
    String? actorName,
    String? actorRole,
    Map<String, dynamic>? metadata,
  }) async {
    try {
      final currentUser = FirebaseAuth.instance.currentUser;
      final resolvedUid = actorUid ?? currentUser?.uid ?? 'admin';
      final resolvedName = (actorName != null && actorName.trim().isNotEmpty)
          ? actorName.trim()
          : (currentUser?.displayName?.trim().isNotEmpty == true
                ? currentUser!.displayName!.trim()
                : (currentUser?.email ?? 'المشرف'));

      final entry = ActivityLog(
        id: '',
        type: type,
        userId: resolvedUid,
        userName: resolvedName,
        description: descriptionAr,
        descriptionAr: descriptionAr,
        descriptionEn: descriptionEn ?? descriptionAr,
        timestamp: DateTime.now(),
        actorUid: resolvedUid,
        actorName: resolvedName,
        actorRole: actorRole ?? 'admin',
        targetId: targetId,
        logScope: 'admin',
        metadata: metadata,
      );

      await _firestore.collection('admin_audit_logs').add(entry.toFirestore());
    } catch (e) {
      debugPrint('Failed to write admin audit log: $e');
    }
  }

  /// Log an activity to Firestore (`admin_audit_logs` for admin actions,
  /// `activity_logs` for end-user events).
  Future<void> logActivity({
    required ActivityType type,
    required String userId,
    required String userName,
    required String description,
    String? descriptionAr,
    String? descriptionEn,
    Map<String, dynamic>? metadata,
  }) async {
    try {
      final isAdmin = kAdminActionActivityTypes.contains(type);
      final activity = ActivityLog(
        id: '',
        type: type,
        userId: userId,
        userName: userName,
        description: description,
        descriptionAr: descriptionAr,
        descriptionEn: descriptionEn,
        timestamp: DateTime.now(),
        actorUid: userId,
        actorName: userName,
        actorRole: isAdmin ? 'admin' : 'user',
        logScope: isAdmin ? 'admin' : 'user',
        metadata: metadata,
      );

      final collection = isAdmin ? 'admin_audit_logs' : 'activity_logs';
      await _firestore.collection(collection).add(activity.toFirestore());
    } catch (e) {
      debugPrint('Failed to log activity: $e');
    }
  }

  /// Helper method: Log session completion
  Future<void> logSessionCompleted({
    required String therapistId,
    required String therapistName,
    required String clientName,
  }) async {
    await logActivity(
      type: ActivityType.sessionCompleted,
      userId: therapistId,
      userName: therapistName,
      description: 'أكمل جلسة مع $clientName',
      descriptionAr: 'أكمل جلسة مع $clientName',
      descriptionEn: 'completed a session with $clientName',
      metadata: {'client_name': clientName, 'actor_uid': therapistId},
    );
  }

  /// Helper method: Log booking creation
  Future<void> logBookingCreated({
    required String userId,
    required String userName,
    required String therapistName,
  }) async {
    await logActivity(
      type: ActivityType.bookingCreated,
      userId: userId,
      userName: userName,
      description: 'حجز جلسة مع $therapistName',
      descriptionAr: 'حجز جلسة مع $therapistName',
      descriptionEn: 'booked a session with $therapistName',
      metadata: {'therapist_name': therapistName, 'actor_uid': userId},
    );
  }

  /// Helper method: Log mood entry
  Future<void> logMoodLogged({
    required String userId,
    required String userName,
    required String mood,
  }) async {
    await logActivity(
      type: ActivityType.moodLogged,
      userId: userId,
      userName: userName,
      description: 'سجّل حالته المزاجية: $mood',
      descriptionAr: 'سجّل حالته المزاجية: $mood',
      descriptionEn: 'logged mood: $mood',
      metadata: {'mood': mood, 'actor_uid': userId},
    );
  }

  /// Helper method: Log community post
  Future<void> logPostCreated({
    required String userId,
    required String userName,
  }) async {
    await logActivity(
      type: ActivityType.postCreated,
      userId: userId,
      userName: userName,
      description: 'نشر مشاركة جديدة في المجتمع',
      descriptionAr: 'نشر مشاركة جديدة في المجتمع',
      descriptionEn: 'created a community post',
      metadata: {'actor_uid': userId},
    );
  }

  /// Helper method: Log user registration
  Future<void> logUserRegistered({
    required String userId,
    required String userName,
  }) async {
    await logActivity(
      type: ActivityType.userRegistered,
      userId: userId,
      userName: userName,
      description: 'انضم إلى سند ثيرابي',
      descriptionAr: 'انضم إلى سند ثيرابي',
      descriptionEn: 'joined Sanad',
      metadata: {'actor_uid': userId},
    );
  }

  /// Helper method: Log therapist approval
  Future<void> logTherapistApproved({
    required String adminId,
    required String adminName,
    required String therapistName,
  }) async {
    await logAdminAction(
      type: ActivityType.therapistApproved,
      actorUid: adminId,
      actorName: adminName,
      descriptionAr: 'اعتمد الأخصائي $therapistName',
      descriptionEn: 'approved therapist $therapistName',
      metadata: {'therapist_name': therapistName, 'actor_uid': adminId},
    );
  }

  /// Helper method: Log payment verification
  Future<void> logPaymentVerified({
    required String adminId,
    required String adminName,
    required String userName,
    required double amount,
  }) async {
    await logAdminAction(
      type: ActivityType.paymentVerified,
      actorUid: adminId,
      actorName: adminName,
      descriptionAr:
          'أكّد دفعة بقيمة ${amount.toStringAsFixed(0)} USD لصالح $userName',
      descriptionEn:
          'verified payment of \$${amount.toStringAsFixed(0)} USD for $userName',
      metadata: {
        'user_name': userName,
        'amount': amount,
        'currency': 'USD',
        'actor_uid': adminId,
      },
    );
  }
}

/// Provider for ActivityLogService
final activityLogServiceProvider = Provider<ActivityLogService>((ref) {
  return ActivityLogService();
});
