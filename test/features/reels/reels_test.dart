import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sanad_app/core/theme/soft_glass_tokens.dart';
import 'package:sanad_app/features/reels/controllers/reel_player_pool.dart';
import 'package:sanad_app/features/reels/models/reel_item.dart';
import 'package:sanad_app/features/reels/screens/reels_player_screen.dart';
import 'package:sanad_app/features/reels/widgets/home_reels_strip.dart';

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
}
