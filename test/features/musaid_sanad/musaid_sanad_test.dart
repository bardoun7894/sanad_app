import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:sanad_app/core/l10n/language_provider.dart';
import 'package:sanad_app/core/providers/system_settings_provider.dart';
import 'package:sanad_app/features/admin/screens/musaid_sanad_admin_screen.dart';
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
import 'package:sanad_app/routes/app_routes.dart';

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
      final expectedChips = MusaidConfig.defaults().resolveHomeSuggestions(
        limit: 4,
      );
      expect(expectedChips.length, 4);
      for (final chip in expectedChips) {
        expect(
          find.byKey(ValueKey('musaid_home_chip_${chip.id}')),
          findsOneWidget,
        );
      }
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
      expect(copyA, contains('دايرة'));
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
    test('MusaidConfig defaults and round-trips free/premium daily chat limits and gemini-4-helium', () {
      final defaults = MusaidConfig.defaults();
      expect(defaults.freeDailyChatLimit, 7);
      expect(defaults.premiumDailyChatLimit, 15);
      expect(defaults.classifierModel, 'gemini-4-helium');
      // Default Level-1 cards start with empty sub-cards so Admin authors them freely.
      expect(defaults.suggestions.every((s) => s.subCards.isEmpty), isTrue);

      final serialized = defaults
          .copyWith(freeDailyChatLimit: 9, premiumDailyChatLimit: 25)
          .toMap();
      expect(serialized['free_daily_chat_limit'], 9);
      expect(serialized['premium_daily_chat_limit'], 25);

      final parsed = MusaidConfig.fromMap(serialized);
      expect(parsed.freeDailyChatLimit, 9);
      expect(parsed.premiumDailyChatLimit, 25);
    });

    test('MusaidSubCard 3-level tree serializes and sorts active populated cards accurately', () {
      final tree = MusaidSuggestion(
        id: 'anxiety',
        titleAr: 'قلق وتفكير زائد',
        titleEn: 'Anxiety',
        category: MusaidCategory.anxiety,
        summaryAr: 'ملخص',
        summaryEn: 'Summary',
        primaryStep: MusaidStepLibrary.breathing3Min(),
        alternativeSteps: const [],
        subCards: [
          MusaidSubCard(
            id: 'l2_b',
            titleAr: 'قلق ليلي',
            titleEn: 'Night anxiety',
            order: 1,
          ),
          MusaidSubCard(
            id: 'l2_a',
            titleAr: 'قلق عمل أو دراسة',
            titleEn: 'Work/study anxiety',
            order: 0,
            children: [
              MusaidSubCard(
                id: 'l3_empty',
                titleAr: '',
                titleEn: '',
                order: 0,
              ),
              MusaidSubCard(
                id: 'l3_1',
                titleAr: 'خوف من الفشل',
                titleEn: 'Fear of failure',
                explanationAr: 'شرح موسّع لخوف الفشل مع خطوة عملية هادئة.',
                explanationEn: 'Expanded guide for fear of failure.',
                nextStep: MusaidStepLibrary.writeInJournal(),
                order: 1,
              ),
            ],
          ),
        ],
      );

      final restored = MusaidSuggestion.fromMap(tree.toMap());
      expect(restored.activePopulatedSubCards.map((c) => c.id).toList(), [
        'l2_a',
        'l2_b',
      ]);
      // Empty Level-3 cards stay editable in Admin but are filtered out for users.
      expect(
        restored.activePopulatedSubCards.first.activePopulatedChildren
            .map((c) => c.id)
            .toList(),
        ['l3_1'],
      );
      expect(
        restored
            .activePopulatedSubCards
            .first
            .activePopulatedChildren
            .first
            .nextStep
            ?.route,
        AppRoutes.journal,
      );
    });

    testWidgets('Free-text submit opens real AI chat with user name, Musaid Sanad label, and mascot', (
      tester,
    ) async {
      final fakeService = _FakeMusaidService(
        nextResult: const MusaidChatTurnResult(
          reply: 'أهلاً يا أحمد، أنا هنا أسمعك بهدوء. خذ نفساً عميقاً.',
          usedToday: 1,
          dailyLimit: 7,
          remainingToday: 6,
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
      await tester.pump(const Duration(milliseconds: 450));

      expect(find.byKey(const ValueKey('musaid_ai_chat_window')), findsOneWidget);
      expect(find.byKey(const ValueKey('stage_ai_chat')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('musaid_ai_chat_window')),
          matching: find.byType(MusaidMascot),
        ),
        findsOneWidget,
      );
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
      expect(find.text('6/7'), findsOneWidget);
      expect(find.text('الرجوع للرئيسية'), findsOneWidget);
    });

    testWidgets('Quota exceeded renders clickable apology card that opens Sanad Support chat', (
      tester,
    ) async {
      final fakeService = _FakeMusaidService(
        nextResult: const MusaidChatTurnResult(
          quotaExceeded: true,
          usedToday: 7,
          dailyLimit: 7,
          remainingToday: 0,
        ),
      );

      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => const MusaidSanadScreen(),
          ),
          GoRoute(
            path: AppRoutes.userSupportChat,
            builder: (_, _) => const Scaffold(
              body: Center(child: Text('SUPPORT_CHAT_OPENED')),
            ),
          ),
        ],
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
          child: MaterialApp.router(routerConfig: router),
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
      await tester.pump(const Duration(milliseconds: 450));

      final quotaBanner = find.byKey(const ValueKey('musaid_chat_quota_banner'));
      expect(quotaBanner, findsOneWidget);
      expect(
        find.textContaining('فريق دعم سند ثيرابي'),
        findsAtLeastNWidgets(1),
      );
      // Client #108658 item 3: button text changed to «الرجوع للرئيسية»
      expect(find.text('الرجوع للرئيسية'), findsAtLeastNWidgets(1));
      expect(find.text('البطاقات الجاهزة مجاناً'), findsNothing);
      // Client #108659: quota banner copy must NOT print hardcoded limit numbers (7 / 15)
      expect(
        find.descendant(of: quotaBanner, matching: find.textContaining('7')),
        findsNothing,
      );
      expect(
        find.descendant(of: quotaBanner, matching: find.textContaining('15')),
        findsNothing,
      );

      // Tapping the apology card opens Sanad Support chat directly.
      await tester.tap(find.byKey(const ValueKey('musaid_quota_support_card')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('SUPPORT_CHAT_OPENED'), findsOneWidget);
    });

    testWidgets('3-level sub-card flow navigates L1 -> L2 -> L3 -> Explanation with fixed exits & 0 AI calls', (
      tester,
    ) async {
      final fakeService = _FakeMusaidService(
        nextResult: const MusaidChatTurnResult(reply: 'unused'),
      );
      final configWithTree = MusaidConfig(
        suggestions: [
          MusaidSuggestion(
            id: 'anxiety',
            titleAr: 'قلق وتفكير زائد',
            titleEn: 'Anxiety',
            category: MusaidCategory.anxiety,
            summaryAr: 'ملخص عام',
            summaryEn: 'General summary',
            primaryStep: MusaidStepLibrary.breathing3Min(),
            alternativeSteps: const [],
            subCards: [
              MusaidSubCard(
                id: 'l2_1',
                titleAr: 'تفكير متواصل في المستقبل',
                titleEn: 'Future worries',
                order: 0,
                children: [
                  MusaidSubCard(
                    id: 'l3_1',
                    titleAr: 'أشعر بضيق في الصدر الآن',
                    titleEn: 'Tight chest now',
                    explanationAr:
                        'هذا الشرح الموسّع المحفوظ للمستوى الثالث — مجاني تماماً بدون ذكاء اصطناعي.',
                    explanationEn: 'Expanded saved Level-3 explanation.',
                    nextStep: MusaidStepLibrary.grounding54321(),
                    order: 0,
                  ),
                ],
              ),
            ],
          ),
        ],
      );

      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => const MusaidSanadScreen(),
          ),
          GoRoute(
            path: AppRoutes.userSupportChat,
            builder: (_, _) => const Scaffold(
              body: Center(child: Text('SUPPORT_FROM_EXIT')),
            ),
          ),
        ],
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
              (ref) => Stream.value(configWithTree),
            ),
            musaidServiceProvider.overrideWithValue(fakeService),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Fixed exits are pinned at the bottom on Level 1
      expect(
        find.byKey(const ValueKey('musaid_pinned_fixed_exits_bar')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('musaid_exit_write_myself')), findsOneWidget);
      expect(find.byKey(const ValueKey('musaid_exit_talk_support')), findsOneWidget);

      // Tap Level 1 -> Level 2
      final l1Card = find.byKey(const ValueKey('musaid_suggestion_anxiety'));
      await tester.ensureVisible(l1Card);
      await tester.pump();
      await tester.tap(l1Card);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const ValueKey('stage_subcards_level_2')), findsOneWidget);
      expect(find.text('تفكير متواصل في المستقبل'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('musaid_pinned_fixed_exits_bar')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('musaid_exit_write_myself')), findsOneWidget);
      expect(find.byKey(const ValueKey('musaid_exit_talk_support')), findsOneWidget);

      // Tap Level 2 -> Level 3
      final l2Card = find.byKey(const ValueKey('musaid_subcard_l2_1'));
      await tester.ensureVisible(l2Card);
      await tester.pump();
      await tester.tap(l2Card);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const ValueKey('stage_subcards_level_3')), findsOneWidget);
      expect(find.text('أشعر بضيق في الصدر الآن'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('musaid_pinned_fixed_exits_bar')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('musaid_exit_write_myself')), findsOneWidget);
      expect(find.byKey(const ValueKey('musaid_exit_talk_support')), findsOneWidget);

      // Tap Level 3 -> Final Explanation Card + Next Step
      final l3Card = find.byKey(const ValueKey('musaid_subcard_l3_1'));
      await tester.ensureVisible(l3Card);
      await tester.pump();
      await tester.tap(l3Card);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.byKey(const ValueKey('stage_guidance')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('musaid_pinned_fixed_exits_bar')),
        findsOneWidget,
      );
      expect(
        find.textContaining('هذا الشرح الموسّع المحفوظ للمستوى الثالث'),
        findsOneWidget,
      );
      expect(fakeService.aiChatCalls, 0);

      // Fixed exit «أكتب بنفسي» opens dedicated AI Chat in a NEW WINDOW
      await tester.tap(find.byKey(const ValueKey('musaid_exit_write_myself')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
      expect(find.byKey(const ValueKey('musaid_ai_chat_window')), findsOneWidget);
      expect(find.byKey(const ValueKey('stage_ai_chat')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('musaid_ai_chat_window')),
          matching: find.byType(MusaidMascot),
        ),
        findsOneWidget,
      );
    });

    testWidgets('Admin quota fields wait for Firestore stream and show persisted values after reload', (
      tester,
    ) async {
      final controller = StreamController<MusaidConfig>();
      addTearDown(controller.close);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            musaidConfigProvider.overrideWith((ref) => controller.stream),
            musaidDashboardStatsProvider.overrideWith(
              (ref) async => const MusaidDashboardStats(),
            ),
            musaidRiskAlertsProvider.overrideWith(
              (ref) => Stream.value(const <MusaidRiskAlert>[]),
            ),
            musaidSuggestionStatsProvider.overrideWith(
              (ref) => Stream.value(const <String, MusaidSuggestionStat>{}),
            ),
            systemSettingsProvider.overrideWith(
              (ref) => _TestSystemSettingsNotifier(
                const AsyncValue.data(SystemSettings()),
              ),
            ),
          ],
          child: const MaterialApp(
            home: Scaffold(body: MusaidSanadAdminScreen()),
          ),
        ),
      );

      // First frame while stream is still loading — must NOT lock in defaults!
      await tester.pump();

      // Now Firestore emits the saved values (9 and 18).
      controller.add(
        MusaidConfig.defaults().copyWith(
          freeDailyChatLimit: 9,
          premiumDailyChatLimit: 18,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      final freeField = tester.widget<TextField>(
        find.byKey(const ValueKey('admin_free_chat_limit_field')),
      );
      final premiumField = tester.widget<TextField>(
        find.byKey(const ValueKey('admin_premium_chat_limit_field')),
      );
      expect(freeField.controller?.text, '9');
      expect(premiumField.controller?.text, '18');
    });

    testWidgets('Admin quota save calls merge-only saveQuotaSettings including 0 free limit', (
      tester,
    ) async {
      final fakeService = _FakeMusaidService(
        nextResult: const MusaidChatTurnResult(reply: 'unused'),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            musaidServiceProvider.overrideWithValue(fakeService),
            musaidConfigProvider.overrideWith(
              (ref) => Stream.value(MusaidConfig.defaults()),
            ),
            musaidDashboardStatsProvider.overrideWith(
              (ref) async => const MusaidDashboardStats(),
            ),
            musaidRiskAlertsProvider.overrideWith(
              (ref) => Stream.value(const <MusaidRiskAlert>[]),
            ),
            musaidSuggestionStatsProvider.overrideWith(
              (ref) => Stream.value(const <String, MusaidSuggestionStat>{}),
            ),
            systemSettingsProvider.overrideWith(
              (ref) => _TestSystemSettingsNotifier(
                const AsyncValue.data(SystemSettings()),
              ),
            ),
          ],
          child: const MaterialApp(
            home: Scaffold(body: MusaidSanadAdminScreen()),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      final freeFinder = find.byKey(const ValueKey('admin_free_chat_limit_field'));
      final premiumFinder = find.byKey(const ValueKey('admin_premium_chat_limit_field'));
      await tester.ensureVisible(freeFinder);
      await tester.enterText(freeFinder, '0');
      await tester.enterText(premiumFinder, '22');

      final saveBtn = find.text('حفظ الإعدادات');
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(fakeService.saveConfigCalls, 0);
      expect(fakeService.saveQuotaCalls, 1);
      expect(fakeService.lastSavedFreeChatLimit, 0);
      expect(fakeService.lastSavedPremiumChatLimit, 22);
    });

    testWidgets(
      'Admin screen displays live system_settings/ai_config model instead of hardcoded text',
      (tester) async {
        final modelController = StreamController<String>();
        addTearDown(modelController.close);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              musaidActiveAiModelProvider.overrideWith(
                (ref) => modelController.stream,
              ),
              musaidConfigProvider.overrideWith(
                (ref) => Stream.value(MusaidConfig.defaults()),
              ),
              musaidDashboardStatsProvider.overrideWith(
                (ref) async => const MusaidDashboardStats(),
              ),
              musaidRiskAlertsProvider.overrideWith(
                (ref) => Stream.value(const <MusaidRiskAlert>[]),
              ),
              musaidSuggestionStatsProvider.overrideWith(
                (ref) => Stream.value(const <String, MusaidSuggestionStat>{}),
              ),
              systemSettingsProvider.overrideWith(
                (ref) => _TestSystemSettingsNotifier(
                  const AsyncValue.data(SystemSettings()),
                ),
              ),
            ],
            child: const MaterialApp(
              home: Scaffold(body: MusaidSanadAdminScreen()),
            ),
          ),
        );
        await tester.pump();

        final modelFinder = find.byKey(
          const ValueKey('admin_musaid_active_ai_model'),
        );
        expect(modelFinder, findsOneWidget);
        expect(tester.widget<Text>(modelFinder).data, 'gemini-4-helium');

        modelController.add('gemini-4-hydrogen');
        await tester.pump();
        expect(tester.widget<Text>(modelFinder).data, 'gemini-4-hydrogen');
      },
    );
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
  int aiChatCalls = 0;
  int saveConfigCalls = 0;
  int saveQuotaCalls = 0;
  int? lastSavedFreeChatLimit;
  int? lastSavedPremiumChatLimit;

  _FakeMusaidService({required this.nextResult});

  @override
  Future<void> saveConfig(MusaidConfig config) async {
    saveConfigCalls++;
  }

  @override
  Future<void> saveQuotaSettings({
    required int freeDailyAiLimit,
    required int premiumDailyAiLimit,
    required int freeDailyChatLimit,
    required int premiumDailyChatLimit,
    required double monthlyCostCapUsd,
  }) async {
    saveQuotaCalls++;
    lastSavedFreeChatLimit = freeDailyChatLimit;
    lastSavedPremiumChatLimit = premiumDailyChatLimit;
  }

  @override
  Future<int> getDailyChatUsageCount(String? userId) async => 0;

  @override
  Future<void> logConversionClick(String target) async {}

  @override
  Future<MusaidGuidanceResult> resolveSubCardLeaf({
    required MusaidSuggestion parentSuggestion,
    required MusaidSubCard leafCard,
    required MusaidConfig config,
    required String? userId,
    String? locale,
  }) async {
    return MusaidGuidanceResult(
      category: parentSuggestion.category,
      source: MusaidResolutionSource.suggestion,
      suggestionId: parentSuggestion.id,
      summaryAr: leafCard.explanation(true),
      summaryEn: leafCard.explanation(false),
      primaryStep: leafCard.nextStep ?? parentSuggestion.primaryStep,
      alternatives: parentSuggestion.alternativeSteps,
    );
  }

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
    aiChatCalls++;
    return nextResult;
  }

  @override
  noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

