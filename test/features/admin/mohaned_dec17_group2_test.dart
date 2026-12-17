import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sanad_app/core/l10n/language_provider.dart';
import 'package:sanad_app/core/providers/system_settings_provider.dart';
import 'package:sanad_app/features/admin/models/cms_models.dart';
import 'package:sanad_app/features/admin/providers/admin_booking_provider.dart';
import 'package:sanad_app/features/admin/providers/admin_content_provider.dart';
import 'package:sanad_app/features/admin/providers/content_conversion_analytics_provider.dart';
import 'package:sanad_app/features/admin/providers/user_journey_provider.dart';
import 'package:sanad_app/features/admin/screens/ai_analytics_screen.dart';
import 'package:sanad_app/features/admin/screens/bookings_list_screen.dart';
import 'package:sanad_app/features/admin/screens/cms/quotes_management_screen.dart';
import 'package:sanad_app/features/admin/screens/user_journey_screen.dart';
import 'package:sanad_app/features/admin/widgets/content_conversion_analytics_card.dart';
import 'package:sanad_app/features/therapist_portal/models/therapist_booking.dart';
import 'package:sanad_app/features/therapists/models/therapist.dart';

class _FixedArabicLanguageNotifier extends LanguageNotifier {
  _FixedArabicLanguageNotifier() : super() {
    state = LanguageState.arabic();
  }
}

class _FixedSystemSettingsNotifier
    extends StateNotifier<AsyncValue<SystemSettings>>
    implements SystemSettingsNotifier {
  _FixedSystemSettingsNotifier()
      : super(const AsyncValue.data(SystemSettings()));

  @override
  Future<void> updateSetting(String key, dynamic value) async {}
}

Widget _wrapRtlArabic(
  Widget child, {
  Key? scopeKey,
  List<Override> overrides = const [],
}) {
  return ProviderScope(
    key: scopeKey,
    overrides: [
      languageProvider.overrideWith((_) => _FixedArabicLanguageNotifier()),
      systemSettingsProvider.overrideWith(
        (_) => _FixedSystemSettingsNotifier(),
      ),
      ...overrides,
    ],
    child: MaterialApp(
      locale: const Locale('ar'),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(body: child),
      ),
    ),
  );
}

TherapistBooking _makeBooking({
  required String id,
  required String clientName,
  required BookingStatus status,
  required DateTime scheduledTime,
  SessionType sessionType = SessionType.audio,
}) {
  return TherapistBooking(
    id: id,
    therapistId: 'th-1',
    clientId: 'client-$id',
    clientName: clientName,
    scheduledTime: scheduledTime,
    durationMinutes: 60,
    sessionType: sessionType,
    status: status,
    amount: 50,
    currency: 'USD',
    createdAt: scheduledTime.subtract(const Duration(days: 1)),
  );
}

void main() {
  group('UF1–UF3 — Real Content Analytics (#6) & Zero Synthetic 3.0 Scores', () {
    test(
      'UF1 & UF2: 7-day attribution includes day<=7, excludes day 8, and never fabricates 3.0',
      () {
        final t0 = DateTime.utc(2026, 12, 1, 10, 0);
        final metrics = computeContentConversionMetrics(
          contentDocs: [
            {
              'id': 'art-1',
              'title': 'إدارة القلق اليومي',
              'type': 'article',
              'category': 'القلق',
              'is_published': true,
            },
            {
              'id': 'art-unrated',
              'title': 'مقال بلا مشاهدات أو تقييم',
              'type': 'article',
              'category': 'عام',
              'is_published': true,
            },
          ],
          engagementEvents: [
            {
              'uid': 'u1',
              'content_id': 'art-1',
              'event_type': 'view',
              'created_at': Timestamp.fromDate(t0),
            },
            {
              'uid': 'u1',
              'content_id': 'art-1',
              'event_type': 'complete',
              'created_at': Timestamp.fromDate(
                t0.add(const Duration(minutes: 5)),
              ),
            },
            {
              'uid': 'u2',
              'content_id': 'art-1',
              'event_type': 'view',
              'created_at': Timestamp.fromDate(t0),
            },
          ],
          payments: [
            {
              'user_id': 'u1',
              'status': 'paid',
              'created_at': Timestamp.fromDate(t0.add(const Duration(days: 3))),
            },
            {
              'user_id': 'u2',
              'status': 'paid',
              // Day 8 -> MUST NOT be attributed
              'created_at': Timestamp.fromDate(t0.add(const Duration(days: 8))),
            },
          ],
          bookings: [
            {
              'client_id': 'u1',
              'status': 'confirmed',
              'created_at': Timestamp.fromDate(t0.add(const Duration(days: 6))),
            },
            {
              'client_id': 'u2',
              'status': 'confirmed',
              // Day 8 -> MUST NOT be attributed
              'created_at': Timestamp.fromDate(t0.add(const Duration(days: 8))),
            },
          ],
        );

        final art1 = metrics.firstWhere((m) => m.contentId == 'art-1');
        final unrated = metrics.firstWhere((m) => m.contentId == 'art-unrated');

        expect(art1.views, 2);
        expect(art1.uniqueViewers, 2);
        expect(art1.completions, 1);
        expect(art1.completionRate, 50.0);
        expect(art1.subscriptionConversions, 1);
        expect(art1.bookingConversions, 1);
        expect(art1.ratingScore, isNull);

        expect(unrated.views, 0);
        expect(unrated.completions, 0);
        expect(unrated.ratingScore, isNull);
        expect(unrated.ratingCount, 0);

        final state = ContentConversionAnalyticsState(metrics: metrics);
        expect(state.averageRatingScore, isNull);
      },
    );

    testWidgets(
      'UF1 & UF3: card displays غير متاح بعد for unrated items, never 3.0 تقديرية, and averages only rated items',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final seeded = ContentConversionAnalyticsState(
          isLoading: false,
          hasLiveTelemetry: false,
          generatedAt: DateTime.now().subtract(const Duration(minutes: 4)),
          cached: true,
          metrics: const [
            ContentConversionMetric(
              contentId: 'c1',
              title: 'تمرين التنفس العميق',
              type: 'exercise',
              category: 'الاسترخاء',
              isPublished: true,
              views: 0,
              uniqueViewers: 0,
              completions: 0,
              subscriptionConversions: 0,
              bookingConversions: 0,
              ratingScore: null,
              ratingCount: 0,
              isRatingExplicit: false,
            ),
            ContentConversionMetric(
              contentId: 'c2',
              title: 'دليل التعامل مع التوتر',
              type: 'article',
              category: 'التوتر',
              isPublished: true,
              views: 20,
              uniqueViewers: 16,
              completions: 12,
              subscriptionConversions: 4,
              bookingConversions: 2,
              ratingScore: 4.5,
              ratingCount: 1,
              isRatingExplicit: true,
            ),
          ],
        );

        expect(seeded.averageRatingScore, 4.5);

        await tester.pumpWidget(
          _wrapRtlArabic(
            const SingleChildScrollView(
              child: ContentConversionAnalyticsCard(),
            ),
            overrides: [
              contentConversionAnalyticsProvider.overrideWith(
                (_) => ContentConversionAnalyticsNotifier.seeded(seeded),
              ),
            ],
          ),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('غير متاح بعد'), findsWidgets);
        expect(find.textContaining('3.0'), findsNothing);
        expect(find.textContaining('تقديرية'), findsNothing);
        expect(find.textContaining('★'), findsNothing);
        expect(find.textContaining('v1.2.2+'), findsOneWidget);
        expect(find.textContaining('4.5'), findsWidgets);
      },
    );
  });

  group('UF4 — AI Analytics (#7a) Fast 50-User Page, Empty & Error States', () {
    testWidgets(
      'requests pageSize=50, handles hasPatterns=false, loadMore, error+retry, and empty state',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final capturedPayloads = <Map<String, dynamic>>[];

        await tester.pumpWidget(
          _wrapRtlArabic(
            AiAnalyticsScreen(
              fetcher: (payload) async {
                capturedPayloads.add(Map<String, dynamic>.from(payload));
                if (payload['cursor'] == 'u-1') {
                  return {
                    'users': [
                      {
                        'userId': 'u-2',
                        'name': 'سارة علي',
                        'email': 'sara@sanad.app',
                        'dominantMood': null,
                        'trend': null,
                        'riskLevel': null,
                        'hasPatterns': false,
                        'totalMoodEntries': 0,
                      },
                    ],
                    'nextCursor': null,
                    'summary': {
                      'total': 1,
                      'byRisk': {
                        'low': 0,
                        'moderate': 0,
                        'high': 0,
                        'critical': 0,
                      },
                      'activeLoggers7d': 0,
                    },
                    'generatedAt': DateTime.now().toIso8601String(),
                    'cached': false,
                  };
                }
                return {
                  'users': [
                    {
                      'userId': 'u-1',
                      'name': 'أحمد محمود',
                      'email': 'ahmed@sanad.app',
                      'dominantMood': 'anxious',
                      'trend': 'declining',
                      'riskLevel': 'high',
                      'hasPatterns': true,
                      'totalMoodEntries': 12,
                      'lastMoodAt': DateTime.now().toIso8601String(),
                    },
                  ],
                  'nextCursor': 'u-1',
                  'summary': {
                    'total': 1,
                    'byRisk': {
                      'low': 0,
                      'moderate': 0,
                      'high': 1,
                      'critical': 0,
                    },
                    'activeLoggers7d': 1,
                  },
                  'generatedAt': DateTime.now().toIso8601String(),
                  'cached': true,
                };
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(capturedPayloads.first['pageSize'], 50);
        expect(find.text('أحمد محمود'), findsOneWidget);
        expect(find.text('محفوظة مؤقتاً'), findsOneWidget);

        // Empty state test
        await tester.pumpWidget(
          _wrapRtlArabic(
            AiAnalyticsScreen(
              key: const ValueKey('empty-ai'),
              fetcher: (_) async => {
                'users': <Map<String, dynamic>>[],
                'nextCursor': null,
                'summary': {
                  'total': 0,
                  'byRisk': {
                    'low': 0,
                    'moderate': 0,
                    'high': 0,
                    'critical': 0,
                  },
                  'activeLoggers7d': 0,
                },
                'generatedAt': DateTime.now().toIso8601String(),
                'cached': false,
              },
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.text('لا توجد بيانات تحليلات ذكاء اصطناعي بعد'),
          findsOneWidget,
        );

        // Error + retry state test
        var attempts = 0;
        await tester.pumpWidget(
          _wrapRtlArabic(
            AiAnalyticsScreen(
              key: const ValueKey('error-ai'),
              fetcher: (_) async {
                attempts++;
                if (attempts == 1) {
                  throw Exception('Simulated timeout');
                }
                return {
                  'users': [
                    {
                      'userId': 'u-ok',
                      'name': 'خالد السالم',
                      'email': 'khaled@sanad.app',
                      'hasPatterns': false,
                      'totalMoodEntries': 2,
                    },
                  ],
                  'nextCursor': null,
                  'summary': {
                    'total': 1,
                    'byRisk': {
                      'low': 0,
                      'moderate': 0,
                      'high': 0,
                      'critical': 0,
                    },
                    'activeLoggers7d': 0,
                  },
                  'generatedAt': DateTime.now().toIso8601String(),
                  'cached': false,
                };
              },
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('تعذر تحميل تحليلات الذكاء الاصطناعي'), findsOneWidget);

        await tester.tap(find.text('إعادة المحاولة'));
        await tester.pumpAndSettle();
        expect(find.text('خالد السالم'), findsOneWidget);
        expect(find.text('بانتظار التحليل'), findsOneWidget);
      },
    );
  });

  group('UF5 — Daily Quotes (#7b) Auto-Load, scheduled_date, Empty & Error', () {
    testWidgets(
      'auto-loads quotes in initState including scheduled_date-only docs',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final fakeDb = FakeFirebaseFirestore();
        await fakeDb.collection('daily_quotes').doc('q-publish').set({
          'text': 'تنفّس بعمق، فكل يوم فرصة جديدة للسلام.',
          'author': 'فريق سند',
          'publish_date': Timestamp.fromDate(DateTime(2026, 12, 16)),
          'is_active': true,
        });
        await fakeDb.collection('daily_quotes').doc('q-scheduled').set({
          'text': 'خطوة صغيرة اليوم تصنع فرقاً كبيراً غداً.',
          'author': 'سند ثيرابي',
          'scheduled_date': '2026-12-17',
          'is_active': true,
        });

        await tester.pumpWidget(
          _wrapRtlArabic(
            const QuotesManagementScreen(),
            overrides: [
              adminContentProvider.overrideWith(
                (_) => AdminContentNotifier(firestore: fakeDb),
              ),
            ],
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.textContaining('خطوة صغيرة اليوم تصنع فرقاً كبيراً غداً.'),
          findsOneWidget,
        );
        expect(
          find.textContaining('تنفّس بعمق، فكل يوم فرصة جديدة للسلام.'),
          findsOneWidget,
        );
      },
    );

    testWidgets('renders explicit empty state and Arabic error + Retry', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      // Empty
      await tester.pumpWidget(
        _wrapRtlArabic(
          const QuotesManagementScreen(key: ValueKey('quotes-empty')),
          scopeKey: const ValueKey('scope-quotes-empty'),
          overrides: [
            adminContentProvider.overrideWith(
              (_) => AdminContentNotifier.seeded(
                const AdminContentState(isLoading: false, quotes: []),
              ),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('لا توجد اقتباسات يومية حالياً'), findsOneWidget);

      // Error
      await tester.pumpWidget(
        _wrapRtlArabic(
          const QuotesManagementScreen(key: ValueKey('quotes-error')),
          scopeKey: const ValueKey('scope-quotes-error'),
          overrides: [
            adminContentProvider.overrideWith(
              (_) => AdminContentNotifier.seeded(
                const AdminContentState(
                  isLoading: false,
                  error: 'network-timeout',
                  quotes: [],
                ),
              ),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('تعذر تحميل الاقتباسات'), findsOneWidget);
      expect(find.text('إعادة المحاولة'), findsOneWidget);
    });

    test('DailyQuote.fromFirestore parses scheduled_date and missing dates safely', () async {
      final fakeDb = FakeFirebaseFirestore();
      await fakeDb.collection('daily_quotes').doc('q1').set({
        'text': 'اقتباس مجدول',
        'author': 'سند',
        'scheduled_date': '2026-12-20',
      });
      await fakeDb.collection('daily_quotes').doc('q2').set({
        'text': 'اقتباس بدون تاريخ',
        'author': 'سند',
      });
      final snap1 = await fakeDb.collection('daily_quotes').doc('q1').get();
      final snap2 = await fakeDb.collection('daily_quotes').doc('q2').get();

      final q1 = DailyQuote.fromFirestore(snap1);
      final q2 = DailyQuote.fromFirestore(snap2);

      expect(q1.publishDate, DateTime(2026, 12, 20));
      expect(q2.text, 'اقتباس بدون تاريخ');
      expect(q2.publishDate, isNull);
    });
  });

  group('UF6 — Bookings List (#7c) Zero Silent Drops Across All 7 Statuses', () {
    testWidgets(
      'Tab 0 renders all 8 bookings (every BookingStatus + past confirmed) and filter reset restores all rows',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 1000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final now = DateTime.now();
        final allEight = [
          _makeBooking(
            id: 'b1',
            clientName: 'عميل انتظار دفع',
            status: BookingStatus.awaitingPayment,
            scheduledTime: now.add(const Duration(hours: 2)),
          ),
          _makeBooking(
            id: 'b2',
            clientName: 'عميل قيد الانتظار',
            status: BookingStatus.pending,
            scheduledTime: now.add(const Duration(hours: 3)),
          ),
          _makeBooking(
            id: 'b3',
            clientName: 'عميل مؤكد قادم',
            status: BookingStatus.confirmed,
            scheduledTime: now.add(const Duration(days: 1)),
          ),
          _makeBooking(
            id: 'b4',
            clientName: 'عميل مؤكد سابق',
            status: BookingStatus.confirmed,
            scheduledTime: now.subtract(const Duration(hours: 4)),
          ),
          _makeBooking(
            id: 'b5',
            clientName: 'عميل مكتمل',
            status: BookingStatus.completed,
            scheduledTime: now.subtract(const Duration(days: 2)),
          ),
          _makeBooking(
            id: 'b6',
            clientName: 'عميل ملغي',
            status: BookingStatus.cancelled,
            scheduledTime: now.subtract(const Duration(days: 3)),
          ),
          _makeBooking(
            id: 'b7',
            clientName: 'عميل مرفوض',
            status: BookingStatus.rejected,
            scheduledTime: now.subtract(const Duration(days: 4)),
          ),
          _makeBooking(
            id: 'b8',
            clientName: 'عميل لم يحضر',
            status: BookingStatus.noShow,
            scheduledTime: now.subtract(const Duration(days: 5)),
          ),
        ];

        final bookingState = AdminBookingState(
          isLoading: false,
          bookings: allEight,
          totalCount: 8,
          hasMore: false,
        );

        // Mathematical consistency across non-lossy buckets
        expect(bookingState.allBookings.length, 8);
        expect(
          bookingState.upcomingBookings.length +
              bookingState.completedBookings.length +
              bookingState.cancelledBookings.length,
          8,
        );

        await tester.pumpWidget(
          _wrapRtlArabic(
            const BookingsListScreen(),
            overrides: [
              adminBookingProvider.overrideWith(
                (_) => AdminBookingNotifier.seeded(bookingState),
              ),
            ],
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('8 إجمالي'), findsOneWidget);
        for (final b in allEight) {
          expect(find.text(b.clientName), findsOneWidget);
        }

        // Non-matching search shows filtered empty state + reset button
        await tester.enterText(find.byType(TextField), 'اسم-غير-موجود-999');
        await tester.pumpAndSettle();
        expect(find.text('لا توجد مواعيد مطابقة للفلاتر'), findsOneWidget);

        await tester.tap(find.text('إعادة ضبط الفلاتر').last);
        await tester.pumpAndSettle();
        expect(find.text('عميل انتظار دفع'), findsOneWidget);
        expect(find.text('عميل مؤكد سابق'), findsOneWidget);
      },
    );
  });

  group('UF7 — User Journey (#7d) Cache Freshness, Force Refresh & Empty State', () {
    test('formatJourneyCacheFreshness formats recent, minutes, and hours in AR/EN', () {
      final now = DateTime.utc(2026, 12, 17, 14, 30);
      expect(
        formatJourneyCacheFreshness(
          DateTime.utc(2026, 12, 17, 14, 29, 40).toIso8601String(),
          isAr: true,
          now: now,
        ),
        'آخر تحديث: الآن',
      );
      expect(
        formatJourneyCacheFreshness(
          DateTime.utc(2026, 12, 17, 14, 22).toIso8601String(),
          isAr: true,
          now: now,
        ),
        'آخر تحديث: قبل 8 دقيقة',
      );
      expect(
        formatJourneyCacheFreshness(
          DateTime.utc(2026, 12, 17, 12, 30).toIso8601String(),
          isAr: false,
          now: now,
        ),
        'Updated 2h ago',
      );
    });

    testWidgets(
      'displays cache freshness pill, passes forceRefresh=true on تحديث الآن, and handles empty window',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final calls = <(int, bool)>[];

        await tester.pumpWidget(
          _wrapRtlArabic(
            const UserJourneyScreen(),
            overrides: [
              userJourneyFetcherProvider.overrideWithValue((
                windowDays,
                forceRefresh,
              ) async {
                calls.add((windowDays, forceRefresh));
                if (forceRefresh) {
                  return {
                    'generatedAt': DateTime.now().toUtc().toIso8601String(),
                    'cached': false,
                    'windowDays': windowDays,
                    'timezone': 'Asia/Riyadh',
                    'totals': {
                      'users': 0,
                      'active1d': 0,
                      'active7d': 0,
                      'active30d': 0,
                      'newUsers': 0,
                    },
                    'engagementSummary': {
                      'totalTrackedSeconds': 0,
                      'totalTrackedMinutes': 0,
                      'totalVisits': 0,
                      'trackedUsers': 0,
                      'avgSecondsPerActiveUser': 0,
                      'hasScreenTelemetry': false,
                    },
                  };
                }
                return {
                  'generatedAt': DateTime.now()
                      .toUtc()
                      .subtract(const Duration(minutes: 6))
                      .toIso8601String(),
                  'cached': true,
                  'windowDays': windowDays,
                  'timezone': 'Asia/Riyadh',
                  'totals': {
                    'users': 120,
                    'active1d': 25,
                    'active7d': 70,
                    'active30d': 105,
                    'newUsers': 18,
                  },
                  'engagementSummary': {
                    'totalTrackedSeconds': 36000,
                    'totalTrackedMinutes': 600,
                    'totalVisits': 420,
                    'trackedUsers': 95,
                    'avgSecondsPerActiveUser': 378,
                    'topTimeSectionKey': 'content',
                    'topTimeSectionAr': 'المحتوى',
                    'topTimeSectionEn': 'Content',
                    'hasScreenTelemetry': true,
                  },
                  'sections': [
                    {
                      'key': 'content',
                      'labelAr': 'المحتوى',
                      'labelEn': 'Content',
                      'events': 210,
                      'uniqueUsers': 80,
                      'eventsAllTime': 500,
                      'uniqueUsersAllTime': 110,
                      'visits': 210,
                      'totalDurationSeconds': 18000,
                      'avgDurationSeconds': 85,
                    },
                  ],
                };
              }),
            ],
          ),
        );
        await tester.pumpAndSettle();

        expect(calls, [(30, false)]);
        expect(find.textContaining('آخر تحديث: قبل 6 دقيقة'), findsOneWidget);
        expect(find.textContaining('محفوظة'), findsOneWidget);

        // Tap "تحديث الآن" -> calls with forceRefresh: true and returns empty dataset
        await tester.tap(find.text('تحديث الآن'));
        await tester.pumpAndSettle();

        expect(calls, [(30, false), (30, true)]);
        expect(find.text('لا توجد بيانات في هذه الفترة'), findsOneWidget);
      },
    );
  });
}
