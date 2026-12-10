import 'package:flutter/foundation.dart';
import 'package:video_player/video_player.dart';
import '../../../core/services/zego_call_service.dart';
import '../models/reel_item.dart';

/// Pure sliding-window index tracker enforcing at most 3 active video controllers
/// (`current - 1`, `current`, `current + 1`) to guarantee zero OOM across long feeds.
class ReelWindowTracker<T> {
  final Map<int, T> _active = {};
  final T Function(int index) _create;
  final void Function(int index, T controller) _dispose;

  ReelWindowTracker({
    required T Function(int index) create,
    required void Function(int index, T controller) dispose,
  }) : _create = create,
       _dispose = dispose;

  int get activeCount => _active.length;
  Iterable<int> get activeIndices => _active.keys;
  T? controllerAt(int index) => _active[index];

  /// Updates the active window around [currentIndex] within `[0, totalCount - 1]`.
  void focusIndex(int currentIndex, {required int totalCount}) {
    final desired = <int>{};
    for (int i = currentIndex - 1; i <= currentIndex + 1; i++) {
      if (i >= 0 && i < totalCount) desired.add(i);
    }

    // Dispose controllers outside the sliding window first to free codecs.
    final toRemove = _active.keys
        .where((i) => !desired.contains(i))
        .toList(growable: false);
    for (final index in toRemove) {
      final ctrl = _active.remove(index);
      if (ctrl != null) _dispose(index, ctrl);
    }

    // Allocate missing controllers inside the window.
    for (final index in desired) {
      _active.putIfAbsent(index, () => _create(index));
    }
  }

  void disposeAll() {
    final entries = _active.entries.toList(growable: false);
    _active.clear();
    for (final entry in entries) {
      _dispose(entry.key, entry.value);
    }
  }
}

/// Manages real [VideoPlayerController] instances using [ReelWindowTracker],
/// automatically muting/pausing on Zego calls, backgrounding, or page changes.
class ReelPlayerPool extends ChangeNotifier {
  final List<ReelItem> reels;
  final bool Function() _isInCall;

  late final ReelWindowTracker<VideoPlayerController?> _tracker;
  final Set<int> _initialized = {};
  int _currentIndex = 0;
  bool _isMuted = false;
  bool _isPausedManually = false;
  bool _isDisposed = false;

  ReelPlayerPool({
    required this.reels,
    bool Function()? isInCall,
  }) : _isInCall = isInCall ?? (() => ZegoCallService.instance.isInCall) {
    _tracker = ReelWindowTracker<VideoPlayerController?>(
      create: _createController,
      dispose: _disposeController,
    );
  }

  int get currentIndex => _currentIndex;
  bool get isMuted => _isMuted;
  bool get isPausedManually => _isPausedManually;
  int get activeControllerCount => _tracker.activeCount;

  VideoPlayerController? controllerAt(int index) => _tracker.controllerAt(index);

  bool isInitialized(int index) => _initialized.contains(index);

  VideoPlayerController? _createController(int index) {
    if (index < 0 || index >= reels.length) return null;
    final reel = reels[index];
    if (reel.isYouTubeShort || reel.videoUrl.trim().isEmpty) return null;

    final uri = Uri.tryParse(reel.videoUrl.trim());
    if (uri == null) return null;

    final controller = VideoPlayerController.networkUrl(uri);
    controller.setLooping(true);
    controller
        .initialize()
        .then((_) {
          if (_isDisposed || _tracker.controllerAt(index) != controller) {
            controller.dispose();
            return;
          }
          _initialized.add(index);
          final shouldPlay =
              index == _currentIndex && !_isPausedManually && !_isInCall();
          controller.setVolume(_isMuted ? 0.0 : 1.0);
          if (shouldPlay) {
            controller.play();
          } else {
            controller.pause();
          }
          notifyListeners();
        })
        .catchError((Object e) {
          debugPrint('Reel video init failed at $index: $e');
        });
    return controller;
  }

  void _disposeController(int index, VideoPlayerController? controller) {
    _initialized.remove(index);
    controller?.pause();
    controller?.dispose();
  }

  void focusIndex(int index) {
    if (_isDisposed) return;
    _currentIndex = index;
    _isPausedManually = false;
    _tracker.focusIndex(index, totalCount: reels.length);

    for (final activeIdx in _tracker.activeIndices) {
      final ctrl = _tracker.controllerAt(activeIdx);
      if (ctrl == null || !_initialized.contains(activeIdx)) continue;
      if (activeIdx == _currentIndex && !_isInCall()) {
        ctrl.setVolume(_isMuted ? 0.0 : 1.0);
        ctrl.play();
      } else {
        ctrl.pause();
        ctrl.seekTo(Duration.zero);
      }
    }
    notifyListeners();
  }

  void togglePlayPause() {
    if (_isDisposed) return;
    final ctrl = _tracker.controllerAt(_currentIndex);
    if (ctrl == null || !_initialized.contains(_currentIndex)) return;
    if (ctrl.value.isPlaying) {
      _isPausedManually = true;
      ctrl.pause();
    } else if (!_isInCall()) {
      _isPausedManually = false;
      ctrl.play();
    }
    notifyListeners();
  }

  void toggleMute() {
    if (_isDisposed) return;
    _isMuted = !_isMuted;
    final ctrl = _tracker.controllerAt(_currentIndex);
    ctrl?.setVolume(_isMuted ? 0.0 : 1.0);
    notifyListeners();
  }

  void pauseAll() {
    if (_isDisposed) return;
    for (final idx in _tracker.activeIndices) {
      _tracker.controllerAt(idx)?.pause();
    }
    notifyListeners();
  }

  void resumeCurrentIfAllowed() {
    if (_isDisposed || _isPausedManually || _isInCall()) return;
    final ctrl = _tracker.controllerAt(_currentIndex);
    if (ctrl != null && _initialized.contains(_currentIndex)) {
      ctrl.setVolume(_isMuted ? 0.0 : 1.0);
      ctrl.play();
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    _tracker.disposeAll();
    super.dispose();
  }
}
