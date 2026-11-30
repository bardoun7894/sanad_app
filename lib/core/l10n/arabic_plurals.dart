/// Authentic 6-category Arabic CLDR pluralization helpers (Spec 012 / T012-6).
///
/// Fixes broken Arabic plural phrasing such as "16 أسئلة" (incorrect) ->
/// "16 سؤالاً" (correct accusative singular for 11..99), and handles
/// zero / singular (1) / dual (2) / few (3..10) / many (11..99) / hundred+ (100+).
class ArabicPlurals {
  ArabicPlurals._();

  static String format({
    required int count,
    required String zero,
    required String one,
    required String two,
    required String few,
    required String many,
    required String other,
  }) {
    final n = count.abs();
    if (n == 0) return zero;
    if (n == 1) return one;
    if (n == 2) return two;
    final mod100 = n % 100;
    if (mod100 >= 3 && mod100 <= 10) return '$count $few';
    if (mod100 >= 11 && mod100 <= 99) return '$count $many';
    return '$count $other';
  }

  static String days(int count, {bool isArabic = true}) {
    if (!isArabic) return count == 1 ? '1 day' : '$count days';
    return format(
      count: count,
      zero: '0 أيام',
      one: 'يوم واحد',
      two: 'يومان',
      few: 'أيام',
      many: 'يوماً',
      other: 'يوم',
    );
  }

  static String questions(int count, {bool isArabic = true}) {
    if (!isArabic) return count == 1 ? '1 question' : '$count questions';
    return format(
      count: count,
      zero: 'بدون أسئلة',
      one: 'سؤال واحد',
      two: 'سؤالان',
      few: 'أسئلة',
      many: 'سؤالاً',
      other: 'سؤال',
    );
  }

  static String minutes(int count, {bool isArabic = true}) {
    if (!isArabic) return count == 1 ? '1 min' : '$count mins';
    return format(
      count: count,
      zero: 'أقل من دقيقة',
      one: 'دقيقة واحدة',
      two: 'دقيقتان',
      few: 'دقائق',
      many: 'دقيقة',
      other: 'دقيقة',
    );
  }

  static String reactions(int count, {bool isArabic = true}) {
    if (!isArabic) return count == 1 ? '1 reaction' : '$count reactions';
    return format(
      count: count,
      zero: '0 تفاعل',
      one: 'تفاعل واحد',
      two: 'تفاعلان',
      few: 'تفاعلات',
      many: 'تفاعلاً',
      other: 'تفاعل',
    );
  }

  static String comments(int count, {bool isArabic = true}) {
    if (!isArabic) return count == 1 ? '1 comment' : '$count comments';
    return format(
      count: count,
      zero: 'لا تعليقات',
      one: 'تعليق واحد',
      two: 'تعليقان',
      few: 'تعليقات',
      many: 'تعليقاً',
      other: 'تعليق',
    );
  }

  static String sessions(int count, {bool isArabic = true}) {
    if (!isArabic) return count == 1 ? '1 session' : '$count sessions';
    return format(
      count: count,
      zero: '0 جلسات',
      one: 'جلسة واحدة',
      two: 'جلستان',
      few: 'جلسات',
      many: 'جلسة',
      other: 'جلسة',
    );
  }

  static String posts(int count, {bool isArabic = true}) {
    if (!isArabic) return count == 1 ? '1 post' : '$count posts';
    return format(
      count: count,
      zero: '0 منشورات',
      one: 'منشور واحد',
      two: 'منشوران',
      few: 'منشورات',
      many: 'منشوراً',
      other: 'منشور',
    );
  }

  /// Compact test metadata e.g. "16 سؤالاً · 5 دقائق" or "16 questions · 5 mins".
  static String testMetadata({
    required int questionCount,
    required int estimatedMinutes,
    bool isArabic = true,
  }) {
    final q = questions(questionCount, isArabic: isArabic);
    final m = minutes(estimatedMinutes, isArabic: isArabic);
    return '$q · $m';
  }
}
