/// Daily-challenge completion lock, driven by the admin dashboard's
/// `duration_minutes`. Mirrors `resolveLockMs` in
/// `functions/lib/monthlyGamification.js`.
class ChallengeLock {
  ChallengeLock._();

  static const Duration fallback = Duration(hours: 10);

  /// 10h fallback when unset, capped at 23h so it opens inside the 24h window.
  static Duration fromMinutes(int? minutes) {
    if (minutes == null || minutes <= 0) return fallback;
    return Duration(minutes: minutes.clamp(1, 23 * 60));
  }

  /// Human label, e.g. "ساعة" / "15 دقيقة" / "1 hour" / "15 minutes".
  static String label(Duration lock, {required bool isArabic}) {
    final m = lock.inMinutes;
    final useHours = m >= 60 && m % 60 == 0;
    final n = useHours ? m ~/ 60 : m;
    if (!isArabic) {
      final unit = useHours ? 'hour' : 'minute';
      return '$n $unit${n == 1 ? '' : 's'}';
    }
    final forms = useHours
        ? const ['ساعة', 'ساعتين', 'ساعات']
        : const ['دقيقة', 'دقيقتين', 'دقائق'];
    if (n == 1) return forms[0];
    if (n == 2) return forms[1];
    return '$n ${n <= 10 ? forms[2] : forms[0]}';
  }
}
