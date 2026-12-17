import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

/// Fail-silent, session-deduplicated telemetry service for recording real
/// content views and completions (`content_engagement_events`) and atomic
/// `views_count` / `completions_count` increments on `content/{id}`.
class ContentEngagementService {
  ContentEngagementService._({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore,
        _auth = auth;

  factory ContentEngagementService.forTesting({
    required FirebaseFirestore firestore,
    FirebaseAuth? auth,
  }) {
    return ContentEngagementService._(firestore: firestore, auth: auth);
  }

  static final ContentEngagementService instance = ContentEngagementService._();

  final FirebaseFirestore? _firestore;
  final FirebaseAuth? _auth;

  static final Set<String> _sessionRecorded = <String>{};

  @visibleForTesting
  static void resetSessionCache() {
    _sessionRecorded.clear();
  }

  static String normalizeContentType(String raw) {
    final normalized = raw.trim().toLowerCase();
    switch (normalized) {
      case 'exercise':
        return 'exercise';
      case 'video':
      case 'podcast':
        return 'video';
      default:
        return 'article';
    }
  }

  static String currentPlatform() {
    if (kIsWeb) return 'web';
    switch (defaultTargetPlatform) {
      case TargetPlatform.iOS:
        return 'ios';
      case TargetPlatform.android:
        return 'android';
      default:
        return 'other';
    }
  }

  /// Records a deduplicated `view` event (max 1 per user per content item per
  /// app session). Strictly fail-silent for end users.
  Future<bool> recordView({
    required String contentId,
    required String contentType,
    String? uidOverride,
  }) {
    return _recordEvent(
      contentId: contentId,
      contentType: contentType,
      eventType: 'view',
      counterField: 'views_count',
      uidOverride: uidOverride,
    );
  }

  /// Records a deduplicated `complete` event (max 1 per user per content item
  /// per app session). Strictly fail-silent for end users.
  Future<bool> recordComplete({
    required String contentId,
    required String contentType,
    String? uidOverride,
  }) {
    return _recordEvent(
      contentId: contentId,
      contentType: contentType,
      eventType: 'complete',
      counterField: 'completions_count',
      uidOverride: uidOverride,
    );
  }

  Future<bool> _recordEvent({
    required String contentId,
    required String contentType,
    required String eventType,
    required String counterField,
    String? uidOverride,
  }) async {
    final id = contentId.trim();
    if (id.isEmpty) return false;

    try {
      final uid = uidOverride ?? (_auth ?? FirebaseAuth.instance).currentUser?.uid;
      if (uid == null || uid.isEmpty) return false;

      final dedupKey = '$uid:$id:$eventType';
      if (_sessionRecorded.contains(dedupKey)) return false;
      _sessionRecorded.add(dedupKey);

      final db = _firestore ?? FirebaseFirestore.instance;
      final normalizedType = normalizeContentType(contentType);

      await db.collection('content_engagement_events').add({
        'uid': uid,
        'content_id': id,
        'content_type': normalizedType,
        'event_type': eventType,
        'created_at': FieldValue.serverTimestamp(),
        'platform': currentPlatform(),
      });

      try {
        await db.collection('content').doc(id).update({
          counterField: FieldValue.increment(1),
        });
      } catch (e) {
        debugPrint('ContentEngagementService counter update skipped: $e');
      }

      return true;
    } catch (e) {
      debugPrint('ContentEngagementService._recordEvent ignored error: $e');
      return false;
    }
  }
}
