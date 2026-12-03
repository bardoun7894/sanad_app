import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sanad_app/core/l10n/language_provider.dart';
import 'package:sanad_app/core/theme/soft_glass_tokens.dart';
import 'package:sanad_app/features/content/models/content_models.dart';
import 'package:sanad_app/features/content/providers/content_provider.dart';
import 'package:sanad_app/features/content/screens/blog_screen.dart';
import 'package:sanad_app/features/home/widgets/promo_carousel.dart';
import 'package:sanad_app/features/therapist_portal/models/therapist_profile.dart';
import 'package:sanad_app/features/therapists/models/therapist.dart';
import 'package:sanad_app/features/therapists/providers/therapist_provider.dart';
import 'package:sanad_app/features/therapists/repositories/therapist_repository.dart';

class _FakeTherapistRepository implements TherapistRepository {
  @override
  Future<List<TherapistProfile>> getApprovedTherapists() async => const [];

  @override
  Future<TherapistProfile?> getTherapistById(String id) async => null;
}

class _StubTherapistNotifier extends TherapistNotifier {
  final List<Therapist> _initial;

  _StubTherapistNotifier(this._initial) : super(_FakeTherapistRepository()) {
    state = TherapistState(therapists: _initial, isLoading: false);
  }

  @override
  Future<void> loadTherapists() async {}
}

void main() {
  final sampleArticles = [
    ContentItem(
      id: 'a1',
      title: 'لماذا تؤجل قراراتك',
      titleEn: 'Why do you postpone your decisions until life makes them for you?',
      description: 'مقال عن تأجيل القرارات',
      descriptionEn:
          'Understanding why decision paralysis happens and gentle practical steps to move forward.',
      type: 'article',
      category: 'الحياة والنمو 🌱',
      durationMinutes: 4,
    ),
    ContentItem(
      id: 'a2',
      title: 'التشوهات المعرفية',
      titleEn: 'Discovering Cognitive Distortions: Learn About Your Common Thinking Errors',
      description: 'مقال عن العلاج المعرفي السلوكي',
      descriptionEn:
          'Identify everyday thinking patterns and reframe them with evidence-based CBT habits.',
      type: 'article',
      category: 'العلاج المعرفي السلوكي 🧩',
      durationMinutes: 6,
    ),
  ];

  const sampleTherapist = Therapist(
    id: 't1',
    name: 'Mohaned Rahma',
    nameEn: 'Mohaned Rahma',
    nameAr: 'مهند رحمة',
    title: 'Psychologist',
    titleEn: 'Psychologist',
    titleAr: 'أخصائي نفسي',
    bio: 'Clinical psychologist specializing in CBT and anxiety.',
    specialties: [Specialty.anxiety, Specialty.stress],
    sessionTypes: [SessionType.audio, SessionType.chat],
    rating: 5.0,
    reviewCount: 24,
    yearsExperience: 8,
    sessionPrice: 40,
    languages: ['Arabic', 'English'],
    qualifications: ['MSc Clinical Psychology'],
    isAvailableToday: true,
  );

  for (final size in const [Size(390, 844), Size(1024, 768)]) {
    testWidgets('BlogScreen renders editorial cards cleanly at ${size.width.toInt()}px', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            languageProvider.overrideWith(
              (_) => LanguageNotifier(initial: AppLanguage.english),
            ),
            blogProvider.overrideWith((_) async => sampleArticles),
          ],
          child: MaterialApp(
            locale: const Locale('en'),
            theme: ThemeData.light().copyWith(
              extensions: const [SoftGlassTokens.light],
            ),
            home: const BlogScreen(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Life & Growth'), findsOneWidget);
      expect(find.text('Cognitive Behavioral'), findsOneWidget);
      expect(find.text('4 min'), findsOneWidget);
      expect(find.text('Read More'), findsNWidgets(2));
      expect(find.textContaining('🌱'), findsNothing);
      expect(find.textContaining('🧩'), findsNothing);
    });

    testWidgets('PromoCarousel renders refined therapist card cleanly at ${size.width.toInt()}px', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            languageProvider.overrideWith(
              (_) => LanguageNotifier(initial: AppLanguage.english),
            ),
            therapistProvider.overrideWith(
              (_) => _StubTherapistNotifier([sampleTherapist]),
            ),
          ],
          child: MaterialApp(
            locale: const Locale('en'),
            theme: ThemeData.light().copyWith(
              extensions: const [SoftGlassTokens.light],
            ),
            home: const Scaffold(
              body: SingleChildScrollView(child: PromoCarousel()),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Featured for you'), findsOneWidget);
      // Either the therapist slide or premium slide can appear first; swipe if needed
      if (find.text('Mohaned Rahma').evaluate().isEmpty) {
        await tester.fling(
          find.byType(PageView),
          Offset(-size.width * 0.7, 0),
          1200,
        );
        await tester.pumpAndSettle();
      }

      expect(find.text('Mohaned Rahma'), findsOneWidget);
      expect(find.textContaining('Psychologist'), findsOneWidget);
      expect(find.textContaining('8+ yrs exp'), findsOneWidget);
      expect(find.text('5.0'), findsOneWidget);
      expect(find.text('Book your session'), findsOneWidget);
    });
  }
}
