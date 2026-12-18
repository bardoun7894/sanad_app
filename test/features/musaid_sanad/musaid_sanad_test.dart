import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sanad_app/core/l10n/language_provider.dart';
import 'package:sanad_app/core/providers/system_settings_provider.dart';
import 'package:sanad_app/features/auth/models/auth_user.dart';
import 'package:sanad_app/features/auth/providers/auth_provider.dart';
import 'package:sanad_app/features/musaid_sanad/models/musaid_models.dart';
import 'package:sanad_app/features/musaid_sanad/providers/musaid_provider.dart';
import 'package:sanad_app/features/musaid_sanad/screens/musaid_sanad_screen.dart';
import 'package:sanad_app/features/musaid_sanad/services/musaid_local_matcher.dart';
import 'package:sanad_app/features/musaid_sanad/services/musaid_service.dart';
import 'package:sanad_app/features/musaid_sanad/widgets/musaid_home_card.dart';
import 'package:sanad_app/features/musaid_sanad/widgets/musaid_mascot.dart';
import 'package:sanad_app/features/musaid_sanad/widgets/musaid_safety_view.dart';
import 'package:sanad_app/features/profile/models/user_profile.dart';
import 'package:sanad_app/features/profile/providers/profile_provider.dart';
import 'package:sanad_app/features/subscription/providers/subscription_provider.dart';

class _TestLanguageNotifier extends StateNotifier<LanguageState>
    implements LanguageNotifier {
  _TestLanguageNotifier(super.state);

  @override
  noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _TestProfileNotifier extends StateNotifier<ProfileState>
    implements ProfileNotifier {
  _TestProfileNotifier(super.state);

  @override
  noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _TestSystemSettingsNotifier
    extends StateNotifier<AsyncValue<SystemSettings>>
    implements SystemSettingsNotifier {
  _TestSystemSettingsNotifier(super.state);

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
    testWidgets('MusaidSanadHomeCard renders NO mascot on Home screen and adapts female phrasing', (
      tester,
    ) async {
      final femaleProfile = UserProfile(
        id: 'u_f',
        name: 'سارة',
        email: 'sara@example.com',
        gender: 'female',
        createdAt: DateTime(2026, 12, 16),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            languageProvider.overrideWith(
              (ref) => _TestLanguageNotifier(LanguageState.arabic()),
            ),
            profileProvider.overrideWith(
              (ref) => _TestProfileNotifier(ProfileState(user: femaleProfile)),
            ),
            musaidConfigProvider.overrideWith(
              (ref) => Stream.value(MusaidConfig.defaults()),
            ),
            systemSettingsProvider.overrideWith(
              (ref) => _TestSystemSettingsNotifier(
                const AsyncValue.data(SystemSettings()),
              ),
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
      expect(find.textContaining('محتاجة هسي'), findsAtLeastNWidgets(1));
      expect(find.byKey(const ValueKey('musaid_home_chip_anxiety')), findsOneWidget);
      expect(find.byKey(const ValueKey('musaid_home_chip_sleep')), findsOneWidget);
      expect(find.byKey(const ValueKey('musaid_home_chip_relationships')), findsOneWidget);
      expect(find.byKey(const ValueKey('musaid_home_chip_loneliness')), findsOneWidget);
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

  group('Musaid Sanad Spec 013 — Personalization, Scheduling, 7-Day Plan & A/B Copy', () {
    test('MusaidGenderText adapts Sudanese/Arabic copy only for female profiles', () {
      const sample = 'قلقان وما قادر أنوم — أنت ما براك';
      expect(MusaidGenderText.adapt(sample, gender: 'male'), sample);
      expect(MusaidGenderText.adapt(sample, gender: null), sample);
      expect(
        MusaidGenderText.adapt(sample, gender: 'female'),
        'قلقانة وما قادرة أنوم — أنتِ ما براكِ',
      );
      expect(
        MusaidGenderText.adapt('شنو محتاج هسي؟', gender: 'أنثى'),
        'شنو محتاجة هسي؟',
      );
    });

    test('MusaidConfig.isVisibleAt honors displaySchedule and enabled flag', () {
      final base = MusaidConfig.defaults();
      expect(
        base.copyWith(enabled: false).isVisibleAt(DateTime(2026, 12, 16, 10)),
        isFalse,
      );
      final morningOnly = base.copyWith(displaySchedule: 'morning');
      expect(morningOnly.isVisibleAt(DateTime(2026, 12, 16, 9)), isTrue);
      expect(morningOnly.isVisibleAt(DateTime(2026, 12, 16, 22)), isFalse);

      final nightOnly = base.copyWith(displaySchedule: 'night');
      expect(nightOnly.isVisibleAt(DateTime(2026, 12, 16, 23)), isTrue);
      expect(nightOnly.isVisibleAt(DateTime(2026, 12, 16, 2)), isTrue);
      expect(nightOnly.isVisibleAt(DateTime(2026, 12, 16, 12)), isFalse);
    });

    test('MusaidConfig.resolveHomeSuggestions boosts sleep at night and stress/anxiety in exams', () {
      final base = MusaidConfig.defaults();

      final nightPills = base.resolveHomeSuggestions(
        now: DateTime(2026, 12, 16, 23, 0),
      );
      expect(nightPills.length, 4);
      expect(nightPills.first.id, 'sleep');

      final examConfig = base.copyWith(seasonalTag: 'exams');
      final examPills = examConfig.resolveHomeSuggestions(
        now: DateTime(2026, 12, 16, 10, 0),
      );
      expect(examPills.length, 4);
      expect(examPills.first.id, 'stress');
      expect(examPills[1].id, 'anxiety');
    });

    test('MusaidWeeklyPlan returns 7 ordered days with real app routes for every category', () {
      for (final category in MusaidCategory.values) {
        final plan = MusaidWeeklyPlan.forCategory(category);
        expect(plan.length, 7);
        for (var i = 0; i < 7; i++) {
          expect(plan[i].day, i + 1);
          expect(plan[i].route.startsWith('/'), isTrue);
          expect(plan[i].title(true), isNotEmpty);
          expect(plan[i].title(false), isNotEmpty);
        }
      }
    });

    test('MusaidConversionCopy differentiates A/B variants and adapts for female users', () {
      final copyA = MusaidConversionCopy.postExercisePrompt(
        variant: 'A',
        isArabic: true,
        gender: 'female',
      );
      final copyB = MusaidConversionCopy.postExercisePrompt(
        variant: 'B',
        isArabic: true,
        gender: 'female',
      );
      expect(copyA, contains('عايزة'));
      expect(copyB, isNot(equals(copyA)));
      expect(
        MusaidConversionCopy.ctaLabel(variant: 'A', isArabic: true),
        isNot(equals(MusaidConversionCopy.ctaLabel(variant: 'B', isArabic: true))),
      );
    });

    test('MusaidSuggestionStat calculates helpfulRate accurately', () {
      const empty = MusaidSuggestionStat(suggestionId: 'anxiety');
      expect(empty.helpfulRate, isNull);

      const stat = MusaidSuggestionStat(
        suggestionId: 'sleep',
        clicks: 20,
        helpfulYes: 3,
        helpfulNo: 1,
      );
      expect(stat.totalFeedback, 4);
      expect(stat.helpfulRate, 75.0);
    });
  });

  group('Musaid Sanad Real AI Free-Text Chat', () {
    test('MusaidConfig defaults and round-trips free/premium daily chat limits and gemini-4-hydrogen', () {
      final defaults = MusaidConfig.defaults();
      expect(defaults.freeDailyChatLimit, 5);
      expect(defaults.premiumDailyChatLimit, 20);
      expect(defaults.classifierModel, 'gemini-4-hydrogen');

      final serialized = defaults
          .copyWith(freeDailyChatLimit: 7, premiumDailyChatLimit: 30)
          .toMap();
      expect(serialized['free_daily_chat_limit'], 7);
      expect(serialized['premium_daily_chat_limit'], 30);

      final parsed = MusaidConfig.fromMap(serialized);
      expect(parsed.freeDailyChatLimit, 7);
      expect(parsed.premiumDailyChatLimit, 30);
    });

    testWidgets('Free-text submit opens real AI chat with user name, Musaid Sanad label, and mascot', (
      tester,
    ) async {
      final fakeService = _FakeMusaidService(
        nextResult: const MusaidChatTurnResult(
          reply: 'أهلاً يا أحمد، أنا هنا أسمعك بهدوء. خذ نفساً عميقاً.',
          usedToday: 1,
          dailyLimit: 5,
          remainingToday: 4,
          model: 'gemini-4-hydrogen',
        ),
      );
      final user = AuthUser(
        uid: 'u_ahmed',
        email: 'ahmed@example.com',
        displayName: 'أحمد',
        createdAt: DateTime(2026, 12, 18),
        provider: AuthProvider.email,
      );
      final profile = UserProfile(
        id: 'u_ahmed',
        name: 'أحمد',
        email: 'ahmed@example.com',
        createdAt: DateTime(2026, 12, 18),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            languageProvider.overrideWith(
              (ref) => _TestLanguageNotifier(LanguageState.arabic()),
            ),
            authProvider.overrideWith(
              (ref) => _TestAuthNotifier(
                AuthState(status: AuthStatus.authenticated, user: user),
              ),
            ),
            profileProvider.overrideWith(
              (ref) => _TestProfileNotifier(ProfileState(user: profile)),
            ),
            isPremiumProvider.overrideWithValue(false),
            musaidConfigProvider.overrideWith(
              (ref) => Stream.value(MusaidConfig.defaults()),
            ),
            musaidServiceProvider.overrideWithValue(fakeService),
          ],
          child: const MaterialApp(home: MusaidSanadScreen()),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      await tester.enterText(
        find.byKey(const ValueKey('musaid_free_text_field')),
        'كيف أتغلب على التوتر قبل الامتحان؟',
      );
      await tester.tap(find.byKey(const ValueKey('musaid_send_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.byKey(const ValueKey('stage_ai_chat')), findsOneWidget);
      expect(find.byType(MusaidMascot), findsOneWidget);
      expect(find.text('أحمد'), findsOneWidget);
      expect(find.text('مساعد سند'), findsAtLeastNWidgets(2));
      expect(
        find.text('كيف أتغلب على التوتر قبل الامتحان؟'),
        findsOneWidget,
      );
      expect(
        find.textContaining('أهلاً يا أحمد'),
        findsOneWidget,
      );
      expect(find.text('4/5'), findsOneWidget);
    });

    testWidgets('Quota exceeded renders quota banner with free quick cards CTA', (
      tester,
    ) async {
      final fakeService = _FakeMusaidService(
        nextResult: const MusaidChatTurnResult(
          quotaExceeded: true,
          usedToday: 5,
          dailyLimit: 5,
          remainingToday: 0,
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            languageProvider.overrideWith(
              (ref) => _TestLanguageNotifier(LanguageState.arabic()),
            ),
            authProvider.overrideWith(
              (ref) => _TestAuthNotifier(const AuthState()),
            ),
            profileProvider.overrideWith(
              (ref) => _TestProfileNotifier(const ProfileState()),
            ),
            isPremiumProvider.overrideWithValue(false),
            musaidConfigProvider.overrideWith(
              (ref) => Stream.value(MusaidConfig.defaults()),
            ),
            musaidServiceProvider.overrideWithValue(fakeService),
          ],
          child: const MaterialApp(home: MusaidSanadScreen()),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      await tester.enterText(
        find.byKey(const ValueKey('musaid_free_text_field')),
        'مرحبا',
      );
      await tester.tap(find.byKey(const ValueKey('musaid_send_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(
        find.byKey(const ValueKey('musaid_chat_quota_banner')),
        findsOneWidget,
      );
      expect(find.text('البطاقات الجاهزة مجاناً'), findsOneWidget);
      expect(find.text('ترقية لبريميوم'), findsOneWidget);
    });
  });
}

class _TestAuthNotifier extends StateNotifier<AuthState>
    implements AuthNotifier {
  _TestAuthNotifier(super.state);

  @override
  noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeMusaidService implements MusaidService {
  final MusaidChatTurnResult nextResult;

  _FakeMusaidService({required this.nextResult});

  @override
  Future<int> getDailyChatUsageCount(String? userId) async => 0;

  @override
  Future<MusaidChatTurnResult> sendFreeTextChatMessage({
    required String rawInput,
    required List<MusaidChatMessage> history,
    required MusaidConfig config,
    required String? userId,
    required String userName,
    required bool isPremium,
    required bool isArabic,
  }) async {
    return nextResult;
  }

  @override
  noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

