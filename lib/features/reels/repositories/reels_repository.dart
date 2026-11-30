import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/reel_item.dart';

final reelsRepositoryProvider = Provider<ReelsRepository>((ref) {
  return ReelsRepository();
});

class ReelsRepository {
  final FirebaseFirestore? _firestoreOverride;

  ReelsRepository({FirebaseFirestore? firestore})
    : _firestoreOverride = firestore;

  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _collection =>
      _firestore.collection('reels');

  /// Streams published reels ordered by editorial `order ASC`, `created_at DESC`.
  Stream<List<ReelItem>> watchPublishedReels({int limit = 30}) {
    if (_firestoreOverride == null && Firebase.apps.isEmpty) {
      return Stream.value(const []);
    }
    return _collection
        .where('is_published', isEqualTo: true)
        .orderBy('order', descending: false)
        .orderBy('created_at', descending: true)
        .limit(limit)
        .snapshots()
        .map((snap) => snap.docs.map(ReelItem.fromFirestore).toList());
  }

  /// Admin stream returning both published and draft reels.
  Stream<List<ReelItem>> watchAllReelsForAdmin({int limit = 100}) {
    if (_firestoreOverride == null && Firebase.apps.isEmpty) {
      return Stream.value(const []);
    }
    return _collection
        .orderBy('order', descending: false)
        .limit(limit)
        .snapshots()
        .map((snap) => snap.docs.map(ReelItem.fromFirestore).toList());
  }

  Future<String> createReel(ReelItem reel) async {
    final doc = await _collection.add(reel.toFirestore(isCreate: true));
    return doc.id;
  }

  Future<void> updateReel(ReelItem reel) async {
    await _collection.doc(reel.id).update(reel.toFirestore(isCreate: false));
  }

  Future<void> setPublished(String reelId, bool isPublished) async {
    await _collection.doc(reelId).update({
      'is_published': isPublished,
      'updated_at': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deleteReel(String reelId) async {
    await _collection.doc(reelId).delete();
  }

  Future<bool> hasUserLiked(String reelId, String uid) async {
    final doc = await _collection.doc(reelId).collection('likes').doc(uid).get();
    return doc.exists;
  }

  /// Atomically toggles a user's like on [reelId] and keeps `likes_count` >= 0.
  Future<bool> toggleLike({
    required String reelId,
    required String uid,
  }) async {
    final reelRef = _collection.doc(reelId);
    final likeRef = reelRef.collection('likes').doc(uid);

    return _firestore.runTransaction((tx) async {
      final reelSnap = await tx.get(reelRef);
      if (!reelSnap.exists) return false;
      final likeSnap = await tx.get(likeRef);
      final currentLikes =
          (reelSnap.data()?['likes_count'] as num?)?.toInt() ?? 0;

      if (likeSnap.exists) {
        tx.delete(likeRef);
        tx.update(reelRef, {
          'likes_count': currentLikes > 0 ? currentLikes - 1 : 0,
        });
        return false;
      } else {
        tx.set(likeRef, {'created_at': FieldValue.serverTimestamp()});
        tx.update(reelRef, {'likes_count': currentLikes + 1});
        return true;
      }
    });
  }

  /// Best-effort view counter increment.
  Future<void> incrementViews(String reelId) async {
    try {
      await _collection.doc(reelId).update({
        'views_count': FieldValue.increment(1),
      });
    } catch (e) {
      debugPrint('Skipped reel view increment: $e');
    }
  }
}
