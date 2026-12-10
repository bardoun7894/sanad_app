import 'package:flutter_test/flutter_test.dart';
import 'package:sanad_app/core/services/sanad_sound_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeBackend implements SoundPlayerBackend {
  final List<String> playedAssets = [];
  final List<double> playedVolumes = [];
  bool disposed = false;

  @override
  Future<void> configureAmbient() async {}

  @override
  Future<void> playAsset(String assetPath, double volume) async {
    playedAssets.add(assetPath);
    playedVolumes.add(volume);
  }

  @override
  Future<void> dispose() async {
    disposed = true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('SanadSoundService (Spec 012 / Quiet Acoustics)', () {
    test('plays requested cue when enabled and not in a VoIP call', () async {
      final backend = _FakeBackend();
      final service = SanadSoundService(
        backend: backend,
        isInCall: () => false,
        triggerHaptics: false,
      );

      final played = await service.play(SanadSoundCue.celebrate);
      expect(played, isTrue);
      expect(backend.playedAssets, ['audio/sg_celebrate.wav']);
      expect(backend.playedVolumes.single, closeTo(0.60, 0.001));
    });

    test('suppresses audio completely during an active Zego call', () async {
      final backend = _FakeBackend();
      bool inCall = true;
      final service = SanadSoundService(
        backend: backend,
        isInCall: () => inCall,
        triggerHaptics: false,
      );

      expect(await service.play(SanadSoundCue.complete), isFalse);
      expect(backend.playedAssets, isEmpty);

      inCall = false;
      expect(await service.play(SanadSoundCue.complete), isTrue);
      expect(backend.playedAssets, ['audio/sg_complete.wav']);
    });

    test('persists mute toggle in SharedPreferences and suppresses playback', () async {
      final backend = _FakeBackend();
      final service = SanadSoundService(
        backend: backend,
        isInCall: () => false,
        triggerHaptics: false,
      );

      await service.setEnabled(false);
      expect(await service.play(SanadSoundCue.reaction), isFalse);
      expect(backend.playedAssets, isEmpty);

      // Re-instantiate and verify persisted mute preference is honored.
      final reloaded = SanadSoundService(
        backend: backend,
        isInCall: () => false,
        triggerHaptics: false,
      );
      await reloaded.loadPreference();
      expect(reloaded.isEnabled, isFalse);
      expect(await reloaded.play(SanadSoundCue.unlock), isFalse);
    });
  });
}
