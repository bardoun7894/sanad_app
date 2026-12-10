import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sanad_app/core/l10n/language_provider.dart';
import 'package:sanad_app/core/theme/soft_glass_tokens.dart';
import 'package:sanad_app/features/content/models/content_models.dart';
import 'package:sanad_app/features/content/providers/content_provider.dart';
import 'package:sanad_app/features/content/screens/all_content_screen.dart';
import 'package:sanad_app/features/content/screens/exercises_screen.dart';
import 'package:sanad_app/features/content/screens/podcast_screen.dart';
import 'package:sanad_app/features/home/widgets/home_content_cards.dart';
import 'package:sanad_app/features/home/widgets/session_card.dart';
import 'package:sanad_app/features/therapists/models/therapist.dart';
import 'package:sanad_app/features/therapists/widgets/therapist_card.dart';

void main() {
  final sampleExercise = ContentItem(
    id: 'ex1',
    title: 'تنفس عميق',
    titleEn: '4-7-8 Calming Breathwork',
    description: 'تمرين لتهدئة الأعصاب',
    descriptionEn: 'A gentle guided breathing cycle to release nervous tension.',
    type: 'exercise',
    category: 'الحياة والنمو 🌱',
    durationMinutes: 5,
    createdAt: DateTime(2026, 12, 3),
  );

  final sampleEpisode = ContentItem(
    id: 'pod1',
    title: 'حديث هادئ',
    titleEn: 'Overcoming Overthinking Before Sleep',
    description: 'حلقة عن التفكير الزائد',
    descriptionEn: 'Practical cognitive shifts for calmer nights.',
    type: 'podcast',
    category: 'العلاج المعرفي السلوكي 🧩',
    durationMinutes: 14,
    createdAt: DateTime(2026, 12, 3),
  );

  const sampleTherapist = Therapist(
    id: 't1',
    name: 'Dr. Sara Mansour',
    nameEn: 'Dr. Sara Mansour',
    nameAr: 'د. سارة منصور',
    title: 'Clinical Psychologist',
    titleEn: 'Clinical Psychologist',
    titleAr: 'أخصائية نفسية',
    bio: 'CBT and trauma-informed specialist.',
    specialties: [Specialty.anxiety, Specialty.stress],
    sessionTypes: [SessionType.audio, SessionType.chat],
    rating: 4.9,
    reviewCount: 18,
    yearsExperience: 7,
    sessionPrice: 40,
    languages: ['Arabic', 'English'],
    qualifications: ['PhD Clinical Psychology'],
    isAvailableToday: true,
    nextAvailable: 'Today, 4:00 PM',
  );

  final sampleAllProvider = FutureProvider<List<ContentItem>>(
    (_) async => [sampleExercise, sampleEpisode],
  );

  Widget wrap(Widget child, {List<Override> overrides = const []}) {
    return ProviderScope(
      key: UniqueKey(),
      overrides: [
        languageProvider.overrideWith(
          (_) => LanguageNotifier(initial: AppLanguage.english),
        ),
        ...overrides,
      ],
      child: MaterialApp(
        locale: const Locale('en'),
        theme: ThemeData.light().copyWith(
          extensions: const [SoftGlassTokens.light],
        ),
        home: child,
      ),
    );
  }

  for (final size in const [Size(390, 844), Size(1024, 768)]) {
    testWidgets('Home cards & TherapistCard render cleanly at ${size.width.toInt()}px', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        wrap(
          Scaffold(
            body: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  HomeContentSectionHeader(
                    icon: Icons.auto_awesome_rounded,
                    iconColor: Colors.teal,
                    title: 'Recommended for you',
                    isDark: false,
                  ),
                  HomeContentSectionHeader(
                    icon: Icons.article_rounded,
                    iconColor: Colors.orange,
                    title: 'Blog',
                    viewAllLabel: 'View All',
                    onViewAll: () {},
                    isDark: false,
                  ),
                  SizedBox(
                    height: 214,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        HomeContentPreviewCard(
                          item: sampleExercise,
                          width: 248,
                          onTap: () {},
                          isDark: false,
                        ),
                      ],
                    ),
                  ),
                  HomeBookTherapistCard(
                    title: 'Book your session',
                    subtitle: 'Connect with a verified specialist today',
                    buttonText: 'Book Now',
                    isDark: false,
                    onTap: () {},
                  ),
                  const SessionCard(
                    title: 'Upcoming Session',
                    dateTime: 'Tomorrow • 5:00 PM',
                    therapistName: 'Dr. Sara Mansour',
                    sessionType: 'video',
                  ),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: TherapistCard(
                      therapist: sampleTherapist,
                      onTap: () {},
                      onBookNow: () {},
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: TherapistCardCompact(
                      therapist: sampleTherapist,
                      onTap: () {},
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Life & Growth'), findsOneWidget);
      expect(find.text('5 min'), findsOneWidget);
      expect(find.textContaining('🌱'), findsNothing);
      expect(find.text('View All'), findsOneWidget);
      expect(find.text('Dr. Sara Mansour'), findsNWidgets(3));
    });

    testWidgets('Exercises, Podcast & AllContent screens render cleanly at ${size.width.toInt()}px', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        wrap(
          const ExercisesScreen(),
          overrides: [
            exercisesProvider.overrideWith((_) async => [sampleExercise]),
          ],
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));

      expect(find.text('4-7-8 Calming Breathwork'), findsOneWidget);
      expect(find.text('Life & Growth'), findsOneWidget);
      expect(find.text('5 min'), findsOneWidget);
      expect(find.textContaining('🌱'), findsNothing);

      await tester.pumpWidget(
        wrap(
          const PodcastScreen(),
          overrides: [
            podcastProvider.overrideWith((_) async => [sampleEpisode]),
          ],
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));

      expect(find.text('Overcoming Overthinking Before Sleep'), findsOneWidget);
      expect(find.text('Cognitive Behavioral'), findsOneWidget);
      expect(find.text('14 min'), findsOneWidget);
      expect(find.textContaining('🧩'), findsNothing);

      await tester.pumpWidget(
        wrap(
          AllContentScreen(
            title: 'Sanad Tube',
            icon: Icons.play_circle_rounded,
            iconColor: Colors.teal,
            provider: sampleAllProvider,
            showPlayIcon: true,
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));

      expect(find.text('Sanad Tube'), findsOneWidget);
      expect(find.text('Dec 3, 2026'), findsNWidgets(2));
    });
  }
}
