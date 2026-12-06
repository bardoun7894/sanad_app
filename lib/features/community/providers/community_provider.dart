import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/post.dart';
import '../repositories/community_repository.dart';
import '../../auth/providers/auth_provider.dart';
import '../../gamification/models/monthly_gamification_models.dart';
import '../../gamification/providers/monthly_gamification_provider.dart';
import '../../../core/l10n/language_provider.dart';

enum CommunityFeedTab { people, official }

class CommunityState {
  final List<Post> posts;
  final PostCategory? selectedCategory;
  final CommunityFeedTab activeTab;
  final bool isLoading;
  final bool isLoadingMore;
  final bool hasMorePosts;
  final String? error;
  final DocumentSnapshot? lastDocument;
  final Map<String, List<Comment>> pendingCommentsByPost;

  const CommunityState({
    this.posts = const [],
    this.selectedCategory,
    this.activeTab = CommunityFeedTab.people,
    this.isLoading = false,
    this.isLoadingMore = false,
    this.hasMorePosts = true,
    this.error,
    this.lastDocument,
    this.pendingCommentsByPost = const {},
  });

  List<Post> get filteredPosts {
    if (selectedCategory == null) return posts;
    return posts.where((p) => p.category == selectedCategory).toList();
  }

  List<Post> get peoplePosts =>
      filteredPosts.where((p) => !p.isOfficial).toList(growable: false);

  List<Post> get officialPosts =>
      filteredPosts.where((p) => p.isOfficial).toList(growable: false);

  List<Comment> pendingCommentsFor(String postId) =>
      pendingCommentsByPost[postId] ?? const [];

  CommunityState copyWith({
    List<Post>? posts,
    PostCategory? selectedCategory,
    CommunityFeedTab? activeTab,
    bool? isLoading,
    bool? isLoadingMore,
    bool? hasMorePosts,
    String? error,
    DocumentSnapshot? lastDocument,
    Map<String, List<Comment>>? pendingCommentsByPost,
    bool clearCategory = false,
    bool clearError = false,
    bool clearLastDocument = false,
  }) {
    return CommunityState(
      posts: posts ?? this.posts,
      selectedCategory: clearCategory
          ? null
          : (selectedCategory ?? this.selectedCategory),
      activeTab: activeTab ?? this.activeTab,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      hasMorePosts: hasMorePosts ?? this.hasMorePosts,
      error: clearError ? null : (error ?? this.error),
      lastDocument: clearLastDocument
          ? null
          : (lastDocument ?? this.lastDocument),
      pendingCommentsByPost:
          pendingCommentsByPost ?? this.pendingCommentsByPost,
    );
  }
}

/// Pure merger that combines Firestore comments with optimistic pending comments
/// while deduplicating by `clientTempId`.
List<Comment> mergeServerAndPendingComments(
  List<Comment> serverComments,
  List<Comment> pendingComments,
) {
  if (pendingComments.isEmpty) return serverComments;
  final confirmedTempIds = serverComments
      .map((c) => c.clientTempId)
      .whereType<String>()
      .toSet();
  final stillPending = pendingComments
      .where((c) => !confirmedTempIds.contains(c.clientTempId))
      .toList(growable: false);
  final merged = [...serverComments, ...stillPending];
  merged.sort((a, b) => a.createdAt.compareTo(b.createdAt));
  return merged;
}

class CommunityNotifier extends StateNotifier<CommunityState> {
  final CommunityRepository _repository;
  final Ref _ref;
  StreamSubscription? _subscription;
  static const int _pageSize = 30;

  CommunityNotifier(this._repository, this._ref)
    : super(const CommunityState()) {
    _init();
  }

  void _init() {
    state = state.copyWith(isLoading: true, clearError: true);
    _subscription = _repository.getPostsStream(limit: _pageSize).listen(
      (result) async {
        final posts = result.posts;
        final lastDoc = result.lastDocument;

        final currentUser = _ref.read(currentUserProvider);
        final existingCounts = {
          for (final existing in state.posts) existing.id: existing.commentsCount,
        };
        int resolvedCommentCount(Post post) {
          final hasInFlight = state
              .pendingCommentsFor(post.id)
              .any((c) => c.isPending && !c.failed);
          if (!hasInFlight) return post.commentsCount;
          final existing = existingCounts[post.id] ?? post.commentsCount;
          return post.commentsCount > existing ? post.commentsCount : existing;
        }

        if (currentUser != null && posts.isNotEmpty) {
          final postIds = posts.map((p) => p.id).toList();
          final results = await Future.wait([
            _repository.getUserReactionsForPosts(postIds, currentUser.uid),
            _repository.getUserBookmarks(currentUser.uid),
          ]);

          final userReactions = results[0] as Map<String, Set<ReactionType>>;
          final userBookmarks = results[1] as Set<String>;

          final updatedPosts = posts.map((post) {
            return post.copyWith(
              userReactions: userReactions[post.id] ?? {},
              isBookmarked: userBookmarks.contains(post.id),
              commentsCount: resolvedCommentCount(post),
            );
          }).toList();

          if (!mounted) return;
          state = state.copyWith(
            posts: updatedPosts,
            isLoading: false,
            lastDocument: lastDoc,
            hasMorePosts: posts.length >= _pageSize,
          );
        } else {
          final updatedPosts = posts.map((post) {
            final count = resolvedCommentCount(post);
            if (count == post.commentsCount) return post;
            return post.copyWith(commentsCount: count);
          }).toList();
          if (!mounted) return;
          state = state.copyWith(
            posts: updatedPosts,
            isLoading: false,
            lastDocument: lastDoc,
            hasMorePosts: posts.length >= _pageSize,
          );
        }
      },
      onError: (e) {
        if (!mounted) return;
        final s = S(_ref.read(languageProvider).language);
        state = state.copyWith(
          isLoading: false,
          error: '${s.errorLoadingData}: $e',
        );
      },
    );
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  void setActiveTab(CommunityFeedTab tab) {
    if (state.activeTab != tab) {
      state = state.copyWith(activeTab: tab);
    }
  }

  void refreshPosts() {
    _subscription?.cancel();
    state = state.copyWith(
      isLoading: true,
      clearError: true,
      clearLastDocument: true,
      hasMorePosts: true,
    );
    _init();
  }

  Future<void> loadMorePosts() async {
    if (state.isLoadingMore ||
        !state.hasMorePosts ||
        state.lastDocument == null) {
      return;
    }

    state = state.copyWith(isLoadingMore: true);
    try {
      final result = await _repository.getMorePosts(
        state.lastDocument!,
        limit: _pageSize,
      );

      final newPosts = result.posts;
      final lastDoc = result.lastDocument;
      final currentUser = _ref.read(currentUserProvider);
      List<Post> updatedNewPosts = newPosts;

      if (currentUser != null && newPosts.isNotEmpty) {
        final postIds = newPosts.map((p) => p.id).toList();
        final userReactions = await _repository.getUserReactionsForPosts(
          postIds,
          currentUser.uid,
        );
        final userBookmarks = await _repository.getUserBookmarks(
          currentUser.uid,
        );
        updatedNewPosts = newPosts.map((post) {
          return post.copyWith(
            userReactions: userReactions[post.id] ?? {},
            isBookmarked: userBookmarks.contains(post.id),
          );
        }).toList();
      }

      if (!mounted) return;
      state = state.copyWith(
        posts: [...state.posts, ...updatedNewPosts],
        isLoadingMore: false,
        lastDocument: lastDoc,
        hasMorePosts: newPosts.length >= _pageSize,
      );
    } catch (e) {
      if (!mounted) return;
      state = state.copyWith(isLoadingMore: false);
      debugPrint('Error loading more posts: $e');
    }
  }

  void setCategory(PostCategory? category) {
    if (category == null || category == state.selectedCategory) {
      state = state.copyWith(clearCategory: true);
    } else {
      state = state.copyWith(selectedCategory: category);
    }
  }

  Future<void> addPost(
    String content,
    PostCategory category, {
    bool isAnonymous = false,
  }) async {
    if (state.posts.isEmpty) {
      state = state.copyWith(isLoading: true, clearError: true);
    } else {
      state = state.copyWith(clearError: true);
    }
    try {
      final currentUser = _ref.read(currentUserProvider);
      final badgeTier = _ref
          .read(monthlyGamificationProvider)
          .summary
          .publicBadgeTier;

      await _repository.addPost(
        content,
        category,
        isAnonymous: isAnonymous,
        authorId: currentUser?.uid,
        authorName: currentUser?.displayName ?? 'User',
        authorAvatar: currentUser?.photoUrl,
        authorBadgeTier: isAnonymous ? MonthlyBadgeTier.none : badgeTier,
      );
    } catch (e) {
      if (!mounted) return;
      final s = S(_ref.read(languageProvider).language);
      state = state.copyWith(isLoading: false, error: '${s.errorOccurred}: $e');
    }
  }

  Future<void> toggleReaction(String postId, ReactionType reactionType) async {
    final currentUser = _ref.read(currentUserProvider);

    final posts = state.posts.map((post) {
      if (post.id != postId) return post;

      final userReactions = Set<ReactionType>.from(post.userReactions);
      final reactions = Map<ReactionType, int>.from(post.reactions);
      final isAdding = !userReactions.contains(reactionType);

      if (!isAdding) {
        userReactions.remove(reactionType);
        final next = (reactions[reactionType] ?? 1) - 1;
        if (next <= 0) {
          reactions.remove(reactionType);
        } else {
          reactions[reactionType] = next;
        }
      } else {
        userReactions.add(reactionType);
        reactions[reactionType] = (reactions[reactionType] ?? 0) + 1;
      }

      _repository.toggleReaction(
        postId,
        reactionType,
        isAdding,
        reactorId: currentUser?.uid,
        reactorName: currentUser?.displayName,
      );

      return post.copyWith(userReactions: userReactions, reactions: reactions);
    }).toList();

    state = state.copyWith(posts: posts);
  }

  Future<void> toggleBookmark(String postId) async {
    final user = _ref.read(authProvider).user;
    if (user == null) {
      final s = S(_ref.read(languageProvider).language);
      state = state.copyWith(error: s.loginRequired);
      return;
    }

    final posts = state.posts.map((post) {
      if (post.id != postId) return post;
      final isBookmarked = !post.isBookmarked;
      _repository.toggleBookmark(postId, user.uid, isBookmarked);
      return post.copyWith(isBookmarked: isBookmarked);
    }).toList();

    state = state.copyWith(posts: posts);
  }

  /// Instant (<50ms) optimistic comment submission with deduplication and retry.
  Future<bool> addComment(String postId, String content) async {
    final trimmed = content.trim();
    if (trimmed.isEmpty) return false;

    final user = _ref.read(authProvider).user;
    if (user == null) {
      final s = S(_ref.read(languageProvider).language);
      state = state.copyWith(error: s.loginToComment);
      return false;
    }

    final badgeTier = _ref
        .read(monthlyGamificationProvider)
        .summary
        .publicBadgeTier;
    final tempId =
        'tmp_${user.uid}_${DateTime.now().microsecondsSinceEpoch}';
    final optimisticComment = Comment(
      id: tempId,
      author: Author(
        id: user.uid,
        name: user.displayName ?? 'User',
        avatarUrl: user.photoUrl,
        badgeTier: badgeTier,
      ),
      content: trimmed,
      createdAt: DateTime.now(),
      clientTempId: tempId,
      isPending: true,
    );

    // 1. Immediately append to pending queue and increment visible post count
    final nextPending = Map<String, List<Comment>>.from(
      state.pendingCommentsByPost,
    );
    nextPending[postId] = [...(nextPending[postId] ?? const []), optimisticComment];

    final updatedPosts = state.posts.map((p) {
      if (p.id != postId) return p;
      return p.copyWith(commentsCount: p.commentsCount + 1);
    }).toList();

    state = state.copyWith(
      posts: updatedPosts,
      pendingCommentsByPost: nextPending,
    );

    // 2. Persist to Firestore in background
    try {
      await _repository.addComment(
        postId,
        trimmed,
        authorId: user.uid,
        authorName: user.displayName ?? 'User',
        authorAvatar: user.photoUrl,
        authorBadgeTier: badgeTier,
        clientTempId: tempId,
      );
      if (!mounted) return true;
      // Remove pending entry once confirmed
      final cleaned = Map<String, List<Comment>>.from(
        state.pendingCommentsByPost,
      );
      cleaned[postId] = (cleaned[postId] ?? const [])
          .where((c) => c.clientTempId != tempId)
          .toList(growable: false);
      state = state.copyWith(pendingCommentsByPost: cleaned);
      return true;
    } catch (e) {
      debugPrint('Optimistic comment send failed: $e');
      if (!mounted) return false;
      final errored = Map<String, List<Comment>>.from(
        state.pendingCommentsByPost,
      );
      errored[postId] = (errored[postId] ?? const []).map((c) {
        if (c.clientTempId != tempId) return c;
        return c.copyWith(isPending: false, failed: true);
      }).toList(growable: false);
      final revertedPosts = state.posts.map((p) {
        if (p.id != postId) return p;
        return p.copyWith(
          commentsCount: p.commentsCount > 0 ? p.commentsCount - 1 : 0,
        );
      }).toList();
      state = state.copyWith(
        posts: revertedPosts,
        pendingCommentsByPost: errored,
      );
      return false;
    }
  }

  /// Retries a failed optimistic comment.
  Future<void> retryFailedComment(String postId, Comment failedComment) async {
    final removed = Map<String, List<Comment>>.from(
      state.pendingCommentsByPost,
    );
    removed[postId] = (removed[postId] ?? const [])
        .where((c) => c.clientTempId != failedComment.clientTempId)
        .toList(growable: false);
    state = state.copyWith(pendingCommentsByPost: removed);
    await addComment(postId, failedComment.content);
  }
}

final communityProvider =
    StateNotifierProvider<CommunityNotifier, CommunityState>((ref) {
      final repository = ref.watch(communityRepositoryProvider);
      return CommunityNotifier(repository, ref);
    });

final postCommentsProvider = StreamProvider.family<List<Comment>, String>((
  ref,
  postId,
) {
  final repository = ref.watch(communityRepositoryProvider);
  return repository.getComments(postId);
});
