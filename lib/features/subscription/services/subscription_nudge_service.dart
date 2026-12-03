import 'package:hive_flutter/hive_flutter.dart';

/// Durable throttle for the personalized subscription nudge.
///
/// The nudge may fire on a 15-minute in-app timer and on every app resume, but
/// we cap it to at most once per [_cooldown] so it stays a gentle,
/// hook-ethical prompt rather than a spam loop. Backed by Hive, mirroring
/// [SubscriptionStorageService]'s box pattern, so the cap survives app
/// restarts (all other prompt guards in the app are in-memory only).
class SubscriptionNudgeService {
  static const String _boxName = 'subscription_nudge';
  static const String _lastShownKey = 'lastNudgeShownAt';
  static const String _firstSeenKey = 'firstSeenAt';
  static const Duration _cooldown = Duration(hours: 24);
  static const Duration _initialGrace = Duration(minutes: 15);

  Box<String>? _box;

  SubscriptionNudgeService({Box<String>? boxOverride}) : _box = boxOverride;

  Future<Box<String>?> _getBox() async {
    try {
      if (_box == null || !_box!.isOpen) {
        _box = await Hive.openBox<String>(_boxName);
      }
      return _box;
    } catch (_) {
      return null;
    }
  }

  /// Records the first time the user landed on Home so the subscription nudge
  /// never interrupts Minute-0 onboarding or a quick app-switch return.
  Future<void> ensureFirstSeenRecorded({DateTime? now}) async {
    final box = await _getBox();
    if (box == null) return;
    if (box.get(_firstSeenKey) == null) {
      await box.put(_firstSeenKey, (now ?? DateTime.now()).toIso8601String());
    }
  }

  /// Whether the user has experienced enough value and cooldown time has
  /// elapsed to show a calm subscription recommendation.
  ///
  /// Hooked §6 ethical conversion guardrail:
  /// - Never nudge before the user has earned at least one value moment
  ///   (e.g., logged a mood or started/completed a challenge).
  /// - Never nudge during the first [_initialGrace] window after first open.
  /// - Cap to at most once every [_cooldown] (24 hours).
  Future<bool> canShowNudge({
    required bool hasEarnedValue,
    DateTime? now,
  }) async {
    if (!hasEarnedValue) return false;

    final current = now ?? DateTime.now();
    final box = await _getBox();
    if (box == null) return false;

    final firstRaw = box.get(_firstSeenKey);
    if (firstRaw == null) {
      await box.put(_firstSeenKey, current.toIso8601String());
      return false;
    }
    final firstSeen = DateTime.tryParse(firstRaw);
    if (firstSeen != null && current.difference(firstSeen) < _initialGrace) {
      return false;
    }

    final raw = box.get(_lastShownKey);
    if (raw == null) return true;
    final last = DateTime.tryParse(raw);
    if (last == null) return true;
    return current.difference(last) >= _cooldown;
  }

  /// Record that the nudge was shown now, starting the cooldown window.
  Future<void> markShown({DateTime? now}) async {
    final box = await _getBox();
    if (box == null) return;
    await box.put(_lastShownKey, (now ?? DateTime.now()).toIso8601String());
  }

  /// User tapped "Maybe later" — same effect as [markShown] (respect the
  /// dismissal for the full cooldown window).
  Future<void> markDismissedForToday({DateTime? now}) => markShown(now: now);
}
