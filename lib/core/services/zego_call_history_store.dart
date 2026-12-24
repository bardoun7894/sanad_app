import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'zego_call_messages.dart';

/// Firestore persistence helper for [ZegoCallService]:
/// - Device call reachability flags (`users/{uid}.zego_registered`)
/// - Call invitation history (`call_invites/{callId}`)
/// - Automatic booking completion on call end (`bookings/{callId}`)
class ZegoCallHistoryStore {
  const ZegoCallHistoryStore({FirebaseFirestore? firestore})
    : _firestoreOverride = firestore;

  final FirebaseFirestore? _firestoreOverride;

  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;

  /// How far along a call got. A status may only move forward, so a late
  /// callback (e.g. the caller's timeout firing after the callee answered)
  /// can't rewrite history.
  static const _statusRank = <String, int>{
    'ringing': 0,
    'delivered': 1,
    'failed': 2,
    'missed': 2,
    'busy': 2,
    'declined': 2,
    'accepted': 3,
    'ended': 4,
  };

  /// Publish whether this device is reachable for calls to `users/{uid}`.
  Future<void> recordRegistration(
    String userId,
    bool registered, {
    String? reason,
  }) async {
    try {
      await _firestore.collection('users').doc(userId).set({
        'zego_registered': registered,
        'zego_registered_at': FieldValue.serverTimestamp(),
        'zego_registration_error': reason ?? FieldValue.delete(),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('ZegoCallService: Failed to record registration state: $e');
    }
  }

  /// Advisory reachability warning when [targetUserId] looks unreachable.
  /// Never blocks the call because `zego_registered` can be stale.
  Future<String?> calleeReachabilityWarning(
    String targetUserId, {
    String locale = 'ar',
  }) async {
    try {
      final doc = await _firestore
          .collection('users')
          .doc(targetUserId)
          .get()
          .timeout(const Duration(seconds: 5));

      if (!doc.exists) {
        return localizeZegoCallMessage(
          ZegoCallMessageKey.calleeNotFound,
          locale: locale,
        );
      }
      if (doc.data()?['zego_registered'] == false) {
        return localizeZegoCallMessage(
          ZegoCallMessageKey.calleeUnreachable,
          locale: locale,
        );
      }
      return null;
    } catch (e) {
      debugPrint('ZegoCallService: Reachability check failed: $e');
      return null;
    }
  }

  /// Write initial call invite to Firestore for history tracking.
  Future<void> writeCallInvite({
    required String callId,
    required String callerId,
    required String callerName,
    required String calleeId,
    required String calleeName,
    required String chatId,
  }) async {
    try {
      await _firestore.collection('call_invites').doc(callId).set({
        'call_id': callId,
        'chat_id': chatId,
        'caller_id': callerId,
        'caller_name': callerName,
        'callee_id': calleeId,
        'callee_name': calleeName,
        'status': 'ringing',
        'created_at': FieldValue.serverTimestamp(),
        'updated_at': FieldValue.serverTimestamp(),
        'expires_at': Timestamp.fromDate(
          DateTime.now().add(const Duration(seconds: 60)),
        ),
      });
    } catch (e) {
      debugPrint('ZegoCallService: Failed to write call invite: $e');
    }
  }

  /// Update call status in Firestore for history tracking.
  /// [failureReason] is a short diagnostic code, never user data.
  Future<void> updateCallStatus(
    String callID,
    String status, {
    String? failureReason,
  }) async {
    try {
      final docRef = _firestore.collection('call_invites').doc(callID);
      final doc = await docRef.get();
      if (!doc.exists) return;

      final current = doc.data()?['status'] as String? ?? 'ringing';
      final currentRank = _statusRank[current] ?? 0;
      final nextRank = _statusRank[status] ?? 0;
      if (nextRank <= currentRank) {
        debugPrint(
          'ZegoCallService: Ignoring $current -> $status for $callID',
        );
        return;
      }

      await docRef.update({
        'status': status,
        if (failureReason != null) 'failure_reason': failureReason,
        if (status == 'delivered') 'delivered_at': FieldValue.serverTimestamp(),
        if (status == 'accepted') 'answered_at': FieldValue.serverTimestamp(),
        if (status == 'failed' ||
            status == 'declined' ||
            status == 'missed' ||
            status == 'busy' ||
            status == 'ended')
          'ended_at': FieldValue.serverTimestamp(),
        'updated_at': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('ZegoCallService: Failed to update call status: $e');
    }
  }

  /// Auto-complete a confirmed booking when a call ends normally.
  Future<void> autoCompleteBooking(String callID) async {
    try {
      final bookingRef = _firestore.collection('bookings').doc(callID);
      final doc = await bookingRef.get();

      if (doc.exists) {
        final data = doc.data();
        final status = data?['status'] as String?;
        if (status == 'confirmed') {
          int? durationSeconds;
          try {
            final callDoc = await _firestore
                .collection('call_invites')
                .doc(callID)
                .get();
            if (callDoc.exists) {
              final callData = callDoc.data();
              final answeredAt = callData?['answered_at'] as Timestamp?;
              if (answeredAt != null) {
                durationSeconds = DateTime.now()
                    .difference(answeredAt.toDate())
                    .inSeconds;
              }
            }
          } catch (e) {
            debugPrint('ZegoCallService: Failed to get call duration: $e');
          }

          await bookingRef.update({
            'status': 'completed',
            'completed_at': FieldValue.serverTimestamp(),
            'updated_at': FieldValue.serverTimestamp(),
            if (durationSeconds != null)
              'actual_duration_seconds': durationSeconds,
          });
          debugPrint('ZegoCallService: Auto-completed booking $callID');
        }
      }
    } catch (e) {
      debugPrint('ZegoCallService: Failed to auto-complete booking: $e');
    }
  }
}
