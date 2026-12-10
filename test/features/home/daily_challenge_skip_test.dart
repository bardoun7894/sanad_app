import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sanad_app/core/l10n/language_provider.dart';
import 'package:sanad_app/core/theme/soft_glass_tokens.dart';
import 'package:sanad_app/features/auth/providers/auth_provider.dart';
import 'package:sanad_app/features/engagement/models/challenge.dart';
import 'package:sanad_app/features/engagement/providers/challenge_provider.dart';
import 'package:sanad_app/features/gamification/models/monthly_gamification_models.dart';
import 'package:sanad_app/features/gamification/providers/monthly_gamification_provider.dart';
import 'package:sanad_app/features/gamification/repositories/monthly_gamification_repository.dart';
import 'package:sanad_app/features/home/widgets/daily_challenge_card.dart';

class _TestChallengeNotifier extends DailyChallengeNotifier {
  _TestChallengeNotifier(super.ref, DailyChallenge initial)
    : super(autoLoad: false) {
    state = DailyChallengeState(challenge: initial);
  }
}

class _TestGamificationNotifier extends MonthlyGamificationNotifier {
  _TestGamificationNotifier()
    : super(repository: MonthlyGamificationRepository(), uid: null) {
    state = MonthlyGamificationState(
      summary: GamificationSummary.empty(),
    );
  }
}

void main() {
  testWidgets(
    'Skipping DailyChallengeCard shows paused state (not fake +1 Gold Coin) and can be restored',
    (tester) async {
      final sampleChallenge = DailyChallenge(
        id: 'ch-skip-1',
        title: 'تحدي التنفس الهادئ',
        titleEn: 'Calm Breathing Challenge',
        description: 'خذ نفساً عميقاً لمدة 5 دقائق.',
        descriptionEn: 'Take calm deep breaths for 5 minutes.',
        type: ChallengeType.breathing,
        durationMinutes: 5,
        color: Colors.teal,
        icon: Icons.air_rounded,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            languageProvider.overrideWith(
              (_) => LanguageNotifier(initial: AppLanguage.english),
            ),
            currentUserProvider.overrideWithValue(null),
            dailyChallengeProvider.overrideWith(
              (ref) => _TestChallengeNotifier(ref, sampleChallenge),
            ),
            monthlyGamificationProvider.overrideWith(
              (_) => _TestGamificationNotifier(),
            ),
          ],
          child: MaterialApp(
            locale: const Locale('en'),
            theme: ThemeData.light().copyWith(
              extensions: const [SoftGlassTokens.light],
            ),
            home: const Scaffold(body: DailyChallengeCard()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Calm Breathing Challenge'), findsOneWidget);
      expect(find.text('Start Challenge'), findsOneWidget);

      // Tap Skip
      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();

      // Must NOT fake completion or +1 Gold Coin
      expect(find.textContaining('Completed (+1 Gold Coin)'), findsNothing);
      expect(find.text("Today's challenge paused"), findsOneWidget);
      expect(find.text('Restore'), findsOneWidget);

      // Tap Restore
      await tester.tap(find.text('Restore'));
      await tester.pumpAndSettle();

      expect(find.text('Calm Breathing Challenge'), findsOneWidget);
      expect(find.text('Start Challenge'), findsOneWidget);
    },
  );
}
