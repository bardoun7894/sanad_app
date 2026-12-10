import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sanad_app/core/l10n/language_provider.dart';
import 'package:sanad_app/features/journal/l10n/journal_strings.dart';
import 'package:sanad_app/features/journal/models/journal_entry.dart';
import 'package:sanad_app/features/journal/providers/journal_lock_provider.dart';
import 'package:sanad_app/features/journal/providers/journal_provider.dart';
import 'package:sanad_app/features/journal/repositories/journal_repository.dart';
import 'package:sanad_app/features/journal/screens/journal_gate.dart';
import 'package:sanad_app/features/journal/screens/journal_insights_screen.dart';
import 'package:sanad_app/features/journal/screens/journal_lock_screen.dart';
import 'package:sanad_app/features/journal/screens/journal_time_capsule_screen.dart';
import 'package:sanad_app/features/journal/widgets/journal_entry_card.dart';
import 'package:sanad_app/features/mood/models/mood_enums.dart';

final _emojiRegex = RegExp(
  r'[\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}]',
  unicode: true,
);

class _MemoryJournalRepo extends JournalRepository {
  final List<JournalEntry> seed;
  bool cleared = false;

  _MemoryJournalRepo([this.seed = const []]);

  @override
  Future<List<JournalEntry>> getAll() async =>
      cleared ? <JournalEntry>[] : List<JournalEntry>.from(seed);

  @override
  Future<void> save(JournalEntry entry) async {
    cleared = false;
  }

  @override
  Future<void> delete(String id) async {}

  @override
  Future<void> clearAll() async {
    cleared = true;
  }
}

class _TestJournalLockNotifier extends JournalLockNotifier {
  _TestJournalLockNotifier(JournalLockState initial) {
    state = initial;
  }

  @override
  Future<bool> canUseBiometrics() async => false;
}

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await initializeDateFormatting('en', null);
    await initializeDateFormatting('ar', null);
  });

  group('Spec 006 Time Capsule matching & formatting', () {
    test('matches same calendar day in prior months and prior years only', () {
      final now = DateTime(2026, 12, 15, 10, 0);
      final entries = [
        JournalEntry(
          id: 'today',
          body: 'written today',
          createdAt: DateTime(2026, 12, 15, 8, 0),
          updatedAt: DateTime(2026, 12, 15, 8, 0),
        ),
        JournalEntry(
          id: 'two_months_ago',
          body: 'october reflection',
          createdAt: DateTime(2026, 10, 15, 9, 0),
          updatedAt: DateTime(2026, 10, 15, 9, 0),
        ),
        JournalEntry(
          id: 'one_year_ago',
          body: 'last december',
          createdAt: DateTime(2025, 12, 15, 20, 0),
          updatedAt: DateTime(2025, 12, 15, 20, 0),
        ),
        JournalEntry(
          id: 'wrong_day',
          body: 'different day',
          createdAt: DateTime(2025, 12, 14, 20, 0),
          updatedAt: DateTime(2025, 12, 14, 20, 0),
        ),
      ];

      final matched = findTimeCapsuleEntries(entries, now);
      expect(matched.map((e) => e.id).toList(), ['two_months_ago', 'one_year_ago']);
    });

    test('formatTimeCapsuleAgo labels months and years cleanly', () {
      const jsEn = JournalStrings(AppLanguage.english);
      const jsAr = JournalStrings(AppLanguage.arabic);
      final now = DateTime(2026, 12, 15);

      expect(formatTimeCapsuleAgo(jsEn, now, DateTime(2026, 11, 15)), 'A month ago');
      expect(formatTimeCapsuleAgo(jsEn, now, DateTime(2026, 9, 15)), '3 months ago');
      expect(formatTimeCapsuleAgo(jsEn, now, DateTime(2025, 12, 15)), 'A year ago');
      expect(formatTimeCapsuleAgo(jsEn, now, DateTime(2024, 12, 15)), '2 years ago');
      expect(formatTimeCapsuleAgo(jsAr, now, DateTime(2026, 11, 15)), 'منذ شهر');
      expect(formatTimeCapsuleAgo(jsAr, now, DateTime(2025, 12, 15)), 'منذ سنة');
    });
  });

  group('Spec 006 JournalNotifier.clearAll (FR-012)', () {
    test('clearAll wipes repository and resets state entries to empty', () async {
      final repo = _MemoryJournalRepo([
        JournalEntry(
          id: 'j1',
          body: 'private note',
          createdAt: DateTime(2026, 12, 1),
          updatedAt: DateTime(2026, 12, 1),
        ),
      ]);
      final notifier = JournalNotifier(repo);
      await Future<void>.delayed(Duration.zero);
      expect(notifier.state.entries, hasLength(1));

      await notifier.clearAll();
      expect(repo.cleared, isTrue);
      expect(notifier.state.entries, isEmpty);
    });
  });

  group('Spec 006 JournalGate auto-lock on background (US2 AC2)', () {
    testWidgets('re-locks on AppLifecycleState.paused but not on inactive', (
      tester,
    ) async {
      final lockNotifier = _TestJournalLockNotifier(
        const JournalLockState(isEnabled: true, isUnlocked: true),
      );
      final journalNotifier = JournalNotifier(_MemoryJournalRepo());

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            journalLockProvider.overrideWith((_) => lockNotifier),
            journalProvider.overrideWith((_) => journalNotifier),
          ],
          child: const MaterialApp(home: JournalGate()),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.byType(JournalLockScreen), findsNothing);

      // System biometric dialog triggers `inactive` — must stay unlocked.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(JournalLockScreen), findsNothing);

      // Moving to background triggers `paused` — must immediately lock.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byType(JournalLockScreen), findsOneWidget);
    });
  });

  group('Spec 006 JournalEntryCard & JournalInsightsScreen (zero-emoji + <3 guard)', () {
    testWidgets('JournalEntryCard renders glossy SVG mood icon with zero emojis', (
      tester,
    ) async {
      final entry = JournalEntry(
        id: 'e1',
        body: 'Today I felt calm after a quiet walk.',
        mood: MoodType.calm,
        tags: const ['walk'],
        createdAt: DateTime(2026, 12, 10),
        updatedAt: DateTime(2026, 12, 10),
      );

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: JournalEntryCard(
                entry: entry,
                localeCode: 'en',
                onTap: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.byType(SvgPicture), findsOneWidget);
      for (final textWidget in tester.widgetList<Text>(find.byType(Text))) {
        final data = textWidget.data ?? '';
        expect(_emojiRegex.hasMatch(data), isFalse, reason: 'Found emoji in "$data"');
      }
    });

    testWidgets('JournalInsightsScreen shows low-data guidance when < 3 entries', (
      tester,
    ) async {
      final now = DateTime.now();
      final repo = _MemoryJournalRepo([
        JournalEntry(
          id: 'e1',
          body: 'reflection one',
          mood: MoodType.calm,
          createdAt: now,
          updatedAt: now,
        ),
        JournalEntry(
          id: 'e2',
          body: 'reflection two',
          mood: MoodType.happy,
          createdAt: now,
          updatedAt: now,
        ),
      ]);
      final notifier = JournalNotifier(repo);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            journalProvider.overrideWith((_) => notifier),
          ],
          child: const MaterialApp(home: JournalInsightsScreen()),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));

      // Low-data CTA to write a new entry is visible
      expect(find.byIcon(Icons.edit_note_rounded), findsOneWidget);
      expect(find.byIcon(Icons.self_improvement_rounded), findsNothing);
    });

    testWidgets(
      'JournalInsightsScreen renders SVG legend and Exercises CTA with zero emojis when >= 3 entries',
      (tester) async {
        final now = DateTime.now();
        final repo = _MemoryJournalRepo([
          JournalEntry(
            id: 'e1',
            body: 'morning gratitude breathing peaceful',
            mood: MoodType.calm,
            createdAt: now,
            updatedAt: now,
          ),
          JournalEntry(
            id: 'e2',
            body: 'evening gratitude reflection calm',
            mood: MoodType.calm,
            createdAt: now,
            updatedAt: now,
          ),
          JournalEntry(
            id: 'e3',
            body: 'sunshine gratitude hopeful walk',
            mood: MoodType.happy,
            createdAt: now,
            updatedAt: now,
          ),
        ]);
        final notifier = JournalNotifier(repo);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              journalProvider.overrideWith((_) => notifier),
            ],
            child: const MaterialApp(home: JournalInsightsScreen()),
          ),
        );
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.byType(SvgPicture), findsWidgets);
        expect(find.byIcon(Icons.self_improvement_rounded), findsOneWidget);

        for (final textWidget in tester.widgetList<Text>(find.byType(Text))) {
          final data = textWidget.data ?? '';
          expect(
            _emojiRegex.hasMatch(data),
            isFalse,
            reason: 'Found raw emoji in JournalInsightsScreen: "$data"',
          );
        }
      },
    );
  });
}
