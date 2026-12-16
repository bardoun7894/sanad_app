import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../auth/providers/auth_provider.dart';
import '../models/reel_item.dart';
import '../repositories/reels_repository.dart';
import '../services/youtube_shorts_feed_service.dart';

final youtubeShortsFeedServiceProvider = Provider<YouTubeShortsFeedService>((
  ref,
) {
  return YouTubeShortsFeedService();
});

/// Live YouTube Shorts fetched from Sanad Therapy's official Shorts tab.
/// Uses `autoDispose` so an empty transient failure isn't stuck cached for the
/// entire app session, while successful non-empty results remain cached inside
/// [YouTubeShortsFeedService] for its TTL.
final youtubeShortsFeedProvider = FutureProvider.autoDispose<List<ReelItem>>((
  ref,
) async {
  return ref.watch(youtubeShortsFeedServiceProvider).fetchShorts();
});

/// Firestore curated reels stream.
final firestorePublishedReelsProvider = StreamProvider.autoDispose<List<ReelItem>>((
  ref,
) {
  return ref.watch(reelsRepositoryProvider).watchPublishedReels();
});

/// Combined live stream of published Sanad Reels (Admin Firestore reels +
/// automatic YouTube Shorts from Sanad's channel) for HomeStrip & ReelsPlayerScreen.
final publishedReelsProvider = Provider.autoDispose<AsyncValue<List<ReelItem>>>((
  ref,
) {
  final firestoreAsync = ref.watch(firestorePublishedReelsProvider);
  final youtubeAsync = ref.watch(youtubeShortsFeedProvider);

  final firestoreItems = firestoreAsync.valueOrNull;
  final youtubeItems = youtubeAsync.valueOrNull;

  if (firestoreItems != null || youtubeItems != null) {
    final merged = YouTubeShortsFeedService.mergeReels(
      firestoreReels: firestoreItems ?? const [],
      youtubeShorts: youtubeItems ?? const [],
    );
    return AsyncValue.data(merged);
  }

  if (firestoreAsync.isLoading || youtubeAsync.isLoading) {
    return const AsyncValue.loading();
  }

  if (firestoreAsync.hasError) {
    return AsyncValue.error(
      firestoreAsync.error!,
      firestoreAsync.stackTrace ?? StackTrace.current,
    );
  }

  return const AsyncValue.data([]);
});

/// Admin CMS stream of all reels (draft + published).
final adminReelsProvider = StreamProvider.autoDispose<List<ReelItem>>((ref) {
  return ref.watch(reelsRepositoryProvider).watchAllReelsForAdmin();
});

/// Optimistic local set of reel IDs liked in the current session.
class LikedReelsNotifier extends StateNotifier<Set<String>> {
  final ReelsRepository _repo;
  final Ref _ref;
  final Set<String> _loadedIds = {};

  LikedReelsNotifier(this._repo, this._ref) : super(const {});

  bool _isExternalYouTubeFeedItem(String reelId) => reelId.startsWith('yt_');

  Future<void> ensureLoaded(String reelId) async {
    if (_loadedIds.contains(reelId) || _isExternalYouTubeFeedItem(reelId)) {
      return;
    }
    final uid = _ref.read(authProvider).user?.uid;
    if (uid == null || uid.isEmpty) return;
    _loadedIds.add(reelId);
    final liked = await _repo.hasUserLiked(reelId, uid);
    if (liked && mounted) {
      state = {...state, reelId};
    }
  }

  Future<bool> toggleLike(String reelId) async {
    final wasLiked = state.contains(reelId);
    // Live YouTube Shorts not yet mirrored in Firestore use local session state.
    if (_isExternalYouTubeFeedItem(reelId)) {
      state = wasLiked
          ? state.where((id) => id != reelId).toSet()
          : {...state, reelId};
      return !wasLiked;
    }

    final uid = _ref.read(authProvider).user?.uid;
    if (uid == null || uid.isEmpty) return false;

    // Optimistic flip
    state = wasLiked
        ? state.where((id) => id != reelId).toSet()
        : {...state, reelId};

    try {
      final serverLiked = await _repo.toggleLike(reelId: reelId, uid: uid);
      if (mounted) {
        state = serverLiked
            ? {...state, reelId}
            : state.where((id) => id != reelId).toSet();
      }
      return serverLiked;
    } catch (_) {
      // Revert on failure
      if (mounted) {
        state = wasLiked
            ? {...state, reelId}
            : state.where((id) => id != reelId).toSet();
      }
      return wasLiked;
    }
  }
}

final likedReelsProvider =
    StateNotifierProvider<LikedReelsNotifier, Set<String>>((ref) {
      return LikedReelsNotifier(ref.watch(reelsRepositoryProvider), ref);
    });
