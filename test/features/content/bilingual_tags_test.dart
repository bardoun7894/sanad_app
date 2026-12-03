import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sanad_app/features/content/models/content_models.dart';

void main() {
  group('Spec 011 — Bilingual Content Tags & Categories', () {
    test('fromJson parses category_en and tags_en cleanly', () {
      final item = ContentItem.fromJson({
        'id': 'art-1',
        'title': 'التنفس العميق',
        'title_en': 'Deep Breathing',
        'description': 'وصف',
        'type': 'exercise',
        'category': 'تمارين التنفس',
        'category_en': 'Breathing',
        'tags_en': ['calm', 'stress relief'],
      });

      expect(item.category, 'تمارين التنفس');
      expect(item.categoryEn, 'Breathing');
      expect(item.tagsEn, ['calm', 'stress relief']);
      expect(item.localizedCategoryForLocale('en'), 'Breathing');
      expect(item.localizedCategoryForLocale('ar'), 'تمارين التنفس');
      expect(item.localizedTagsForLocale('en'), ['calm', 'stress relief']);
    });

    test('legacy Arabic categories fall back to curated English tags when category_en is empty', () {
      final legacy = ContentItem(
        id: 'art-legacy',
        title: 'العلاقات',
        description: 'مقال',
        type: 'article',
        category: 'العلاقات والتواصل',
      );

      expect(
        legacy.localizedCategoryForLocale('en'),
        'Relationships & Communication',
      );
      expect(legacy.localizedCategoryForLocale('ar'), 'العلاقات والتواصل');
    });

    test('unknown legacy Arabic category falls back safely without crashing', () {
      final legacy = ContentItem(
        id: 'art-custom',
        title: 'موضوع خاص',
        description: 'مقال',
        type: 'article',
        category: 'وسم مخصص',
      );

      expect(legacy.localizedCategoryForLocale('en'), 'وسم مخصص');
      expect(legacy.localizedCategoryForLocale('ar'), 'وسم مخصص');
    });

    testWidgets('localizedCategory(context) respects active widget locale', (
      tester,
    ) async {
      final item = ContentItem(
        id: 'ex-1',
        title: 'تأمل',
        description: 'وصف',
        type: 'exercise',
        category: 'التأمل والاسترخاء',
        categoryEn: 'Mindfulness',
      );

      String? rendered;
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          home: Builder(
            builder: (ctx) {
              rendered = item.localizedCategory(ctx);
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      expect(rendered, 'Mindfulness');
    });

    test('strips stray emojis from categories before translating', () {
      final growth = ContentItem(
        id: 'art-growth',
        title: 'لماذا تؤجل قراراتك',
        titleEn: 'Why do you postpone your decisions?',
        description: 'مقال عن تأجيل القرارات',
        type: 'article',
        category: 'الحياة والنمو 🌱',
      );
      final cbt = ContentItem(
        id: 'art-cbt',
        title: 'التشوهات المعرفية',
        titleEn: 'Discovering Cognitive Distortions',
        description: 'مقال عن العلاج المعرفي السلوكي',
        type: 'article',
        category: 'العلاج المعرفي السلوكي 🧩',
      );

      expect(growth.localizedCategoryForLocale('en'), 'Life & Growth');
      expect(growth.localizedCategoryForLocale('ar'), 'الحياة والنمو');
      expect(cbt.localizedCategoryForLocale('en'), 'Cognitive Behavioral');
      expect(cbt.localizedCategoryForLocale('ar'), 'العلاج المعرفي السلوكي');
    });
  });
}
