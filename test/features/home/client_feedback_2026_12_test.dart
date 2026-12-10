import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sanad_app/core/l10n/app_strings.dart';
import 'package:sanad_app/core/l10n/coaching_wording.dart';
import 'package:sanad_app/core/l10n/language_provider.dart';
import 'package:sanad_app/core/theme/soft_glass_tokens.dart';
import 'package:sanad_app/features/auth/providers/auth_provider.dart';
import 'package:sanad_app/features/engagement/models/challenge.dart';
import 'package:sanad_app/features/engagement/providers/challenge_provider.dart';
import 'package:sanad_app/features/engagement/providers/streak_provider.dart';
import 'package:sanad_app/features/gamification/models/monthly_gamification_models.dart';
import 'package:sanad_app/features/gamification/providers/monthly_gamification_provider.dart';
import 'package:sanad_app/features/gamification/repositories/monthly_gamification_repository.dart';
import 'package:sanad_app/features/gamification/screens/badge_cabinet_screen.dart';
import 'package:sanad_app/features/gamification/screens/sanad_wallet_screen.dart';
import 'package:sanad_app/features/gamification/widgets/coin_reward_dialog.dart';
import 'package:sanad_app/features/home/widgets/daily_challenge_card.dart';
import 'package:sanad_app/features/home/widgets/greeting_header.dart';
import 'package:sanad_app/features/mood/widgets/mood_selector.dart';

class _FakeGamificationNotifier extends MonthlyGamificationNotifier {
  bool visibilityToggled = false;
  bool? lastVisibilityValue;
  String? recordedJournalChallengeId;
  bool completeCalled = false;

  _FakeGamificationNotifier(MonthlyGamificationState initial)
    : super(repository: MonthlyGamificationRepository(), uid: null) {
    state = initial;
  }

  @override
  Future<void> recordJournalVisit(String challengeId) async {
    recordedJournalChallengeId = challengeId;
    final key = MonthlyGamificationState.journalVisitKey(challengeId);
    state = state.copyWith(
      journalVisitedKeys: {...state.journalVisitedKeys, key},
    );
  }

  @override
  Future<bool> setBadgePublicVisibility(bool visible) async {
    visibilityToggled = true;
    lastVisibilityValue = visible;
    state = state.copyWith(
      summary: state.summary.copyWith(badgePublicVisible: visible),
    );
    return true;
  }

  @override
  Future<bool> completeTodayChallenge({
    String? dateId,
    bool selfConfirmed = true,
    bool journalVisited = false,
  }) async {
    completeCalled = true;
    return true;
  }
}

class _FixedChallengeNotifier extends DailyChallengeNotifier {
  _FixedChallengeNotifier(super.ref, DailyChallenge challenge)
    : super(autoLoad: false) {
    state = DailyChallengeState(challenge: challenge);
  }
}

class _ArabicLanguageNotifier extends LanguageNotifier {
  _ArabicLanguageNotifier() : super() {
    state = const LanguageState(
      language: AppLanguage.arabic,
      locale: Locale('ar'),
      isRtl: true,
    );
  }
}

void main() {
  group('Item #1: Bank transfer WhatsApp message uses الأخصائي', () {
    test('AppStrings.bankTransferBookingMessage uses الأخصائي not المعالج', () {
      expect(AppStrings.bankTransferBookingMessage, contains('الأخصائي'));
      expect(
        AppStrings.bankTransferBookingMessage,
        isNot(contains('المعالج')),
      );
      expect(
        AppStrings.bankTransferBookingMessage,
        isNot(contains('الكوتش')),
      );
    });

    test('CoachingWording preserves الأخصائي in bankTransferBookingMessage', () {
      expect(
        CoachingWording.isExcluded(AppStrings.bankTransferBookingMessage),
        isTrue,
      );
      final result = CoachingWording.apply(
        AppStrings.bankTransferBookingMessage,
        'ar',
        AppStrings.bankTransferBookingMessage,
      );
      expect(result, contains('الأخصائي'));
      expect(result, isNot(contains('الكوتش')));
    });
  });

  group('Item #3 & #4: MoodSelector & GreetingHeader', () {
    testWidgets('GreetingHeader renders journal & reels buttons and fires taps', (
      tester,
    ) async {
      bool journalTapped = false;
      bool reelsTapped = false;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            languageProvider.overrideWith((_) => _ArabicLanguageNotifier()),
            currentUserProvider.overrideWithValue(null),
            unifiedStreakCountProvider.overrideWithValue(3),
            streakProvider.overrideWith(
              (_) => StreakNotifier(null),
            ),
          ],
          child: MaterialApp(
            theme: ThemeData(extensions: [SoftGlassTokens.light]),
            home: Scaffold(
              body: GreetingHeader(
                userName: 'أحمد',
                onJournalTap: () => journalTapped = true,
                onReelsTap: () => reelsTapped = true,
                onNotificationTap: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final journalFinder = find.byTooltip('مذكرتي');
      final reelsFinder = find.byTooltip('سند ريلز');
      expect(journalFinder, findsOneWidget);
      expect(reelsFinder, findsOneWidget);

      await tester.tap(journalFinder);
      await tester.tap(reelsFinder);
      expect(journalTapped, isTrue);
      expect(reelsTapped, isTrue);
    });

    testWidgets('MoodSelector renders all 6 bold mood SVG items cleanly', (
      tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            languageProvider.overrideWith((_) => _ArabicLanguageNotifier()),
          ],
          child: MaterialApp(
            theme: ThemeData(extensions: [SoftGlassTokens.light]),
            home: Scaffold(body: MoodSelector(onMoodSelected: (_) {})),
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(MoodSelector), findsOneWidget);
      expect(find.text('سعيد'), findsOneWidget);
      expect(find.text('هادئ'), findsOneWidget);
    });
  });

  group('Item #6: Gold Coins, Wallet, Visibility, Journal Gate & Friendly Errors', () {
    test('GamificationSummary parses backend field names, coins & visibility', () {
      final summary = GamificationSummary.fromMap({
        'current_streak': 4,
        'longest_streak': 9,
        'total_completed_all_time': 12,
        'current_month': '2026-12',
        'current_month_completed': 6,
        'current_month_total': 31,
        'gold_coins': 12,
        'current_month_coins': 6,
        'badge_public_visible': false,
        'equipped_badge_tier': 'gold',
      });

      expect(summary.totalChallengesCompleted, 12);
      expect(summary.currentYearMonth, '2026-12');
      expect(summary.currentMonthTotalDays, 31);
      expect(summary.goldCoins, 12);
      expect(summary.currentMonthCoins, 6);
      expect(summary.badgePublicVisible, isFalse);
      expect(summary.equippedBadgeTier, MonthlyBadgeTier.gold);
      // Hidden publicly when badgePublicVisible is false
      expect(summary.publicBadgeTier, MonthlyBadgeTier.none);
      expect(
        summary.copyWith(badgePublicVisible: true).publicBadgeTier,
        MonthlyBadgeTier.gold,
      );
    });

    test('WalletTransaction parses Firestore fields cleanly', () {
      final tx = WalletTransaction.fromMap({
        'type': 'challenge_reward',
        'amount': 1,
        'date_key': '2026-12-02',
        'year_month': '2026-12',
        'title_ar': 'مكافأة إنجاز التحدي اليومي',
        'title_en': 'Daily Challenge Reward',
        'balance_after': 5,
      }, fallbackId: '2026-12-02');

      expect(tx.amount, 1);
      expect(tx.balanceAfter, 5);
      expect(tx.localizedTitle(isArabic: true), 'مكافأة إنجاز التحدي اليومي');
      expect(tx.localizedTitle(isArabic: false), 'Daily Challenge Reward');
    });

    test('friendlyGamificationErrorMessage never leaks raw NOT_FOUND', () {
      final ar = friendlyGamificationErrorMessage('not-found', isArabic: true);
      final en = friendlyGamificationErrorMessage('NOT_FOUND', isArabic: false);
      expect(ar, isNot(contains('NOT_FOUND')));
      expect(ar, contains('قيد التحديث'));
      expect(en, isNot(contains('NOT_FOUND')));
      expect(en, contains('updating'));
    });

    test('DailyChallenge.requiresJournalVisit detects journaling challenges', () {
      const journalChallenge = DailyChallenge(
        id: 'j1',
        title: 'فضفضة اليوم',
        description: 'افتح مذكرتي واكتب ثلاثة مشاعر مررت بها اليوم',
        type: ChallengeType.mindfulness,
        icon: Icons.self_improvement_rounded,
        color: Colors.teal,
      );
      const breathingChallenge = DailyChallenge(
        id: 'b1',
        title: 'تنفس عميق',
        description: 'خذ خمسة أنفاس عميقة بهدوء',
        type: ChallengeType.breathing,
        icon: Icons.air_rounded,
        color: Colors.blue,
      );

      expect(journalChallenge.requiresJournalVisit, isTrue);
      expect(breathingChallenge.requiresJournalVisit, isFalse);
    });

    testWidgets('SanadWalletScreen displays balance, perks and ledger', (
      tester,
    ) async {
      final fakeNotifier = _FakeGamificationNotifier(
        MonthlyGamificationState(
          summary: const GamificationSummary(
            currentYearMonth: '2026-12',
            currentMonthCompleted: 5,
            currentMonthTotalDays: 31,
            goldCoins: 17,
            currentMonthCoins: 5,
          ),
          walletTransactions: const [
            WalletTransaction(
              id: '2026-12-02',
              amount: 1,
              dateKey: '2026-12-02',
              balanceAfter: 17,
            ),
          ],
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            languageProvider.overrideWith((_) => _ArabicLanguageNotifier()),
            monthlyGamificationProvider.overrideWith((_) => fakeNotifier),
          ],
          child: MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: MaterialApp(
              theme: ThemeData(extensions: [SoftGlassTokens.light]),
              home: const SanadWalletScreen(),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('محفظة سند'), findsOneWidget);
      expect(find.text('17'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('مكافأة إنجاز التحدي اليومي'),
        200,
      );
      expect(find.text('مكافأة إنجاز التحدي اليومي'), findsOneWidget);
      expect(find.text('+1'), findsOneWidget);
    });

    testWidgets('CoinRewardDialog renders gold coin celebration message', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(extensions: [SoftGlassTokens.light]),
          home: const Scaffold(
            body: CoinRewardDialog(
              isArabic: true,
              coinsAwarded: 1,
              totalCoins: 8,
              completedThisMonth: 8,
              totalMonthDays: 31,
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('+1 عملة سند الذهبية'), findsOneWidget);
      expect(find.text('محفظة سند • 8 عملة'), findsOneWidget);
    });

    testWidgets('BadgeCabinetScreen toggles badge public visibility switch', (
      tester,
    ) async {
      final fakeNotifier = _FakeGamificationNotifier(
        const MonthlyGamificationState(
          summary: GamificationSummary(
            currentYearMonth: '2026-12',
            currentMonthCompleted: 10,
            currentMonthTotalDays: 31,
            goldCoins: 10,
            badgePublicVisible: true,
          ),
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            languageProvider.overrideWith((_) => _ArabicLanguageNotifier()),
            monthlyGamificationProvider.overrideWith((_) => fakeNotifier),
          ],
          child: MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: MaterialApp(
              theme: ThemeData(extensions: [SoftGlassTokens.light]),
              home: const BadgeCabinetScreen(),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('محفظة سند الذهبية'), findsOneWidget);

      final toggleFinder = find.byType(Switch);
      await tester.scrollUntilVisible(
        toggleFinder,
        250,
        scrollable: find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(find.text('إظهار الوسام للمستخدمين الآخرين'), findsOneWidget);
      await tester.tap(toggleFinder);
      await tester.pump();

      expect(fakeNotifier.visibilityToggled, isTrue);
      expect(fakeNotifier.lastVisibilityValue, isFalse);
    });

    testWidgets(
      'DailyChallengeCard requires honest checkbox & hides raw NOT_FOUND',
      (tester) async {
        final now = DateTime.now();
        final dateId = MonthlyGamificationMath.formatDateId(now);
        final readyLog = MonthlyChallengeLog(
          dateId: dateId,
          yearMonth: MonthlyGamificationMath.formatYearMonth(now),
          challengeId: 'ch_breathe',
          status: DailyChallengeLogStatus.started,
          startedAt: now.subtract(const Duration(hours: 11)),
          unlockAt: now.subtract(const Duration(hours: 1)),
        );
        final fakeGamification = _FakeGamificationNotifier(
          MonthlyGamificationState(
            summary: const GamificationSummary(
              currentYearMonth: '2026-12',
              currentMonthCompleted: 3,
              currentMonthTotalDays: 31,
              goldCoins: 3,
            ),
            currentMonthLogs: [readyLog],
            errorCode: 'not-found',
          ),
        );
        const challenge = DailyChallenge(
          id: 'ch_breathe',
          title: 'تنفس هادئ',
          description: 'تنفس بعمق لمدة 5 دقائق',
          type: ChallengeType.breathing,
          icon: Icons.air_rounded,
          color: Colors.teal,
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              languageProvider.overrideWith((_) => _ArabicLanguageNotifier()),
              currentUserProvider.overrideWithValue(null),
              monthlyGamificationProvider.overrideWith((_) => fakeGamification),
              dailyChallengeProvider.overrideWith(
                (ref) => _FixedChallengeNotifier(ref, challenge),
              ),
            ],
            child: MaterialApp(
              theme: ThemeData(extensions: [SoftGlassTokens.light]),
              home: const Scaffold(body: DailyChallengeCard()),
            ),
          ),
        );
        await tester.pump();

        // Friendly error shown, raw NOT_FOUND never shown
        expect(find.textContaining('NOT_FOUND'), findsNothing);
        expect(find.textContaining('قيد التحديث'), findsOneWidget);

        // Confirmation checkbox must be ticked before Complete label unlocks
        expect(
          find.text('أؤكد أنني أتممت تحدي اليوم بصدق'),
          findsOneWidget,
        );
        expect(find.text('أكّد الإنجاز أعلاه أولاً'), findsOneWidget);

        await tester.tap(find.byType(Checkbox));
        await tester.pump();

        expect(find.text('تم الإنجاز (+1 عملة ذهبية)'), findsOneWidget);
      },
    );
  });
}
