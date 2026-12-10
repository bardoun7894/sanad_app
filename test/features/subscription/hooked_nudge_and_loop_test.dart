import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:sanad_app/core/theme/app_theme.dart';
import 'package:sanad_app/features/gamification/widgets/coin_reward_dialog.dart';
import 'package:sanad_app/features/reels/screens/reels_player_screen.dart';
import 'package:sanad_app/features/subscription/services/subscription_nudge_service.dart';

void main() {
  group('SubscriptionNudgeService (Hooked §6 value-before-paywall)', () {
    late Directory tempDir;
    late Box<String> box;
    late SubscriptionNudgeService service;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('sanad_nudge_test_');
      Hive.init(tempDir.path);
      box = await Hive.openBox<String>('subscription_nudge_test');
      service = SubscriptionNudgeService(boxOverride: box);
    });

    tearDown(() async {
      await box.close();
      await Hive.close();
      if (tempDir.existsSync()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('never nudges before user has earned value', () async {
      final t0 = DateTime(2026, 12, 3, 10, 0);
      await service.ensureFirstSeenRecorded(now: t0);

      final allowedAtMinute0 = await service.canShowNudge(
        hasEarnedValue: false,
        now: t0,
      );
      final allowedAfterHour = await service.canShowNudge(
        hasEarnedValue: false,
        now: t0.add(const Duration(hours: 2)),
      );

      expect(allowedAtMinute0, isFalse);
      expect(allowedAfterHour, isFalse);
    });

    test('enforces 15-minute initial grace window even after earning value', () async {
      final t0 = DateTime(2026, 12, 3, 10, 0);
      await service.ensureFirstSeenRecorded(now: t0);

      final atMinute10 = await service.canShowNudge(
        hasEarnedValue: true,
        now: t0.add(const Duration(minutes: 10)),
      );
      final atMinute15 = await service.canShowNudge(
        hasEarnedValue: true,
        now: t0.add(const Duration(minutes: 15)),
      );

      expect(atMinute10, isFalse);
      expect(atMinute15, isTrue);
    });

    test('records firstSeenAt and blocks on first check when not initialized', () async {
      final t0 = DateTime(2026, 12, 3, 10, 0);
      final firstCheck = await service.canShowNudge(
        hasEarnedValue: true,
        now: t0,
      );
      final afterGrace = await service.canShowNudge(
        hasEarnedValue: true,
        now: t0.add(const Duration(minutes: 16)),
      );

      expect(firstCheck, isFalse);
      expect(afterGrace, isTrue);
    });

    test('enforces 24-hour cooldown after shown or dismissed', () async {
      final t0 = DateTime(2026, 12, 3, 10, 0);
      await service.ensureFirstSeenRecorded(now: t0);

      final shownAt = t0.add(const Duration(minutes: 20));
      expect(
        await service.canShowNudge(hasEarnedValue: true, now: shownAt),
        isTrue,
      );

      await service.markDismissedForToday(now: shownAt);

      expect(
        await service.canShowNudge(
          hasEarnedValue: true,
          now: shownAt.add(const Duration(hours: 12)),
        ),
        isFalse,
      );
      expect(
        await service.canShowNudge(
          hasEarnedValue: true,
          now: shownAt.add(const Duration(hours: 24)),
        ),
        isTrue,
      );
    });
  });

  group('Hooked §9 calm copy & loop investment widgets', () {
    testWidgets('CoinRewardDialog uses calm non-hype copy without exclamation marks', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const MediaQuery(
            data: MediaQueryData(disableAnimations: true),
            child: Scaffold(
              body: CoinRewardDialog(
                isArabic: true,
                coinsAwarded: 1,
                totalCoins: 5,
                completedThisMonth: 5,
                totalMonthDays: 31,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('خطوة هادئة تضاف إلى رصيدك'), findsOneWidget);
      expect(find.textContaining('!'), findsNothing);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const MediaQuery(
            data: MediaQueryData(disableAnimations: true),
            child: Scaffold(
              body: CoinRewardDialog(
                isArabic: false,
                coinsAwarded: 1,
                totalCoins: 5,
                completedThisMonth: 5,
                totalMonthDays: 31,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('A steady step added to your wallet'), findsOneWidget);
      expect(find.textContaining('!'), findsNothing);
    });

    testWidgets('ReelsEndCard renders My Journal investment CTA when wired', (
      tester,
    ) async {
      var journalOpened = false;
      var exercisesOpened = false;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: ReelsEndCard(
              isAr: true,
              isEmptyCatalog: false,
              onGoExercises: () => exercisesOpened = true,
              onOpenJournal: () => journalOpened = true,
              onClose: () {},
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('تدوين فكرة في مذكرتي'), findsOneWidget);
      await tester.tap(find.text('تدوين فكرة في مذكرتي'));
      await tester.pump();

      expect(journalOpened, isTrue);
      expect(exercisesOpened, isFalse);
    });
  });
}
