import 'package:flutter_test/flutter_test.dart';
import 'package:sanad_app/features/admin/providers/admin_analytics_provider.dart';
import 'package:sanad_app/features/admin/screens/analytics_screen.dart';

void main() {
  group('Admin Analytics export builders', () {
    const populatedState = AdminAnalyticsState(
      averageRating: 4.85,
      totalReviews: 142,
      responseSpeed: '12m',
      noShowRate: 4.5,
      sessionTypeDistribution: {'Video': 80, 'Audio, Quick': 20},
      sessionVolume: [
        {'day': 'Mon', 'count': 18},
        {'label': 'Tue', 'sessions': 24},
      ],
      revenue: [
        {'month': 'Nov', 'amount': 4200},
        {'label': 'Dec', 'revenue': 5100},
      ],
      clinicianPerformance: [
        {'name': 'Dr. Layla, MD', 'sessions': 32, 'rating': 4.9},
      ],
    );

    test('buildAnalyticsCsv outputs header, summary KPIs, and escaped rows', () {
      final csv = buildAnalyticsCsv(populatedState);

      expect(csv, contains('Section,Metric,Value'));
      expect(csv, contains('Summary,Average Rating,4.85'));
      expect(csv, contains('Summary,Total Reviews,142'));
      expect(csv, contains('Summary,Response Speed,12m'));
      expect(csv, contains('Summary,No-Show Rate (%),4.5'));
      expect(csv, contains('Session Types,Video,80'));
      expect(csv, contains('Session Types,"Audio, Quick",20'));
      expect(csv, contains('Session Volume,Mon,18'));
      expect(csv, contains('Session Volume,Tue,24'));
      expect(csv, contains('Revenue,Nov,4200'));
      expect(csv, contains('Revenue,Dec,5100'));
      expect(
        csv,
        contains(
          'Clinician Performance,"Dr. Layla, MD",32 sessions / rating 4.9',
        ),
      );
    });

    test('buildAnalyticsMarkdown renders structured sections for PDF export', () {
      final md = buildAnalyticsMarkdown(populatedState);

      expect(md, contains('# Sanad Clinic Analytics Report'));
      expect(md, contains('## Summary KPIs'));
      expect(md, contains('4.85 (142 reviews)'));
      expect(md, contains('12m'));
      expect(md, contains('4.5%'));
      expect(md, contains('## Session Type Distribution'));
      expect(md, contains('- **Video**: 80'));
      expect(md, contains('## Monthly Revenue'));
      expect(md, contains('- **Nov**: 4200'));
      expect(md, contains('## Clinician Performance'));
      expect(md, contains('- **Dr. Layla, MD**: 32 sessions (Rating: 4.9)'));
    });

    test('builders handle empty analytics state cleanly', () {
      const empty = AdminAnalyticsState();

      final csv = buildAnalyticsCsv(empty);
      final md = buildAnalyticsMarkdown(empty);

      expect(csv, contains('Summary,Average Rating,0.00'));
      expect(md, contains('## Summary KPIs'));
      expect(md, isNot(contains('## Monthly Revenue')));
      expect(md, isNot(contains('## Clinician Performance')));
    });
  });
}
