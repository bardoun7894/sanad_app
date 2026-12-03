import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sanad_app/core/l10n/language_provider.dart';
import 'package:sanad_app/features/admin/providers/admin_gamification_provider.dart';
import 'package:sanad_app/features/admin/screens/cms/reels_management_screen.dart';
import 'package:sanad_app/features/admin/widgets/dashboard/gamification_retention_card.dart';
import 'package:sanad_app/features/reels/models/reel_item.dart';
import 'package:sanad_app/features/reels/providers/reels_provider.dart';

void main() {
  group('GamificationOverview.fromMap', () {
    test('parses complete backend overview payload', () {
      final overview = GamificationOverview.fromMap({
        'yearMonth': '2026-12',
        'todayKey': '2026-12-03',
        'coins': {
          'totalGoldCoins': 420,
          'monthGoldCoins': 185,
          'activeCoinHolders': 14,
          'topHolders': [
            {
              'uid': 'u1',
              'name': 'Sara Ali',
              'goldCoins': 95,
              'currentStreak': 7,
              'monthCompleted': 12,
              'equippedBadgeTier': 'silver',
            },
          ],
        },
        'challenges': {
          'startedToday': 18,
          'completedToday': 11,
          'monthCompletions': 140,
          'monthActiveParticipants': 29,
          'activeStreaks': 15,
        },
        'badges': {'gold': 2, 'silver': 5, 'bronze': 9, 'total': 16},
        'reels': {
          'total': 6,
          'published': 5,
          'totalViews': 840,
          'totalLikes': 122,
        },
        'community': {
          'officialPostsCount': 4,
          'communityPostsCount': 27,
        },
        'retention': {
          'totalUsers': 40,
          'pushOptInCount': 28,
          'pushOptInRate': 70,
          'dailyRemindersOptInCount': 20,
          'dailyRemindersOptInRate': 50,
          'morningAnchorsSentToday': 19,
          'comebackD7Sent': 3,
          'comebackD14Sent': 1,
        },
      });

      expect(overview.yearMonth, '2026-12');
      expect(overview.todayKey, '2026-12-03');
      expect(overview.totalGoldCoins, 420);
      expect(overview.monthGoldCoins, 185);
      expect(overview.activeCoinHolders, 14);
      expect(overview.topHolders, hasLength(1));
      expect(overview.topHolders.first.name, 'Sara Ali');
      expect(overview.topHolders.first.goldCoins, 95);
      expect(overview.topHolders.first.equippedBadgeTier, 'silver');
      expect(overview.startedToday, 18);
      expect(overview.completedToday, 11);
      expect(overview.monthCompletions, 140);
      expect(overview.activeStreaks, 15);
      expect(overview.goldBadges, 2);
      expect(overview.silverBadges, 5);
      expect(overview.bronzeBadges, 9);
      expect(overview.totalBadges, 16);
      expect(overview.totalReels, 6);
      expect(overview.publishedReels, 5);
      expect(overview.totalReelViews, 840);
      expect(overview.totalReelLikes, 122);
      expect(overview.officialPostsCount, 4);
      expect(overview.communityPostsCount, 27);
      expect(overview.retention.totalUsers, 40);
      expect(overview.retention.pushOptInRate, 70);
      expect(overview.retention.dailyRemindersOptInRate, 50);
      expect(overview.retention.morningAnchorsSentToday, 19);
      expect(overview.retention.comebackD7Sent, 3);
      expect(overview.retention.comebackD14Sent, 1);
    });

    test('handles empty map with safe zero defaults', () {
      final overview = GamificationOverview.fromMap(const {});
      expect(overview.totalGoldCoins, 0);
      expect(overview.topHolders, isEmpty);
      expect(overview.retention.pushOptInRate, 0);
      expect(overview.totalBadges, 0);
    });
  });

  group('GamificationRetentionCard widget', () {
    testWidgets('renders live metrics, retention stats, and top holders', (
      tester,
    ) async {
      const sample = GamificationOverview(
        yearMonth: '2026-12',
        todayKey: '2026-12-03',
        totalGoldCoins: 350,
        monthGoldCoins: 120,
        activeCoinHolders: 12,
        topHolders: [
          CoinHolderSummary(
            uid: 'u1',
            name: 'Nadia Hassan',
            goldCoins: 80,
            currentStreak: 5,
            monthCompleted: 10,
            equippedBadgeTier: 'bronze',
          ),
        ],
        startedToday: 9,
        completedToday: 6,
        monthCompletions: 88,
        monthActiveParticipants: 22,
        activeStreaks: 11,
        goldBadges: 1,
        silverBadges: 3,
        bronzeBadges: 4,
        totalBadges: 8,
        totalReels: 4,
        publishedReels: 3,
        totalReelViews: 510,
        totalReelLikes: 75,
        officialPostsCount: 3,
        communityPostsCount: 18,
        retention: RetentionHealthStats(
          totalUsers: 25,
          pushOptInCount: 18,
          pushOptInRate: 72,
          dailyRemindersOptInCount: 14,
          dailyRemindersOptInRate: 56,
          morningAnchorsSentToday: 12,
          comebackD7Sent: 2,
          comebackD14Sent: 1,
        ),
      );

      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            languageProvider.overrideWith(
              (_) => LanguageNotifier(initial: AppLanguage.english),
            ),
            adminGamificationOverviewProvider.overrideWith((_) async => sample),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(child: GamificationRetentionCard()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('Challenges, Gold Coins & Retention Health'),
        findsOneWidget,
      );
      expect(find.text('350'), findsOneWidget);
      expect(find.textContaining('Nadia Hassan'), findsOneWidget);
      expect(find.textContaining('72%'), findsOneWidget);
    });
  });

  group('ReelsManagementScreen widget', () {
    final sampleReels = [
      ReelItem(
        id: 'r1',
        title: 'تنفس هادئ',
        titleEn: 'Calm Breathing',
        caption: '',
        captionEn: '',
        category: 'العافية النفسية',
        categoryEn: 'Mental Wellness',
        videoUrl: 'https://youtube.com/shorts/dQw4w9WgXcQ',
        sourceType: ReelSourceType.youtubeShort,
        thumbnailUrl: '',
        durationSeconds: 30,
        order: 1,
        isPublished: true,
        viewsCount: 250,
        likesCount: 40,
        createdAt: DateTime(2026, 12, 1),
      ),
      ReelItem(
        id: 'r2',
        title: 'تأمل مسائي',
        titleEn: 'Evening Reset',
        caption: '',
        captionEn: '',
        category: 'العافية النفسية',
        categoryEn: 'Mental Wellness',
        videoUrl: 'https://youtube.com/shorts/abcdefghijk',
        sourceType: ReelSourceType.youtubeShort,
        thumbnailUrl: '',
        durationSeconds: 45,
        order: 2,
        isPublished: false,
        viewsCount: 100,
        likesCount: 15,
        createdAt: DateTime(2026, 12, 2),
      ),
    ];

    testWidgets(
      'shows KPI strip, defaults new reel to YouTube Shorts, and validates URL',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1280, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              languageProvider.overrideWith(
                (_) => LanguageNotifier(initial: AppLanguage.english),
              ),
              adminReelsProvider.overrideWith((_) => Stream.value(sampleReels)),
            ],
            child: const MaterialApp(home: ReelsManagementScreen()),
          ),
        );
        await tester.pumpAndSettle();

        // KPI summary strip totals: 2 reels, 1 published, 350 views, 55 likes
        expect(find.text('Total Reels'), findsOneWidget);
        expect(find.text('2'), findsOneWidget);
        expect(find.text('1'), findsOneWidget);
        expect(find.text('350'), findsOneWidget);
        expect(find.text('55'), findsOneWidget);

        // Open Add Reel dialog
        await tester.tap(find.text('Add Reel'));
        await tester.pumpAndSettle();

        expect(find.text('YouTube Shorts URL (Recommended)'), findsOneWidget);

        // Enter invalid URL and try saving -> validation error appears
        await tester.enterText(
          find.widgetWithText(TextField, 'Title (Arabic)'),
          'ريل تجريبي',
        );
        await tester.enterText(
          find.widgetWithText(TextField, 'YouTube Shorts URL'),
          'https://example.com/not-youtube',
        );
        await tester.pump();
        expect(find.text('Unrecognized YouTube Shorts URL'), findsOneWidget);

        await tester.tap(find.text('Save'));
        await tester.pump();
        expect(
          find.text('Please paste a valid YouTube Shorts or YouTube URL.'),
          findsOneWidget,
        );

        // Enter valid YouTube Shorts URL -> shows green banner + extracted ID
        await tester.enterText(
          find.widgetWithText(TextField, 'YouTube Shorts URL'),
          'https://www.youtube.com/shorts/dQw4w9WgXcQ',
        );
        await tester.pump();
        expect(find.text('Valid YouTube Short'), findsOneWidget);
        expect(find.text('ID: dQw4w9WgXcQ'), findsOneWidget);
      },
    );

    testWidgets('shows delete confirmation dialog before deleting a reel', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            languageProvider.overrideWith(
              (_) => LanguageNotifier(initial: AppLanguage.english),
            ),
            adminReelsProvider.overrideWith((_) => Stream.value(sampleReels)),
          ],
          child: const MaterialApp(home: ReelsManagementScreen()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.delete_outline_rounded).first);
      await tester.pumpAndSettle();

      expect(find.text('Delete Reel'), findsOneWidget);
      expect(
        find.text('Are you sure you want to delete "تنفس هادئ"?'),
        findsOneWidget,
      );

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Delete Reel'), findsNothing);
    });
  });
}
