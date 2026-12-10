import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'zego_call_service.dart';

/// Calm acoustic cues mastered at -16 LUFS (Spec 012 / SOUND-AND-MOTION.md).
enum SanadSoundCue {
  tap('audio/sg_tap.wav', 0.35),
  glide('audio/sg_glide.wav', 0.35),
  reaction('audio/sg_reaction.wav', 0.42),
  comment('audio/sg_comment.wav', 0.40),
  unlock('audio/sg_unlock.wav', 0.50),
  complete('audio/sg_complete.wav', 0.55),
  badgeEquip('audio/sg_badge_equip.wav', 0.50),
  celebrate('audio/sg_celebrate.wav', 0.60);

  const SanadSoundCue(this.assetPath, this.defaultVolume);

  final String assetPath;
  final double defaultVolume;
}

/// Abstract audio sink so unit tests can verify playback & mute guards without
/// touching native platform audio channels.
abstract class SoundPlayerBackend {
  Future<void> configureAmbient();
  Future<void> playAsset(String assetPath, double volume);
  Future<void> dispose();
}

class _AudioPlayersBackend implements SoundPlayerBackend {
  _AudioPlayersBackend() : _player = AudioPlayer();

  final AudioPlayer _player;
  bool _configured = false;

  @override
  Future<void> configureAmbient() async {
    if (_configured) return;
    _configured = true;
    try {
      await _player.setPlayerMode(PlayerMode.lowLatency);
      await _player.setAudioContext(
        AudioContext(
          iOS: AudioContextIOS(
            category: AVAudioSessionCategory.ambient,
            options: const {AVAudioSessionOptions.mixWithOthers},
          ),
          android: const AudioContextAndroid(
            isSpeakerphoneOn: false,
            stayAwake: false,
            contentType: AndroidContentType.sonification,
            usageType: AndroidUsageType.assistanceSonification,
            audioFocus: AndroidAudioFocus.none,
          ),
        ),
      );
    } catch (e) {
      debugPrint('SanadSoundService: ambient context setup skipped: $e');
    }
  }

  @override
  Future<void> playAsset(String assetPath, double volume) async {
    await configureAmbient();
    await _player.setVolume(volume.clamp(0.0, 1.0));
    await _player.play(AssetSource(assetPath));
  }

  @override
  Future<void> dispose() => _player.dispose();
}

/// Quiet Acoustics & paired Haptics service (Spec 012).
///
/// Hard safety guarantees:
/// 1. Uses iOS `AVAudioSessionCategory.ambient` + `mixWithOthers` and Android
///    `AudioFocus.none` — never ducks Spotify/podcasts or interrupts calls.
/// 2. Automatically stays silent whenever [isInCall] returns `true` (Zego VoIP).
/// 3. Persists the user's "Quiet Acoustics" preference in `SharedPreferences`.
class SanadSoundService {
  SanadSoundService({
    SoundPlayerBackend? backend,
    bool Function()? isInCall,
    bool enabled = true,
    bool triggerHaptics = true,
  })  : _backend = backend ?? _AudioPlayersBackend(),
        _isInCall = isInCall ?? (() => ZegoCallService.instance.isInCall),
        _enabled = enabled,
        _triggerHaptics = triggerHaptics;

  static const String quietAcousticsPrefName = 'sanad_quiet_acoustics_enabled';

  final SoundPlayerBackend _backend;
  final bool Function() _isInCall;
  final bool _triggerHaptics;
  bool _enabled;
  DateTime? _lastPlayAt;

  bool get isEnabled => _enabled;

  Future<void> loadPreference() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _enabled = prefs.getBool(quietAcousticsPrefName) ?? true;
    } catch (e) {
      debugPrint('SanadSoundService: failed to load preference: $e');
    }
  }

  Future<void> setEnabled(bool enabled) async {
    _enabled = enabled;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(quietAcousticsPrefName, enabled);
    } catch (e) {
      debugPrint('SanadSoundService: failed to persist preference: $e');
    }
  }

  /// Play a calm acoustic cue paired with gentle tactile feedback.
  /// Returns `true` if audio playback was invoked, `false` if suppressed.
  Future<bool> play(SanadSoundCue cue, {bool haptic = true}) async {
    if (_isInCall()) return false;

    if (haptic && _triggerHaptics) {
      _playHaptic(cue);
    }

    if (!_enabled) return false;

    // Rate-limit rapid consecutive micro-cues (65ms debounce) to avoid audio spam.
    final now = DateTime.now();
    if (cue == SanadSoundCue.tap &&
        _lastPlayAt != null &&
        now.difference(_lastPlayAt!).inMilliseconds < 65) {
      return false;
    }
    _lastPlayAt = now;

    try {
      await _backend.playAsset(cue.assetPath, cue.defaultVolume);
      return true;
    } catch (e) {
      debugPrint('SanadSoundService: playback skipped (${cue.name}): $e');
      return false;
    }
  }

  void _playHaptic(SanadSoundCue cue) {
    try {
      switch (cue) {
        case SanadSoundCue.tap:
        case SanadSoundCue.glide:
          HapticFeedback.selectionClick();
        case SanadSoundCue.reaction:
        case SanadSoundCue.comment:
        case SanadSoundCue.unlock:
          HapticFeedback.lightImpact();
        case SanadSoundCue.complete:
        case SanadSoundCue.badgeEquip:
        case SanadSoundCue.celebrate:
          HapticFeedback.mediumImpact();
      }
    } catch (_) {
      // Haptics unavailable on web/tests — ignore safely.
    }
  }

  Future<void> dispose() => _backend.dispose();
}

final sanadSoundServiceProvider = Provider<SanadSoundService>((ref) {
  final service = SanadSoundService();
  service.loadPreference();
  ref.onDispose(service.dispose);
  return service;
});

final quietAcousticsEnabledProvider =
    StateNotifierProvider<QuietAcousticsNotifier, bool>((ref) {
  return QuietAcousticsNotifier(ref.watch(sanadSoundServiceProvider));
});

class QuietAcousticsNotifier extends StateNotifier<bool> {
  QuietAcousticsNotifier(this._service) : super(_service.isEnabled) {
    _hydrate();
  }

  final SanadSoundService _service;

  Future<void> _hydrate() async {
    await _service.loadPreference();
    if (mounted) state = _service.isEnabled;
  }

  Future<void> toggle(bool value) async {
    state = value;
    await _service.setEnabled(value);
    if (value) {
      await _service.play(SanadSoundCue.tap);
    }
  }
}
