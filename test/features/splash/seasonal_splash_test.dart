import 'package:flutter_test/flutter_test.dart';
import 'package:sanad_app/core/providers/system_settings_provider.dart';
import 'package:sanad_app/features/splash/seasonal_splash_service.dart';

void main() {
  group('SystemSettings seasonal splash schedule', () {
    final now = DateTime.utc(2026, 3, 10, 12, 0);

    test('inactive when disabled or image URL is empty', () {
      const disabled = SystemSettings(
        seasonalSplashEnabled: false,
        seasonalSplashImageUrl: 'https://cdn.example.com/ramadan.png',
      );
      expect(disabled.isSeasonalSplashActiveAt(now), isFalse);

      const noImage = SystemSettings(
        seasonalSplashEnabled: true,
        seasonalSplashImageUrl: '',
      );
      expect(noImage.isSeasonalSplashActiveAt(now), isFalse);
    });

    test('active inside schedule window and inactive before/after window', () {
      final active = SystemSettings(
        seasonalSplashEnabled: true,
        seasonalSplashImageUrl: 'https://cdn.example.com/ramadan.png',
        seasonalSplashTitle: 'رمضان كريم',
        seasonalSplashStartAt: DateTime.utc(2026, 3, 1),
        seasonalSplashEndAt: DateTime.utc(2026, 3, 30),
        seasonalSplashDurationSeconds: 3,
      );
      expect(active.isSeasonalSplashActiveAt(now), isTrue);
      expect(
        active.isSeasonalSplashActiveAt(DateTime.utc(2026, 2, 20)),
        isFalse,
      );
      expect(
        active.isSeasonalSplashActiveAt(DateTime.utc(2026, 4, 2)),
        isFalse,
      );
    });

    test('fromMap clamps duration to 2..5 seconds and round-trips toMap', () {
      final settings = SystemSettings.fromMap({
        'seasonal_splash_enabled': true,
        'seasonal_splash_image_url': 'https://cdn.example.com/eid.png',
        'seasonal_splash_title': 'عيد مبارك',
        'seasonal_splash_duration_seconds': 99,
      });
      expect(settings.seasonalSplashDurationSeconds, 5);
      final map = settings.toMap();
      expect(map['seasonal_splash_enabled'], isTrue);
      expect(map['seasonal_splash_image_url'], 'https://cdn.example.com/eid.png');
      expect(map['seasonal_splash_title'], 'عيد مبارك');
      expect(map['seasonal_splash_duration_seconds'], 5);
    });
  });

  group('SeasonalSplashConfig', () {
    test('serializes and deserializes cleanly for offline Hive cache', () {
      final original = SeasonalSplashConfig(
        enabled: true,
        imageUrl: 'https://cdn.example.com/ramadan.png',
        title: 'رمضان كريم',
        startAt: DateTime.utc(2026, 3, 1),
        endAt: DateTime.utc(2026, 3, 30),
        durationSeconds: 3,
      );

      final roundTripped = SeasonalSplashConfig.fromCacheMap(original.toCacheMap());
      expect(roundTripped.enabled, isTrue);
      expect(roundTripped.imageUrl, original.imageUrl);
      expect(roundTripped.title, original.title);
      expect(roundTripped.durationSeconds, 3);
      expect(roundTripped.isActiveAt(DateTime.utc(2026, 3, 15)), isTrue);
      expect(roundTripped.isActiveAt(DateTime.utc(2026, 4, 5)), isFalse);
    });
  });
}
