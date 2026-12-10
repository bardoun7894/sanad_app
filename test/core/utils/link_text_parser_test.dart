import 'package:flutter_test/flutter_test.dart';
import 'package:sanad_app/core/utils/link_text_parser.dart';

void main() {
  group('normalizeSafeUrl', () {
    test('normalizes valid https, http, bare domain, mailto and tel URLs', () {
      expect(
        normalizeSafeUrl('https://sanad.app/offers'),
        'https://sanad.app/offers',
      );
      expect(
        normalizeSafeUrl('http://example.com/path'),
        'http://example.com/path',
      );
      expect(normalizeSafeUrl('www.sanad.app/help'), 'https://www.sanad.app/help');
      expect(normalizeSafeUrl('mailto:support@sanad.app'), 'mailto:support@sanad.app');
      expect(normalizeSafeUrl('tel:+966500000000'), 'tel:+966500000000');
    });

    test('rejects dangerous or empty schemes', () {
      expect(normalizeSafeUrl(''), isNull);
      expect(normalizeSafeUrl('   '), isNull);
      expect(normalizeSafeUrl('javascript:alert(1)'), isNull);
      expect(normalizeSafeUrl('data:text/html,<h1>x</h1>'), isNull);
      expect(normalizeSafeUrl('file:///etc/passwd'), isNull);
    });
  });

  group('formatMaskedLink & parseLinkSegments', () {
    test('formats masked link with cover label', () {
      expect(
        formatMaskedLink('اضغط هنا', 'https://sanad.app/book'),
        '[اضغط هنا](https://sanad.app/book)',
      );
      expect(
        formatMaskedLink('Click [now]', 'www.sanad.app'),
        '[Click (now)](https://www.sanad.app)',
      );
    });

    test('parses Arabic masked link and preserves surrounding text', () {
      final segs = parseLinkSegments(
        'احجز جلستك الآن عبر [اضغط هنا](https://sanad.app/book) واستفد من العرض.',
      );
      expect(segs.length, 3);
      expect(segs[0].text, 'احجز جلستك الآن عبر ');
      expect(segs[0].isLink, isFalse);
      expect(segs[1].text, 'اضغط هنا');
      expect(segs[1].url, 'https://sanad.app/book');
      expect(segs[1].isLink, isTrue);
      expect(segs[2].text, ' واستفد من العرض.');
      expect(segs[2].isLink, isFalse);
    });

    test('parses bare URLs and strips trailing punctuation', () {
      final segs = parseLinkSegments('زوروا موقعنا https://sanad.app/home.');
      expect(segs.length, 3);
      expect(segs[1].text, 'https://sanad.app/home');
      expect(segs[1].url, 'https://sanad.app/home');
      expect(segs[2].text, '.');
    });

    test('does not linkify unsafe javascript masked link', () {
      final segs = parseLinkSegments('Test [bad](javascript:alert(1)) end');
      expect(segs.any((s) => s.isLink), isFalse);
    });

    test('stripMaskedLinksToLabels renders clean preview text', () {
      expect(
        stripMaskedLinksToLabels(
          'مرحباً! [اضغط هنا للتفاصيل](https://sanad.app/promo)',
        ),
        'مرحباً! اضغط هنا للتفاصيل',
      );
    });
  });
}
