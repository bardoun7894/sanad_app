import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sanad_app/core/l10n/language_provider.dart';
import 'package:sanad_app/core/services/sanad_sound_service.dart';
import 'package:sanad_app/core/theme/soft_glass_tokens.dart';
import 'package:sanad_app/features/mood/models/mood_enums.dart';
import 'package:sanad_app/features/mood/widgets/log_mood_sheet.dart';
import 'package:sanad_app/features/mood/widgets/mood_selector.dart';

class _SilentBackend implements SoundPlayerBackend {
  @override
  Future<void> configureAmbient() async {}

  @override
  Future<void> playAsset(String assetPath, double volume) async {}

  @override
  Future<void> dispose() async {}
}

class _ArLanguageNotifier extends LanguageNotifier {
  _ArLanguageNotifier() {
    state = const LanguageState(
      language: AppLanguage.arabic,
      locale: Locale('ar'),
      isRtl: true,
    );
  }
}

final _emojiPattern = RegExp(
  r'[\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}]',
  unicode: true,
);

Widget _wrap(Widget child) {
  return ProviderScope(
    overrides: [
      languageProvider.overrideWith((_) => _ArLanguageNotifier()),
      sanadSoundServiceProvider.overrideWithValue(
        SanadSoundService(
          backend: _SilentBackend(),
          isInCall: () => false,
          enabled: true,
          triggerHaptics: false,
        ),
      ),
    ],
    child: MaterialApp(
      theme: ThemeData(extensions: const [SoftGlassTokens.light]),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(body: child),
      ),
    ),
  );
}

void main() {
  group('Mood list consistency (Home MoodSelector vs LogMoodSheet)', () {
    const expectedLabels = ['سعيد', 'هادئ', 'قلق', 'حزين', 'غاضب', 'متعب'];

    testWidgets('Home MoodSelector shows all 6 canonical moods with zero emojis',
        (tester) async {
      MoodType? tapped;
      await tester.pumpWidget(
        _wrap(
          Center(
            child: MoodSelector(
              onMoodSelected: (m) => tapped = m,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      for (final label in expectedLabels) {
        expect(find.text(label), findsOneWidget);
      }
      for (final w in tester.widgetList<Text>(find.byType(Text))) {
        expect(_emojiPattern.hasMatch(w.data ?? ''), isFalse);
      }

      await tester.tap(find.text('غاضب'));
      await tester.pumpAndSettle();
      expect(tapped, MoodType.angry);

      await tester.tap(find.text('متعب'));
      await tester.pumpAndSettle();
      expect(tapped, MoodType.tired);
    });

    testWidgets(
        'LogMoodSheet shows identical 6 moods and pre-selects angry & tired seamlessly',
        (tester) async {
      MoodType? savedMood;
      await tester.pumpWidget(
        _wrap(
          LogMoodSheet(
            initialMood: MoodType.angry,
            onSave: (mood, _) => savedMood = mood,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Exact same 6 labels must appear in LogMoodSheet as in Home MoodSelector
      for (final label in expectedLabels) {
        expect(find.text(label), findsOneWidget);
      }
      for (final w in tester.widgetList<Text>(find.byType(Text))) {
        expect(_emojiPattern.hasMatch(w.data ?? ''), isFalse);
      }

      // Saving immediately preserves initialMood: MoodType.angry
      await tester.tap(find.text('سجل المزاج'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(savedMood, MoodType.angry);
      // Let auto-pop timer finish cleanly
      await tester.pump(const Duration(milliseconds: 1600));
    });
  });
}
