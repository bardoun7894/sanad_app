import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../auth/providers/auth_provider.dart';
import '../models/reel_item.dart';
import '../repositories/reels_repository.dart';

/// Live stream of published Sanad Reels for HomeStrip & ReelsPlayerScreen.
final publishedReelsProvider = StreamProvider.autoDispose<List<ReelItem>>((ref) {
  return ref.watch(reelsRepositoryProvider).watchPublishedReels();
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

  Future<void> ensureLoaded(String reelId) async {
    if (_loadedIds.contains(reelId)) return;
    final uid = _ref.read(authProvider).user?.uid;
    if (uid == null || uid.isEmpty) return;
    _loadedIds.add(reelId);
    final liked = await _repo.hasUserLiked(reelId, uid);
    if (liked && mounted) {
      state = {...state, reelId};
    }
  }

  Future<bool> toggleLike(String reelId) async {
    final uid = _ref.read(authProvider).user?.uid;
    if (uid == null || uid.isEmpty) return false;

    final wasLiked = state.contains(reelId);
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
