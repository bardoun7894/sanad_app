import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sanad_app/core/services/user_journey_tracker.dart';
import 'package:sanad_app/features/admin/providers/user_journey_provider.dart';
import 'package:sanad_app/features/admin/utils/user_journey_export.dart';
import 'package:sanad_app/features/admin/utils/xlsx_builder.dart';

void main() {
  group('XlsxBuilder', () {
    test('builds valid multi-sheet OOXML .xlsx archive with Arabic UTF-8 & RTL', () {
      final bytes = XlsxBuilder.buildWorkbook([
        const XlsxSheet(
          name: 'الأقسام والوقت المنقضي',
          rightToLeft: true,
          rows: [
            ['القسم', 'المستخدمون', 'ملاحظات'],
            ['تسجيل المشاعر', 42, 'أعلى تفاعل <2026> & "سند"'],
          ],
        ),
        const XlsxSheet(
          name: 'Peak Hours [24/7]:*?',
          rightToLeft: false,
          rows: [
            ['Hour', 'Count'],
            ['21:00', 18],
          ],
        ),
      ]);

      // Valid ZIP header (PK\x03\x04)
      expect(bytes.length, greaterThan(200));
      expect(bytes[0], 0x50);
      expect(bytes[1], 0x4B);

      final archive = ZipDecoder().decodeBytes(bytes);
      final names = archive.files.map((f) => f.name).toSet();
      expect(names, contains('[Content_Types].xml'));
      expect(names, contains('xl/workbook.xml'));
      expect(names, contains('xl/styles.xml'));
      expect(names, contains('xl/worksheets/sheet1.xml'));
      expect(names, contains('xl/worksheets/sheet2.xml'));

      final sheet1Xml = utf8.decode(
        archive.findFile('xl/worksheets/sheet1.xml')!.content as List<int>,
      );
      expect(sheet1Xml, contains('rightToLeft="1"'));
      expect(sheet1Xml, contains('تسجيل المشاعر'));
      expect(sheet1Xml, contains('<v>42</v>'));
      expect(sheet1Xml, contains('&lt;2026&gt; &amp; &quot;سند&quot;'));

      final workbookXml = utf8.decode(
        archive.findFile('xl/workbook.xml')!.content as List<int>,
      );
      expect(workbookXml, contains('الأقسام والوقت المنقضي'));
      // Illegal Excel chars stripped from second sheet name
      expect(workbookXml, isNot(contains('[24/7]:*?')));
    });

    test('sanitizes and deduplicates overly long sheet names', () {
      final sanitized = XlsxBuilder.sanitizeSheetName(
        'A very long worksheet name that definitely exceeds thirty one characters',
      );
      expect(sanitized.length, lessThanOrEqualTo(31));

      final bytes = XlsxBuilder.buildWorkbook([
        const XlsxSheet(name: 'Data', rows: [['A']]),
        const XlsxSheet(name: 'Data', rows: [['B']]),
      ]);
      final archive = ZipDecoder().decodeBytes(bytes);
      final workbookXml = utf8.decode(
        archive.findFile('xl/workbook.xml')!.content as List<int>,
      );
      expect(workbookXml, contains('name="Data"'));
      expect(workbookXml, contains('name="Data 2"'));
    });
  });

  group('mapRouteToJourneySection', () {
    test('maps end-user routes and excludes admin/auth/system routes', () {
      expect(mapRouteToJourneySection('/'), 'home');
      expect(mapRouteToJourneySection('/mood-tracker'), 'mood');
      expect(mapRouteToJourneySection('/community'), 'community');
      expect(mapRouteToJourneySection('/reels'), 'reels');
      expect(mapRouteToJourneySection('/chat'), 'aiChat');
      expect(mapRouteToJourneySection('/chat/support'), 'support');
      expect(mapRouteToJourneySection('/chat/therapist/abc'), 'therapistChat');
      expect(mapRouteToJourneySection('/bookings'), 'bookings');
      expect(mapRouteToJourneySection('/subscription'), 'subscription');
      expect(mapRouteToJourneySection('/admin/user-journey'), isNull);
      expect(mapRouteToJourneySection('/auth/login'), isNull);
      expect(mapRouteToJourneySection('/splash'), isNull);
    });
  });

  group('JourneyNavigationFlow', () {
    test('parses navigationFlow payload and builds navigationPathsSheet', () {
      final insights = UserJourneyInsights.fromMap({
        'windowDays': 30,
        'navigationFlow': {
          'sessionStats': {
            'totalSessions': 12,
            'avgSessionDurationSeconds': 185,
            'avgScreensPerSession': 3.4,
          },
          'firstAfterEntry': [
            {
              'section': 'mood',
              'labelAr': 'تسجيل المشاعر',
              'labelEn': 'Mood check-in',
              'sessions': 7,
              'uniqueUsers': 5,
              'sharePct': 58.3,
            },
          ],
          'transitions': [
            {
              'from': 'home',
              'to': 'mood',
              'fromAr': 'الرئيسية',
              'fromEn': 'Home',
              'toAr': 'المزاج',
              'toEn': 'Mood',
              'count': 7,
              'uniqueUsers': 5,
              'pctFromSource': 70.0,
            },
          ],
          'commonPaths': [
            {
              'steps': ['home', 'mood', 'therapists'],
              'stepsAr': ['الرئيسية', 'المزاج', 'المعالجين'],
              'stepsEn': ['Home', 'Mood', 'Therapists'],
              'sessions': 5,
              'uniqueUsers': 4,
              'avgDurationSeconds': 210,
            },
          ],
        },
      });

      expect(insights.navigationFlow.sessionStats.totalSessions, 12);
      expect(insights.navigationFlow.firstAfterEntry.first.section, 'mood');
      expect(insights.navigationFlow.transitions.first.pctFromSource, 70.0);
      expect(insights.navigationFlow.commonPaths.first.steps.length, 3);

      final sheet = UserJourneyExcelExporter.navigationPathsSheet(
        insights,
        isAr: true,
      );
      expect(sheet.name, 'مسارات التنقل والجلسات');
      final bytes = XlsxBuilder.buildWorkbook([sheet]);
      expect(bytes.length, greaterThan(200));
    });
  });
}
