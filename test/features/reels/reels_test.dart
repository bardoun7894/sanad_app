import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sanad_app/core/theme/soft_glass_tokens.dart';
import 'package:sanad_app/features/reels/controllers/reel_player_pool.dart';
import 'package:sanad_app/features/reels/models/reel_item.dart';
import 'package:sanad_app/features/reels/screens/reels_player_screen.dart';
import 'package:sanad_app/features/reels/services/youtube_shorts_feed_service.dart';
import 'package:sanad_app/features/reels/widgets/home_reels_strip.dart';
import 'package:sanad_app/features/reels/widgets/youtube_short_surface.dart';

void main() {
  final sampleReels = [
    ReelItem(
      id: 'reel-1',
      title: 'تمرين تنفس هادئ',
      titleEn: 'Calm Breathing Exercise',
      caption: 'تنفس ببطء لمدة دقيقة',
      captionEn: 'Breathe slowly for one minute',
      videoUrl: 'https://example.com/reel1.mp4',
      durationSeconds: 45,
      createdAt: DateTime(2026, 12, 1),
    ),
    ReelItem(
      id: 'reel-2',
      title: 'تهدئة التوتر السريع',
      titleEn: 'Quick Stress Reset',
      videoUrl: 'https://www.youtube.com/shorts/dQw4w9WgXcQ',
      sourceType: ReelSourceType.youtubeShort,
      durationSeconds: 65,
      createdAt: DateTime(2026, 12, 2),
    ),
  ];

  group('ReelItem Model (Spec 010)', () {
    test('extractYouTubeShortId parses shorts, watch, and youtu.be URLs', () {
      expect(
        ReelItem.extractYouTubeShortId(
          'https://www.youtube.com/shorts/dQw4w9WgXcQ?feature=share',
        ),
        'dQw4w9WgXcQ',
      );
      expect(
        ReelItem.extractYouTubeShortId('https://youtu.be/dQw4w9WgXcQ'),
        'dQw4w9WgXcQ',
      );
      expect(
        ReelItem.extractYouTubeShortId(
          'https://www.youtube.com/watch?v=dQw4w9WgXcQ',
        ),
        'dQw4w9WgXcQ',
      );
      expect(ReelItem.extractYouTubeShortId('not-a-url'), isNull);
    });

    test('formats duration cleanly and computes fallback YouTube thumbnail', () {
      expect(sampleReels[0].formattedDuration, '0:45');
      expect(sampleReels[1].formattedDuration, '1:05');
      expect(
        sampleReels[1].effectiveThumbnailUrl,
        'https://img.youtube.com/vi/dQw4w9WgXcQ/hqdefault.jpg',
      );
    });
  });

  group('ReelWindowTracker 3-Controller Memory Safety (Spec 010)', () {
    test('keeps <= 3 active controllers and disposes out-of-window codecs', () {
      final disposed = <int>[];
      final tracker = ReelWindowTracker<String>(
        create: (i) => 'ctrl-$i',
        dispose: (i, _) => disposed.add(i),
      );

      // Start at index 0 -> active {0, 1}
      tracker.focusIndex(0, totalCount: 10);
      expect(tracker.activeCount, 2);
      expect(tracker.activeIndices.toSet(), {0, 1});

      // Swipe through indices 1..7 and verify activeCount never exceeds 3
      for (int i = 1; i <= 7; i++) {
        tracker.focusIndex(i, totalCount: 10);
        expect(tracker.activeCount, lessThanOrEqualTo(3));
        expect(tracker.activeIndices.toSet(), {i - 1, i, i + 1});
      }

      // Indices 0..5 must all have been disposed
      expect(disposed.toSet(), containsAll([0, 1, 2, 3, 4, 5]));

      tracker.disposeAll();
      expect(tracker.activeCount, 0);
    });
  });

  group('HomeReelsStrip & ReelsEndCard Widgets (Spec 010)', () {
    testWidgets('collapses cleanly when zero reels are published', (
      tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: ThemeData(extensions: [SoftGlassTokens.light]),
            home: const Scaffold(body: HomeReelsStrip(reelsOverride: [])),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('سند ريلز'), findsNothing);
      expect(find.text('Sanad Reels'), findsNothing);
    });

    testWidgets('renders 9:16 cards with duration chips and triggers callback', (
      tester,
    ) async {
      ReelItem? tapped;
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: ThemeData(extensions: [SoftGlassTokens.light]),
            home: Scaffold(
              body: HomeReelsStrip(
                reelsOverride: sampleReels,
                onOpenReel: (r) => tapped = r,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Calm Breathing Exercise'), findsOneWidget);
      expect(find.text('0:45'), findsOneWidget);
      await tester.tap(find.text('Calm Breathing Exercise'));
      expect(tapped?.id, 'reel-1');
    });

    testWidgets('ReelsEndCard shows calm reflection CTA linking to Exercises', (
      tester,
    ) async {
      bool openedExercises = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(extensions: [SoftGlassTokens.light]),
          home: Scaffold(
            body: ReelsEndCard(
              isAr: true,
              isEmptyCatalog: false,
              onGoExercises: () => openedExercises = true,
              onClose: () {},
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('أنهيت مقاطع اليوم بهدوء'), findsOneWidget);
      await tester.tap(find.text('الانتقال إلى تمارين الاسترخاء'));
      expect(openedExercises, isTrue);
    });
  });

  group('YouTubeShortsFeedService (Channel UUSH Feed)', () {
    const sampleAtomXml = '''<?xml version="1.0" encoding="UTF-8"?>
<feed xmlns:yt="http://www.youtube.com/xml/schemas/2015" xmlns:media="http://search.yahoo.com/mrss/" xmlns="http://www.w3.org/2005/Atom">
 <title>Short videos</title>
 <entry>
  <id>yt:video:RKl28WPX3Cs</id>
  <yt:videoId>RKl28WPX3Cs</yt:videoId>
  <title>نفس هادئ &amp; طمأنينة في دقيقة</title>
  <link rel="alternate" href="https://www.youtube.com/shorts/RKl28WPX3Cs"/>
  <published>2026-12-01T10:00:00+00:00</published>
  <media:group>
   <media:thumbnail url="https://i2.ytimg.com/vi/RKl28WPX3Cs/hqdefault.jpg" width="480" height="360"/>
   <media:description>تمرين سريع لتهدئة القلق اليومي</media:description>
  </media:group>
 </entry>
</feed>''';

    test('parses YouTube Shorts Atom feed XML into ReelItem entries', () {
      final parsed = YouTubeShortsFeedService.parseYouTubeShortsAtomXml(
        sampleAtomXml,
      );
      expect(parsed, hasLength(1));
      final reel = parsed.first;
      expect(reel.id, 'yt_RKl28WPX3Cs');
      expect(reel.sourceType, ReelSourceType.youtubeShort);
      expect(reel.videoUrl, 'https://www.youtube.com/shorts/RKl28WPX3Cs');
      expect(reel.title, 'نفس هادئ & طمأنينة في دقيقة');
      expect(reel.caption, 'تمرين سريع لتهدئة القلق اليومي');
      expect(
        reel.thumbnailUrl,
        'https://i2.ytimg.com/vi/RKl28WPX3Cs/hqdefault.jpg',
      );
    });

    test(
      'mergeReels deduplicates by YouTube ID, backfills caption, and orders newest Short first',
      () {
        final firestoreReels = [
          ReelItem(
            id: 'fs_1',
            title: 'Firestore Custom Title',
            caption: '',
            videoUrl: 'https://www.youtube.com/shorts/RKl28WPX3Cs',
            sourceType: ReelSourceType.youtubeShort,
            createdAt: DateTime(2026, 12, 5),
          ),
        ];
        final youtubeReels = [
          ReelItem(
            id: 'yt_RKl28WPX3Cs',
            title: 'Duplicate From YouTube',
            caption: 'وصف من يوتيوب للريل الأول',
            videoUrl: 'https://www.youtube.com/shorts/RKl28WPX3Cs',
            sourceType: ReelSourceType.youtubeShort,
            createdAt: DateTime(2026, 12, 1),
          ),
          ReelItem(
            id: 'yt_ABC12345678',
            title: 'Brand New Short',
            caption: 'أحدث وصف للريل الجديد',
            videoUrl: 'https://www.youtube.com/shorts/ABC12345678',
            sourceType: ReelSourceType.youtubeShort,
            createdAt: DateTime(2026, 12, 2),
          ),
        ];

        final merged = YouTubeShortsFeedService.mergeReels(
          firestoreReels: firestoreReels,
          youtubeShorts: youtubeReels,
        );
        expect(merged, hasLength(2));
        // Brand New Short (Dec 2) must appear ahead of older matched Short (Dec 1).
        expect(merged.map((r) => r.id).toList(), ['yt_ABC12345678', 'fs_1']);
        // Matched Firestore reel preserves its custom title and inherits YouTube caption.
        expect(merged[1].title, 'Firestore Custom Title');
        expect(merged[1].caption, 'وصف من يوتيوب للريل الأول');
      },
    );

    testWidgets(
      'HomeReelsStrip always renders a single latest-reel card without PageView even with multiple reels',
      (tester) async {
        ReelItem? tapped;
        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              theme: ThemeData(extensions: [SoftGlassTokens.light]),
              home: Scaffold(
                body: HomeReelsStrip(
                  reelsOverride: sampleReels,
                  onOpenReel: (r) => tapped = r,
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(find.byType(PageView), findsNothing);
        expect(find.text('Calm Breathing Exercise'), findsOneWidget);
        expect(find.text('Breathe slowly for one minute'), findsOneWidget);
        expect(find.text('Quick Stress Reset'), findsNothing);
        expect(find.text('شاهد الآن'), findsOneWidget);
        await tester.tap(find.text('شاهد الآن'));
        expect(tapped?.id, 'reel-1');
      },
    );

    test(
      'YouTubeShortSurfaceState.buildEmbedHtml enforces sanadtherapy.com origin and referrer policy',
      () {
        final html = YouTubeShortSurfaceState.buildEmbedHtml(
          videoId: 'RKl28WPX3Cs',
          isMuted: false,
        );
        expect(
          html,
          contains('<meta name="referrer" content="strict-origin-when-cross-origin">'),
        );
        expect(html, contains("origin: 'https://sanadtherapy.com'"));
        expect(html, contains("widget_referrer: 'https://sanadtherapy.com'"));
        expect(html, contains('https://www.youtube.com/iframe_api'));
        expect(html, contains("videoId: 'RKl28WPX3Cs'"));
        expect(html, contains('SanadReelBridge.postMessage'));
      },
    );

    testWidgets(
      'inactive YouTubeShortSurface shows clean poster without Watch on YouTube flash',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: YouTubeShortSurface(
                reel: sampleReels[1],
                isAr: true,
                isActive: false,
                isMuted: false,
              ),
            ),
          ),
        );
        await tester.pump();

        expect(find.byType(ReelPosterBackdrop), findsOneWidget);
        expect(find.text('مشاهدة على يوتيوب'), findsNothing);
        expect(find.text('Watch on YouTube'), findsNothing);
      },
    );
  });
}
