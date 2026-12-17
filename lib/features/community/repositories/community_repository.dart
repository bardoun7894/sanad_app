import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/post.dart';
import '../../gamification/models/monthly_gamification_models.dart';
import '../../notifications/services/notification_service.dart';
import '../../admin/providers/activity_log_provider.dart';

final communityRepositoryProvider = Provider((ref) {
  final notificationService = ref.watch(notificationServiceProvider);
  return CommunityRepository(notificationService: notificationService);
});

/// Result class for paginated post queries
class PostsQueryResult {
  final List<Post> posts;
  final DocumentSnapshot? lastDocument;

  const PostsQueryResult({required this.posts, this.lastDocument});
}

class CommunityRepository {
  final FirebaseFirestore _firestore;
  final ActivityLogService _activityLogService;

  CommunityRepository({
    required NotificationService notificationService,
    FirebaseFirestore? firestore,
    ActivityLogService? activityLogService,
  }) : _firestore = firestore ?? FirebaseFirestore.instance,
       _activityLogService = activityLogService ?? ActivityLogService();

  /// Stream posts with pagination limit (hides unpublished admin drafts)
  Stream<PostsQueryResult> getPostsStream({int limit = 30}) {
    return _firestore
        .collection('posts')
        .orderBy('created_at', descending: true)
        .limit(limit)
        .snapshots(includeMetadataChanges: true)
        .map((snapshot) {
          final posts = snapshot.docs
              .map(Post.fromFirestore)
              .where((p) => p.isPublished)
              .toList();
          return PostsQueryResult(
            posts: posts,
            lastDocument: snapshot.docs.isNotEmpty ? snapshot.docs.last : null,
          );
        });
  }

  /// Stream official Sanad Therapy posts for Admin CMS and Official feed.
  Stream<PostsQueryResult> getOfficialPostsStream({
    int limit = 50,
    bool includeDrafts = false,
  }) {
    return _firestore
        .collection('posts')
        .where('post_source', isEqualTo: PostSource.sanadOfficial.wireValue)
        .orderBy('created_at', descending: true)
        .limit(limit)
        .snapshots(includeMetadataChanges: true)
        .map((snapshot) {
          final all = snapshot.docs.map(Post.fromFirestore);
          final posts = (includeDrafts ? all : all.where((p) => p.isPublished))
              .toList();
          return PostsQueryResult(
            posts: posts,
            lastDocument: snapshot.docs.isNotEmpty ? snapshot.docs.last : null,
          );
        });
  }

  Future<PostsQueryResult> getMorePosts(
    DocumentSnapshot lastDocument, {
    int limit = 20,
  }) async {
    try {
      final query = await _firestore
          .collection('posts')
          .orderBy('created_at', descending: true)
          .startAfterDocument(lastDocument)
          .limit(limit)
          .get();

      final posts = query.docs
          .map(Post.fromFirestore)
          .where((p) => p.isPublished)
          .toList();
      return PostsQueryResult(
        posts: posts,
        lastDocument: query.docs.isNotEmpty ? query.docs.last : null,
      );
    } catch (e) {
      debugPrint('Error fetching more posts: $e');
      return const PostsQueryResult(posts: []);
    }
  }

  Future<List<Post>> getPosts() async {
    try {
      final query = await _firestore
          .collection('posts')
          .orderBy('created_at', descending: true)
          .get();
      return query.docs
          .map(Post.fromFirestore)
          .where((p) => p.isPublished)
          .toList();
    } catch (e) {
      debugPrint('Error fetching posts: $e');
      return [];
    }
  }

  /// Fetches a single community post by ID for notification deep-linking.
  Future<Post?> getPostById(String postId) async {
    if (postId.trim().isEmpty) return null;
    try {
      final doc = await _firestore.collection('posts').doc(postId).get();
      if (!doc.exists) return null;
      return Post.fromFirestore(doc);
    } catch (e) {
      debugPrint('Error fetching post $postId: $e');
      return null;
    }
  }

  /// Creates a text-only community post from a regular member.
  Future<void> addPost(
    String content,
    PostCategory category, {
    bool isAnonymous = false,
    String? authorId,
    String? authorName,
    String? authorAvatar,
    MonthlyBadgeTier authorBadgeTier = MonthlyBadgeTier.none,
  }) async {
    await _firestore.collection('posts').add({
      'content': content,
      'category': category.name,
      'post_source': PostSource.people.wireValue,
      'is_anonymous': isAnonymous,
      'author_id': authorId ?? 'unknown',
      'author_name': authorName ?? 'Unknown',
      if (!isAnonymous && authorAvatar != null) 'author_avatar': authorAvatar,
      if (!isAnonymous && authorBadgeTier != MonthlyBadgeTier.none)
        'author_badge_tier': authorBadgeTier.wireValue,
      'created_at': FieldValue.serverTimestamp(),
      'created_at_client_ms': DateTime.now().millisecondsSinceEpoch,
      'report_count': 0,
      'comments_count': 0,
      'reactions': {},
    });

    if (!isAnonymous && authorId != null && authorName != null) {
      try {
        await _activityLogService.logPostCreated(
          userId: authorId,
          userName: authorName,
        );
      } catch (e) {
        debugPrint('Failed to log post activity: $e');
      }
    }
  }

  /// Admin-only: publishes (or saves as draft) an official Sanad Therapy post.
  Future<String> addOfficialPost({
    required String content,
    required PostCategory category,
    required String adminUid,
    String authorName = 'سند ثيرابي',
    String? imageUrl,
    bool notifyUsers = true,
    bool isPublished = true,
  }) async {
    final doc = await _firestore.collection('posts').add({
      'content': content.trim(),
      'category': category.name,
      'post_source': PostSource.sanadOfficial.wireValue,
      'is_anonymous': false,
      'is_published': isPublished,
      'author_id': adminUid,
      'author_name': authorName,
      if (imageUrl != null && imageUrl.trim().isNotEmpty)
        'image_url': imageUrl.trim(),
      'notify_users': isPublished && notifyUsers,
      'created_at': FieldValue.serverTimestamp(),
      'created_at_client_ms': DateTime.now().millisecondsSinceEpoch,
      'report_count': 0,
      'comments_count': 0,
      'reactions': {},
    });
    return doc.id;
  }

  /// Admin-only: updates an existing official Sanad Therapy post's content,
  /// category tag, publication state, and optional imageUrl.
  Future<void> updateOfficialPost({
    required String postId,
    required String content,
    required PostCategory category,
    String? imageUrl,
    bool? isPublished,
  }) async {
    final trimmedImage = imageUrl?.trim();
    await _firestore.collection('posts').doc(postId).update({
      'content': content.trim(),
      'category': category.name,
      if (isPublished != null) 'is_published': isPublished,
      'image_url': (trimmedImage != null && trimmedImage.isNotEmpty)
          ? trimmedImage
          : FieldValue.delete(),
      'updated_at': FieldValue.serverTimestamp(),
    });
  }

  Future<void> bulkSetOfficialPostsPublished(
    List<String> postIds,
    bool isPublished,
  ) async {
    if (postIds.isEmpty) return;
    const chunkSize = 400;
    for (var i = 0; i < postIds.length; i += chunkSize) {
      final chunk = postIds.sublist(
        i,
        i + chunkSize > postIds.length ? postIds.length : i + chunkSize,
      );
      final batch = _firestore.batch();
      for (final id in chunk) {
        batch.update(_firestore.collection('posts').doc(id), {
          'is_published': isPublished,
          'updated_at': FieldValue.serverTimestamp(),
        });
      }
      await batch.commit();
    }
  }

  Future<void> bulkDeleteOfficialPosts(List<String> postIds) async {
    if (postIds.isEmpty) return;
    const chunkSize = 400;
    for (var i = 0; i < postIds.length; i += chunkSize) {
      final chunk = postIds.sublist(
        i,
        i + chunkSize > postIds.length ? postIds.length : i + chunkSize,
      );
      final batch = _firestore.batch();
      for (final id in chunk) {
        batch.delete(_firestore.collection('posts').doc(id));
      }
      await batch.commit();
    }
  }

  Future<void> deletePost(String postId) async {
    await _firestore.collection('posts').doc(postId).delete();
  }

  /// Adds a comment with `client_temp_id` and `created_at_client_ms` so the
  /// stream renders it immediately and deduplicates cleanly with optimistic UI.
  Future<void> addComment(
    String postId,
    String content, {
    String authorId = 'unknown',
    String authorName = 'Unknown',
    String? authorAvatar,
    MonthlyBadgeTier authorBadgeTier = MonthlyBadgeTier.none,
    bool isOfficialReply = false,
    String? clientTempId,
  }) async {
    final postRef = _firestore.collection('posts').doc(postId);
    final nowMs = DateTime.now().millisecondsSinceEpoch;

    final batch = _firestore.batch();
    final commentRef = postRef.collection('comments').doc();
    batch.set(commentRef, {
      'content': content.trim(),
      'author_id': authorId,
      'author_name': isOfficialReply ? 'سند ثيرابي' : authorName,
      if (authorAvatar != null) 'author_avatar': authorAvatar,
      if (authorBadgeTier != MonthlyBadgeTier.none)
        'author_badge_tier': authorBadgeTier.wireValue,
      'is_official_reply': isOfficialReply,
      if (clientTempId != null) 'client_temp_id': clientTempId,
      'created_at': FieldValue.serverTimestamp(),
      'created_at_client_ms': nowMs,
    });
    batch.update(postRef, {
      'comments_count': FieldValue.increment(1),
      'updated_at': FieldValue.serverTimestamp(),
    });
    await batch.commit();
  }

  /// Admin-only convenience wrapper for "الرد كسند ثيرابي".
  Future<void> addOfficialReply({
    required String postId,
    required String content,
    required String adminUid,
  }) {
    return addComment(
      postId,
      content,
      authorId: adminUid,
      authorName: 'سند ثيرابي',
      isOfficialReply: true,
    );
  }

  /// Atomic transaction toggling a reaction without negative counts.
  Future<void> toggleReaction(
    String postId,
    ReactionType reactionType,
    bool isAdding, {
    String? reactorId,
    String? reactorName,
  }) async {
    if (reactorId == null || reactorId.isEmpty) return;

    final postRef = _firestore.collection('posts').doc(postId);
    final userReactionRef =
        postRef.collection('user_reactions').doc(reactorId);

    await _firestore.runTransaction((tx) async {
      final postSnap = await tx.get(postRef);
      if (!postSnap.exists) return;
      final userSnap = await tx.get(userReactionRef);

      final currentReactions = Map<String, dynamic>.from(
        (postSnap.data()?['reactions'] as Map?) ?? {},
      );
      final currentUserList = List<String>.from(
        (userSnap.data()?['reactions'] as List?) ?? const [],
      );

      final key = reactionType.name;
      final alreadyHas = currentUserList.contains(key);

      if (isAdding && !alreadyHas) {
        currentUserList.add(key);
        currentReactions[key] = ((currentReactions[key] as num?)?.toInt() ?? 0) + 1;
      } else if (!isAdding && alreadyHas) {
        currentUserList.remove(key);
        final next = ((currentReactions[key] as num?)?.toInt() ?? 1) - 1;
        if (next <= 0) {
          currentReactions.remove(key);
        } else {
          currentReactions[key] = next;
        }
      } else {
        return;
      }

      final trimmedReactorName = reactorName?.trim();
      tx.update(postRef, {'reactions': currentReactions});
      tx.set(userReactionRef, {
        'reactions': currentUserList,
        if (trimmedReactorName != null && trimmedReactorName.isNotEmpty)
          'reactor_name': trimmedReactorName,
        'updated_at': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    });
  }

  Future<Set<ReactionType>> getUserReactions(
    String postId,
    String userId,
  ) async {
    try {
      final doc = await _firestore
          .collection('posts')
          .doc(postId)
          .collection('user_reactions')
          .doc(userId)
          .get();

      if (!doc.exists) return {};
      final raw = doc.data()?['reactions'] as List<dynamic>? ?? const [];
      return raw
          .map((r) => ReactionType.fromWire(r.toString()))
          .whereType<ReactionType>()
          .toSet();
    } catch (e) {
      debugPrint('Error getting user reactions: $e');
      return {};
    }
  }

  Future<Map<String, Set<ReactionType>>> getUserReactionsForPosts(
    List<String> postIds,
    String userId,
  ) async {
    final result = <String, Set<ReactionType>>{};
    try {
      final entries = await Future.wait(
        postIds.map((postId) async {
          final reactions = await getUserReactions(postId, userId);
          return MapEntry(postId, reactions);
        }),
      );
      for (final entry in entries) {
        result[entry.key] = entry.value;
      }
    } catch (e) {
      debugPrint('Error getting user reactions for posts: $e');
    }
    return result;
  }

  Future<int> getCommentCount(String postId) async {
    try {
      final snapshot = await _firestore
          .collection('posts')
          .doc(postId)
          .collection('comments')
          .count()
          .get();
      return snapshot.count ?? 0;
    } catch (e) {
      debugPrint('Error getting comment count: $e');
      return 0;
    }
  }

  /// Streams comments with immediate local-cache updates and timestamp estimation
  /// so new comments appear immediately without waiting for server round-trip.
  Stream<List<Comment>> getComments(String postId) {
    return _firestore
        .collection('posts')
        .doc(postId)
        .collection('comments')
        .snapshots(includeMetadataChanges: true)
        .map((snapshot) {
          final list = snapshot.docs.map(Comment.fromFirestore).toList();
          list.sort((a, b) => a.createdAt.compareTo(b.createdAt));
          return list;
        });
  }

  Future<void> toggleBookmark(
    String postId,
    String userId,
    bool isBookmarked,
  ) async {
    final docRef = _firestore
        .collection('users')
        .doc(userId)
        .collection('bookmarks')
        .doc(postId);

    if (isBookmarked) {
      await docRef.set({
        'added_at': FieldValue.serverTimestamp(),
        'post_id': postId,
      });
    } else {
      await docRef.delete();
    }
  }

  Future<Set<String>> getUserBookmarks(String userId) async {
    try {
      final snapshot = await _firestore
          .collection('users')
          .doc(userId)
          .collection('bookmarks')
          .get();
      return snapshot.docs.map((doc) => doc.id).toSet();
    } catch (e) {
      debugPrint('Error getting user bookmarks: $e');
      return {};
    }
  }
}
