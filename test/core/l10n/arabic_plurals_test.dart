import 'package:flutter_test/flutter_test.dart';
import 'package:sanad_app/core/l10n/arabic_plurals.dart';

void main() {
  group('ArabicPlurals (Spec 012 / T012-6)', () {
    test('formats questions across all 6 Arabic CLDR categories', () {
      expect(ArabicPlurals.questions(0), 'بدون أسئلة');
      expect(ArabicPlurals.questions(1), 'سؤال واحد');
      expect(ArabicPlurals.questions(2), 'سؤالان');
      expect(ArabicPlurals.questions(5), '5 أسئلة');
      expect(ArabicPlurals.questions(10), '10 أسئلة');
      expect(ArabicPlurals.questions(16), '16 سؤالاً');
      expect(ArabicPlurals.questions(26), '26 سؤالاً');
      expect(ArabicPlurals.questions(100), '100 سؤال');
    });

    test('formats days and minutes cleanly in Arabic and English', () {
      expect(ArabicPlurals.days(1), 'يوم واحد');
      expect(ArabicPlurals.days(2), 'يومان');
      expect(ArabicPlurals.days(6), '6 أيام');
      expect(ArabicPlurals.days(24), '24 يوماً');
      expect(ArabicPlurals.days(30), '30 يوماً');
      expect(ArabicPlurals.days(1, isArabic: false), '1 day');
      expect(ArabicPlurals.days(6, isArabic: false), '6 days');

      expect(
        ArabicPlurals.testMetadata(questionCount: 16, estimatedMinutes: 5),
        '16 سؤالاً · 5 دقائق',
      );
      expect(
        ArabicPlurals.testMetadata(
          questionCount: 16,
          estimatedMinutes: 5,
          isArabic: false,
        ),
        '16 questions · 5 mins',
      );
    });

    test('formats reactions and comments properly', () {
      expect(ArabicPlurals.reactions(2), 'تفاعلان');
      expect(ArabicPlurals.reactions(7), '7 تفاعلات');
      expect(ArabicPlurals.reactions(24), '24 تفاعلاً');
      expect(ArabicPlurals.comments(0), 'لا تعليقات');
      expect(ArabicPlurals.comments(1), 'تعليق واحد');
      expect(ArabicPlurals.comments(32), '32 تعليقاً');
    });
  });
}
