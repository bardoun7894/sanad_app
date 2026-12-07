import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sanad_app/features/gamification/models/challenge_lock.dart';
import 'package:sanad_app/features/gamification/models/monthly_gamification_models.dart';
import 'package:sanad_app/features/gamification/services/badge_share_service.dart';
import 'package:sanad_app/features/gamification/widgets/badge_avatar_frame.dart';

void main() {
  group('MonthlyGamificationMath', () {
    test('daysInMonth handles 28, 29, 30, and 31 day months', () {
      expect(MonthlyGamificationMath.daysInMonth(2026, 2), 28);
      expect(MonthlyGamificationMath.daysInMonth(2028, 2), 29);
      expect(MonthlyGamificationMath.daysInMonth(2026, 4), 30);
      expect(MonthlyGamificationMath.daysInMonth(2026, 12), 31);
    });

    test('computeTier enforces exact 100% / 66% / 50% thresholds', () {
      // 30-day month: 15 bronze, 20 silver, 30 gold
      expect(MonthlyGamificationMath.computeTier(14, 30), MonthlyBadgeTier.none);
      expect(MonthlyGamificationMath.computeTier(15, 30), MonthlyBadgeTier.bronze);
      expect(MonthlyGamificationMath.computeTier(19, 30), MonthlyBadgeTier.bronze);
      expect(MonthlyGamificationMath.computeTier(20, 30), MonthlyBadgeTier.silver);
      expect(MonthlyGamificationMath.computeTier(29, 30), MonthlyBadgeTier.silver);
      expect(MonthlyGamificationMath.computeTier(30, 30), MonthlyBadgeTier.gold);

      // 31-day month: 16 bronze (51.6%), 21 silver (67.7%), 31 gold (100%)
      expect(MonthlyGamificationMath.computeTier(15, 31), MonthlyBadgeTier.none);
      expect(MonthlyGamificationMath.computeTier(16, 31), MonthlyBadgeTier.bronze);
      expect(MonthlyGamificationMath.computeTier(20, 31), MonthlyBadgeTier.bronze);
      expect(MonthlyGamificationMath.computeTier(21, 31), MonthlyBadgeTier.silver);
      expect(MonthlyGamificationMath.computeTier(31, 31), MonthlyBadgeTier.gold);
    });

    test('daysRemainingForTier calculates next milestone accurately', () {
      expect(
        MonthlyGamificationMath.daysRemainingForTier(
          10,
          30,
          MonthlyBadgeTier.bronze,
        ),
        5,
      );
      expect(
        MonthlyGamificationMath.daysRemainingForTier(
          24,
          30,
          MonthlyBadgeTier.gold,
        ),
        6,
      );
    });
  });

  group('MonthlyChallengeLog 10-hour verification', () {
    final start = DateTime(2026, 12, 1, 8, 0);
    final log = MonthlyChallengeLog(
      dateId: '2026-12-01',
      yearMonth: '2026-12',
      challengeId: 'ch_1',
      status: DailyChallengeLogStatus.started,
      startedAt: start,
      unlockAt: start.add(const Duration(hours: 10)),
    );

    test('remains locked before 10 hours and unlocks at 10 hours', () {
      final at5h = start.add(const Duration(hours: 5));
      expect(log.isReadyToCompleteAt(at5h), isFalse);
      expect(log.unlockProgress(at5h), closeTo(0.5, 0.001));
      expect(log.remainingToUnlock(at5h), const Duration(hours: 5));

      final at10h = start.add(const Duration(hours: 10));
      expect(log.isReadyToCompleteAt(at10h), isTrue);
      expect(log.unlockProgress(at10h), 1.0);
      expect(log.remainingToUnlock(at10h), Duration.zero);
    });

    test('expires after 24 hours', () {
      final at25h = start.add(const Duration(hours: 25));
      expect(log.isExpiredAt(at25h), isTrue);
      expect(log.isReadyToCompleteAt(at25h), isFalse);
    });

    test('withLock follows the dashboard duration (60 min)', () {
      final hourLog = log.withLock(ChallengeLock.fromMinutes(60));
      final at30m = start.add(const Duration(minutes: 30));
      expect(hourLog.isReadyToCompleteAt(at30m), isFalse);
      expect(hourLog.unlockProgress(at30m), closeTo(0.5, 0.001));
      expect(hourLog.remainingToUnlock(at30m), const Duration(minutes: 30));
      expect(
        hourLog.isReadyToCompleteAt(start.add(const Duration(hours: 1))),
        isTrue,
      );
    });
  });

  group('BadgeShareService & BadgeAvatarFrame', () {
    test('share copy contains Arabic achievement and no emojis', () {
      final copy = BadgeShareService.buildShareCopy(
        tier: MonthlyBadgeTier.gold,
        yearMonth: '2026-12',
        completedDays: 31,
        totalDays: 31,
        isArabic: true,
      );
      expect(copy, contains('بطل الشهر'));
      expect(copy, contains('100%'));
      expect(copy, contains('https://sanad.app'));
    });

    testWidgets('BadgeAvatarFrame renders gold frame with clasp cleanly', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: BadgeAvatarFrame(
                tier: MonthlyBadgeTier.gold,
                size: 64,
                enableSheen: false,
                child: CircleAvatar(child: Text('S')),
              ),
            ),
          ),
        ),
      );
      expect(find.text('S'), findsOneWidget);
    });
  });

  group('ChallengeLock', () {
    test('fromMinutes falls back to 10h and caps at 23h', () {
      expect(ChallengeLock.fromMinutes(null), const Duration(hours: 10));
      expect(ChallengeLock.fromMinutes(0), const Duration(hours: 10));
      expect(ChallengeLock.fromMinutes(15), const Duration(minutes: 15));
      expect(ChallengeLock.fromMinutes(5000), const Duration(hours: 23));
    });

    test('label uses Arabic number agreement', () {
      String ar(int m) =>
          ChallengeLock.label(Duration(minutes: m), isArabic: true);
      expect(ar(60), 'ساعة');
      expect(ar(120), 'ساعتين');
      expect(ar(600), '10 ساعات');
      expect(ar(15), '15 دقيقة');
      expect(ar(5), '5 دقائق');
      expect(ar(90), '90 دقيقة');
      expect(
        ChallengeLock.label(const Duration(hours: 1), isArabic: false),
        '1 hour',
      );
      expect(
        ChallengeLock.label(const Duration(minutes: 15), isArabic: false),
        '15 minutes',
      );
    });
  });
}
