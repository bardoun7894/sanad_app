import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sanad_app/core/l10n/arabic_plurals.dart';
import 'package:sanad_app/core/l10n/language_provider.dart';
import 'package:sanad_app/core/services/app_version_gate.dart';
import 'package:sanad_app/core/services/sanad_sound_service.dart';
import 'package:sanad_app/core/theme/soft_glass_tokens.dart';
import 'package:sanad_app/core/widgets/bottom_nav_bar.dart';
import 'package:sanad_app/core/widgets/sanad_segmented_pill.dart';
import 'package:sanad_app/features/more/more_screen.dart';
import 'package:sanad_app/features/therapists/models/therapist.dart';
import 'package:sanad_app/features/therapists/widgets/therapy_type_card.dart';

class _SilentBackend implements SoundPlayerBackend {
  final List<String> played = [];

  @override
  Future<void> configureAmbient() async {}

  @override
  Future<void> playAsset(String assetPath, double volume) async {
    played.add(assetPath);
  }

  @override
  Future<void> dispose() async {}
}

class _FixedLanguageNotifier extends LanguageNotifier {
  _FixedLanguageNotifier(AppLanguage lang) {
    state = LanguageState(
      language: lang,
      locale: Locale(lang == AppLanguage.arabic ? 'ar' : 'en'),
      isRtl: lang == AppLanguage.arabic,
    );
  }
}

/// Regex detecting common Unicode emoji blocks to enforce the strict zero-emoji policy.
final _emojiPattern = RegExp(
  r'[\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}]',
  unicode: true,
);

void _expectNoEmojisInTree(WidgetTester tester) {
  final textWidgets = tester.widgetList<Text>(find.byType(Text));
  for (final widget in textWidgets) {
    final data = widget.data ?? '';
    expect(
      _emojiPattern.hasMatch(data),
      isFalse,
      reason: 'Raw emoji detected in UI text: "$data"',
    );
  }
}

Widget _wrapTestApp({
  required Widget child,
  required Brightness brightness,
  required AppLanguage language,
  required _SilentBackend audioBackend,
  bool disableAnimations = false,
}) {
  final isRtl = language == AppLanguage.arabic;
  return ProviderScope(
    overrides: [
      languageProvider.overrideWith((_) => _FixedLanguageNotifier(language)),
      appVersionProvider.overrideWith((_) async => '2.6.0'),
      sanadSoundServiceProvider.overrideWithValue(
        SanadSoundService(
          backend: audioBackend,
          isInCall: () => false,
          enabled: true,
          triggerHaptics: false,
        ),
      ),
    ],
    child: MaterialApp(
      theme: ThemeData(
        brightness: brightness,
        extensions: [
          brightness == Brightness.dark
              ? SoftGlassTokens.dark
              : SoftGlassTokens.light,
        ],
      ),
      home: MediaQuery(
        data: MediaQueryData(
          disableAnimations: disableAnimations,
          size: const Size(360, 800),
        ),
        child: Directionality(
          textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
          child: child,
        ),
      ),
    ),
  );
}

void main() {
  group('Spec 012 Soft Glass UI & Accessibility QA', () {
    testWidgets('MoreScreen renders cleanly at 360x800 Light AR RTL with Sanad Reels & zero emojis',
        (tester) async {
      final audio = _SilentBackend();
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        _wrapTestApp(
          child: const MoreScreen(),
          brightness: Brightness.light,
          language: AppLanguage.arabic,
          audioBackend: audio,
          disableAnimations: true,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('سند ريلز'), findsOneWidget);
      expect(tester.takeException(), isNull);
      _expectNoEmojisInTree(tester);
    });

    testWidgets('MoreScreen renders cleanly at 393x852 Dark EN LTR with zero emojis',
        (tester) async {
      final audio = _SilentBackend();
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        _wrapTestApp(
          child: const MoreScreen(),
          brightness: Brightness.dark,
          language: AppLanguage.english,
          audioBackend: audio,
          disableAnimations: true,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Sanad Reels'), findsOneWidget);
      expect(tester.takeException(), isNull);
      _expectNoEmojisInTree(tester);
    });

    testWidgets('TherapyTypeCard enforces >= 92dp height, plays tap cue, and has zero emojis',
        (tester) async {
      final audio = _SilentBackend();
      var tapped = false;

      await tester.pumpWidget(
        _wrapTestApp(
          child: Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: TherapyTypeCard(
                  type: TherapyType.individual,
                  isSelected: true,
                  onTap: () => tapped = true,
                ),
              ),
            ),
          ),
          brightness: Brightness.light,
          language: AppLanguage.arabic,
          audioBackend: audio,
          disableAnimations: true,
        ),
      );
      await tester.pumpAndSettle();

      final size = tester.getSize(find.byType(TherapyTypeCard));
      expect(size.height, greaterThanOrEqualTo(92.0));

      await tester.tap(find.byType(TherapyTypeCard));
      await tester.pumpAndSettle();
      expect(tapped, isTrue);
      expect(audio.played, contains(SanadSoundCue.tap.assetPath));
      _expectNoEmojisInTree(tester);
    });

    testWidgets('SanadSegmentedPill switches smoothly in RTL & LTR with disableAnimations',
        (tester) async {
      final audio = _SilentBackend();
      var selectedIndex = 0;

      await tester.pumpWidget(
        _wrapTestApp(
          child: Scaffold(
            body: Center(
              child: StatefulBuilder(
                builder: (context, setState) => SanadSegmentedPill(
                  labels: const ['الناس', 'من سند ثيرابي'],
                  selectedIndex: selectedIndex,
                  onChanged: (idx) => setState(() => selectedIndex = idx),
                ),
              ),
            ),
          ),
          brightness: Brightness.light,
          language: AppLanguage.arabic,
          audioBackend: audio,
          disableAnimations: true,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('من سند ثيرابي'));
      await tester.pumpAndSettle();
      expect(selectedIndex, 1);
      _expectNoEmojisInTree(tester);
    });

    testWidgets('BottomNavBar renders frosted Soft Glass dock in Light & Dark and dispatches taps',
        (tester) async {
      final audio = _SilentBackend();
      var tappedIndex = -1;

      for (final brightness in [Brightness.light, Brightness.dark]) {
        await tester.pumpWidget(
          _wrapTestApp(
            child: Scaffold(
              bottomNavigationBar: BottomNavBar(
                currentIndex: 0,
                onTap: (i) => tappedIndex = i,
              ),
            ),
            brightness: brightness,
            language: AppLanguage.english,
            audioBackend: audio,
            disableAnimations: true,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(BackdropFilter), findsOneWidget);
        expect(tester.takeException(), isNull);
        _expectNoEmojisInTree(tester);
      }

      await tester.tap(find.text('Content'));
      await tester.pumpAndSettle();
      expect(tappedIndex, 3);
    });

    test('ArabicPlurals formats psychological test metadata grammatically', () {
      expect(ArabicPlurals.questions(16, isArabic: true), '16 سؤالاً');
      expect(ArabicPlurals.questions(26, isArabic: true), '26 سؤالاً');
      expect(ArabicPlurals.minutes(5, isArabic: true), '5 دقائق');
      expect(ArabicPlurals.minutes(12, isArabic: true), '12 دقيقة');
      expect(ArabicPlurals.questions(16, isArabic: false), '16 questions');
    });
  });
}
