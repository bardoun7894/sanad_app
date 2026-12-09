import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../../core/providers/system_settings_provider.dart';

const String _seasonalSplashBoxName = 'seasonal_splash_box';
const String _seasonalSplashCacheKey = 'config';

/// Lightweight model representing an active seasonal pre-splash screen.
class SeasonalSplashConfig {
  final bool enabled;
  final String imageUrl;
  final String title;
  final DateTime? startAt;
  final DateTime? endAt;
  final int durationSeconds;

  const SeasonalSplashConfig({
    required this.enabled,
    required this.imageUrl,
    this.title = '',
    this.startAt,
    this.endAt,
    this.durationSeconds = 3,
  });

  factory SeasonalSplashConfig.fromSettings(SystemSettings s) {
    return SeasonalSplashConfig(
      enabled: s.seasonalSplashEnabled,
      imageUrl: s.seasonalSplashImageUrl,
      title: s.seasonalSplashTitle,
      startAt: s.seasonalSplashStartAt,
      endAt: s.seasonalSplashEndAt,
      durationSeconds: s.seasonalSplashDurationSeconds,
    );
  }

  factory SeasonalSplashConfig.fromCacheMap(Map<dynamic, dynamic> map) {
    DateTime? parseIso(dynamic raw) {
      if (raw is String && raw.isNotEmpty) return DateTime.tryParse(raw);
      return null;
    }

    return SeasonalSplashConfig(
      enabled: map['enabled'] == true,
      imageUrl: (map['imageUrl'] as String? ?? '').trim(),
      title: (map['title'] as String? ?? '').trim(),
      startAt: parseIso(map['startAt']),
      endAt: parseIso(map['endAt']),
      durationSeconds: ((map['durationSeconds'] as num?)?.toInt() ?? 3).clamp(
        SystemSettings.kMinSeasonalSplashSeconds,
        SystemSettings.kMaxSeasonalSplashSeconds,
      ),
    );
  }

  Map<String, dynamic> toCacheMap() => {
    'enabled': enabled,
    'imageUrl': imageUrl,
    'title': title,
    'startAt': startAt?.toIso8601String(),
    'endAt': endAt?.toIso8601String(),
    'durationSeconds': durationSeconds,
  };

  bool isActiveAt(DateTime now) {
    if (!enabled) return false;
    final url = imageUrl.trim();
    if (!url.startsWith('http://') && !url.startsWith('https://')) return false;
    if (startAt != null && now.isBefore(startAt!)) return false;
    if (endAt != null && now.isAfter(endAt!)) return false;
    return true;
  }
}

/// Resolves the remote seasonal pre-splash configuration without blocking cold
/// start when offline or slow.
///
/// Strategy:
/// 1. Try a fresh Firestore read of `system_settings/config` with a short
///    timeout (1.4s) so enabling OR disabling a seasonal splash from the admin
///    dashboard takes effect immediately without requiring an app update.
/// 2. Persist the latest config to Hive so offline launches still honor the
///    scheduled start/end dates.
/// 3. If Firestore times out or fails, fall back to the Hive cache.
class SeasonalSplashService {
  SeasonalSplashService({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  Future<SeasonalSplashConfig?> resolveActiveConfig({
    DateTime? now,
    Duration fetchTimeout = const Duration(milliseconds: 1400),
  }) async {
    final currentTime = now ?? DateTime.now();

    SeasonalSplashConfig? resolved;
    try {
      final doc = await _firestore
          .collection('system_settings')
          .doc('config')
          .get(const GetOptions(source: Source.serverAndCache))
          .timeout(fetchTimeout);
      if (doc.exists && doc.data() != null) {
        final settings = SystemSettings.fromMap(doc.data()!);
        resolved = SeasonalSplashConfig.fromSettings(settings);
        await _writeCache(resolved);
      }
    } catch (e) {
      debugPrint('SeasonalSplashService: remote fetch skipped ($e)');
    }

    resolved ??= await _readCache();
    if (resolved == null) return null;
    return resolved.isActiveAt(currentTime) ? resolved : null;
  }

  Future<void> _writeCache(SeasonalSplashConfig config) async {
    try {
      final box = await Hive.openBox(_seasonalSplashBoxName);
      await box.put(_seasonalSplashCacheKey, config.toCacheMap());
    } catch (e) {
      debugPrint('SeasonalSplashService: cache write failed ($e)');
    }
  }

  Future<SeasonalSplashConfig?> _readCache() async {
    try {
      final box = await Hive.openBox(_seasonalSplashBoxName);
      final raw = box.get(_seasonalSplashCacheKey);
      if (raw is Map) {
        return SeasonalSplashConfig.fromCacheMap(raw);
      }
    } catch (e) {
      debugPrint('SeasonalSplashService: cache read failed ($e)');
    }
    return null;
  }
}
