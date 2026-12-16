import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sanad_app/core/l10n/language_provider.dart';
import 'package:sanad_app/features/musaid_sanad/models/musaid_models.dart';
import 'package:sanad_app/features/musaid_sanad/providers/musaid_provider.dart';
import 'package:sanad_app/features/musaid_sanad/services/musaid_local_matcher.dart';
import 'package:sanad_app/features/musaid_sanad/widgets/musaid_home_card.dart';
import 'package:sanad_app/features/musaid_sanad/widgets/musaid_mascot.dart';
import 'package:sanad_app/features/musaid_sanad/widgets/musaid_safety_view.dart';

class _TestLanguageNotifier extends StateNotifier<LanguageState>
    implements LanguageNotifier {
  _TestLanguageNotifier(super.state);

  @override
  noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('MusaidLocalMatcher — Zero-Waste Cascade', () {
    final defaults = MusaidConfig.defaultSuggestions();

    test('blocks spam, gibberish, and abusive noise locally (0 tokens)', () {
      expect(MusaidLocalMatcher.isSpamOrAbusive(''), isTrue);
      expect(MusaidLocalMatcher.isSpamOrAbusive('123456789'), isTrue);
      expect(MusaidLocalMatcher.isSpamOrAbusive('ههههههههههههه'), isTrue);
      expect(MusaidLocalMatcher.isSpamOrAbusive('!!!???'), isTrue);
      expect(MusaidLocalMatcher.isSpamOrAbusive('أحس بقلق وتوتر'), isFalse);
    });

    test('detects Arabic, Sudanese, and English crisis triggers locally', () {
      expect(MusaidLocalMatcher.isCrisisOrDanger('أفكر أنتحر'), isTrue);
      expect(MusaidLocalMatcher.isCrisisOrDanger('ما داير أعيش تاني'), isTrue);
      expect(MusaidLocalMatcher.isCrisisOrDanger('I want to end my life'), isTrue);
      expect(MusaidLocalMatcher.isCrisisOrDanger('عندي أرق شديد'), isFalse);
    });

    test('matches local JSON categories without calling AI', () {
      expect(
        MusaidLocalMatcher.matchLocalCategory('عندي قلق وتوتر شديد', defaults),
        MusaidCategory.anxiety,
      );
      expect(
        MusaidLocalMatcher.matchLocalCategory('ما بقدر أنوم بالليل وأرق', defaults),
        MusaidCategory.sleep,
      );
      expect(
        MusaidLocalMatcher.matchLocalCategory('حاس بالوحدة والانعزال', defaults),
        MusaidCategory.loneliness,
      );
      expect(
        MusaidLocalMatcher.matchLocalCategory('ضغط الشغل والدراسة هلكني', defaults),
        MusaidCategory.stress,
      );
    });

    test('sanitizes and caps free text at 300 characters', () {
      final raw = '  قلق  ${'أ' * 400}';
      final out = MusaidLocalMatcher.sanitizeForClassifier(raw);
      expect(out.length, MusaidLocalMatcher.maxInputChars);
    });

    test('anti-repeat swaps repeated exercise with alternative', () {
      final primary = MusaidStepLibrary.breathing3Min();
      final alt1 = MusaidStepLibrary.grounding54321();
      final alt2 = MusaidStepLibrary.writeInJournal();
      final adjusted = MusaidLocalMatcher.applyAntiRepeat(
        primary: primary,
        alternatives: [alt1, alt2],
        lastSuggestedExerciseId: primary.id,
      );
      expect(adjusted.primary.id, isNot(primary.id));
      expect(adjusted.primary.id, alt1.id);
    });
  });

  group('Musaid Sanad UI Guarantees (Spec 013)', () {
    testWidgets('MusaidSanadHomeCard renders NO mascot on Home screen', (
      tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            languageProvider.overrideWith(
              (ref) => _TestLanguageNotifier(LanguageState.arabic()),
            ),
            musaidConfigProvider.overrideWith(
              (ref) => Stream.value(MusaidConfig.defaults()),
            ),
          ],
          child: const MaterialApp(
            home: Scaffold(body: SingleChildScrollView(child: MusaidSanadHomeCard())),
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(MusaidSanadHomeCard), findsOneWidget);
      // Hard client requirement: mascot appears inside Musaid only, NEVER on Home card
      expect(find.byType(MusaidMascot), findsNothing);
      expect(find.textContaining('مساعد سند'), findsAtLeastNWidgets(1));
    });

    testWidgets('MusaidSafetyView shows all 5 verified Sudan emergency numbers', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: MusaidSafetyView(isArabic: true)),
        ),
      );
      await tester.pump();

      for (final hotline in kSudanEmergencyNumbers) {
        expect(find.text(hotline.number), findsOneWidget);
      }
      expect(find.text('999'), findsOneWidget);
      expect(find.text('333'), findsOneWidget);
      expect(find.text('66622'), findsOneWidget);
      expect(find.text('1700'), findsOneWidget);
      expect(find.text('9696'), findsOneWidget);
      expect(find.byType(MusaidMascot), findsOneWidget);
    });
  });
}
