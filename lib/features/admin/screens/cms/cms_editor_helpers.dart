import '../../models/cms_models.dart';

/// Reusable bilingual CMS template that prefills structured Arabic & English
/// content in the Admin CMS editor with one click.
class CmsContentTemplate {
  final String id;
  final String labelAr;
  final String labelEn;
  final ContentType type;
  final String titleAr;
  final String titleEn;
  final String categoryAr;
  final String categoryEn;
  final List<String> tagsEn;
  final List<String> moodTags;
  final String bodyAr;
  final String bodyEn;

  const CmsContentTemplate({
    required this.id,
    required this.labelAr,
    required this.labelEn,
    required this.type,
    required this.titleAr,
    required this.titleEn,
    required this.categoryAr,
    required this.categoryEn,
    required this.tagsEn,
    required this.moodTags,
    required this.bodyAr,
    required this.bodyEn,
  });
}

const List<CmsContentTemplate> kCmsContentTemplates = [
  CmsContentTemplate(
    id: 'article_mental_health',
    labelAr: 'قالب مقال نفسي',
    labelEn: 'Mental Health Article',
    type: ContentType.article,
    titleAr: 'كيف تتعامل مع القلق اليومي بهدوء؟',
    titleEn: 'How to Manage Daily Anxiety Calmly',
    categoryAr: 'القلق والتوتر',
    categoryEn: 'Anxiety',
    tagsEn: ['anxiety', 'calm', 'self-care'],
    moodTags: ['anxious', 'calm'],
    bodyAr: '''## مقدمة سريعة
اشرح الفكرة الرئيسية بلغة دافئة وواضحة خلال سطرين.

## أبرز العلامات التي نلاحظها
1. تسارع الأفكار قبل النوم أو أثناء الضغط.
2. صعوبة التركيز أو التوتر الجسدي المستمر.

## خطوات عملية يمكنك تجربتها اليوم
1. خصص 3 دقائق لتنفس بطيء وعميق.
2. دوّن الفكرة التي تقلقك وقسّمها إلى خطوة صغيرة قابلة للتنفيذ.

> تذكير: خطوة صغيرة ثابتة كل يوم تصنع فرقاً حقيقياً في صحتك النفسية.''',
    bodyEn: '''## Quick Overview
Introduce the core concept in two warm, clear sentences.

## Common Signs to Notice
1. Racing thoughts under stress or before sleep.
2. Mental fatigue or persistent tension.

## Practical Steps to Try Today
1. Take 3 minutes for slow, grounded breathing.
2. Write down the top worry and break it into one tiny next step.

> Reminder: Small consistent steps create lasting emotional balance.''',
  ),
  CmsContentTemplate(
    id: 'exercise_practical',
    labelAr: 'قالب تمرين عملي',
    labelEn: 'Practical Exercise',
    type: ContentType.exercise,
    titleAr: 'تمرين التأريض الحسي 5-4-3-2-1',
    titleEn: '5-4-3-2-1 Sensory Grounding Exercise',
    categoryAr: 'تمارين الاسترخاء',
    categoryEn: 'Mindfulness',
    tagsEn: ['grounding', 'breathing', 'stress relief'],
    moodTags: ['anxious', 'tired', 'calm'],
    bodyAr: '''## الهدف من التمرين
إعادة الذهن إلى اللحظة الحالية وتخفيف التوتر خلال 3 دقائق.

## خطوات التطبيق
1. **5 أشياء تراها** من حولك بهدوء.
2. **4 أشياء تلمسها** واشعر بملمسها.
3. **3 أصوات تسمعها** في المكان.
4. **شيئان تشمّهما** أو تتذكر رائحتهما.
5. **شيء واحد تتذوقه** أو تأخذ معه نفساً عميقاً.

> بعد الانتهاء: لاحظ كيف أصبح تنفسك أبطأ وأكثر هدوءاً.''',
    bodyEn: '''## Exercise Goal
Bring your mind back to the present moment and ease tension in 3 minutes.

## Step-by-Step Guide
1. **5 things you can see** around you.
2. **4 things you can feel** physically.
3. **3 sounds you can hear** nearby.
4. **2 scents you notice** or recall.
5. **1 slow deep breath** to anchor your body.

> Reflection: Notice how your breathing feels calmer right now.''',
  ),
  CmsContentTemplate(
    id: 'video_guided',
    labelAr: 'قالب فيديو إرشادي',
    labelEn: 'Guided Video Post',
    type: ContentType.video,
    titleAr: 'جلسة إرشادية قصيرة لتهدئة التوتر',
    titleEn: 'Short Guided Session for Stress Relief',
    categoryAr: 'إرشاد مرئي',
    categoryEn: 'Guided Video',
    tagsEn: ['video', 'guided', 'relaxation'],
    moodTags: ['sad', 'anxious', 'calm'],
    bodyAr: '''## ملخص الفيديو
شرح مختصر لمحتوى الجلسة المرئية ومن يستفيد منها.

## أهم النقاط المستفادة
1. النقطة الأولى.
2. النقطة الثانية.

## سؤال للتأمل بعد المشاهدة
ما الفكرة الواحدة التي ستطبقها اليوم بعد مشاهدة هذا المقطع؟''',
    bodyEn: '''## Video Summary
Brief overview of this guided video and who it helps most.

## Key Takeaways
1. First takeaway.
2. Second takeaway.

## Reflection Prompt
What is one simple idea you will practice today after watching?''',
  ),
];

/// Normalizes Arabic & English titles for duplicate detection
/// (trims whitespace, strips Arabic diacritics, lowercases, and unifies
/// Arabic alef/hamza/yaa/ta-marbuta).
String normalizeCmsTitle(String raw) {
  final stripped = raw.replaceAll(RegExp(r'[\u064B-\u065F\u0670]'), '');
  final collapsed = stripped
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r'\s+'), ' ');
  return collapsed
      .replaceAll(RegExp(r'[أإآ]'), 'ا')
      .replaceAll('ة', 'ه')
      .replaceAll('ى', 'ي');
}

/// Returns existing CMS items whose normalized Arabic or English title matches
/// the candidate title (ignoring [excludeId] when editing an existing item).
List<AppContent> findDuplicateContentTitles(
  List<AppContent> existing, {
  required String titleAr,
  required String titleEn,
  String? excludeId,
}) {
  final normAr = normalizeCmsTitle(titleAr);
  final normEn = normalizeCmsTitle(titleEn);
  if (normAr.isEmpty && normEn.isEmpty) return const [];

  return existing.where((item) {
    if (excludeId != null && excludeId.isNotEmpty && item.id == excludeId) {
      return false;
    }
    final itemAr = normalizeCmsTitle(item.title);
    final itemEn = normalizeCmsTitle(item.titleEn);
    final arMatch = normAr.isNotEmpty && itemAr.isNotEmpty && itemAr == normAr;
    final enMatch = normEn.isNotEmpty && itemEn.isNotEmpty && itemEn == normEn;
    return arMatch || enMatch;
  }).toList();
}

class CmsReadinessItem {
  final String key;
  final String labelAr;
  final String labelEn;
  final bool passed;
  final bool requiredForPublish;

  const CmsReadinessItem({
    required this.key,
    required this.labelAr,
    required this.labelEn,
    required this.passed,
    this.requiredForPublish = false,
  });
}

class CmsReadinessReport {
  final List<CmsReadinessItem> items;

  const CmsReadinessReport(this.items);

  int get passedCount => items.where((i) => i.passed).length;
  int get totalCount => items.length;
  bool get allPassed => passedCount == totalCount;
}

/// Evaluates the 5-item Pre-Publish Readiness Checklist inside the CMS editor.
CmsReadinessReport evaluateCmsReadiness({
  required String titleAr,
  required String categoryAr,
  required String categoryEn,
  required String bodyAr,
  required Set<String> moodTags,
  required bool hasDuplicateTitle,
}) {
  final hasTitleAndCat =
      titleAr.trim().isNotEmpty && categoryAr.trim().isNotEmpty;
  final hasSubstantialBody = bodyAr.trim().length >= 40;
  final hasEnglishCategory = categoryEn.trim().isNotEmpty;
  final hasMoodTags = moodTags.isNotEmpty;

  return CmsReadinessReport([
    CmsReadinessItem(
      key: 'title_category',
      labelAr: 'العنوان والتصنيف بالعربية مكتملان',
      labelEn: 'Arabic title & category filled',
      passed: hasTitleAndCat,
      requiredForPublish: true,
    ),
    CmsReadinessItem(
      key: 'body_length',
      labelAr: 'نص المحتوى لا يقل عن 40 حرفاً',
      labelEn: 'Body text is at least 40 characters',
      passed: hasSubstantialBody,
    ),
    CmsReadinessItem(
      key: 'no_duplicate',
      labelAr: 'لا يوجد عنوان مكرر في قاعدة البيانات',
      labelEn: 'No duplicate title detected',
      passed: !hasDuplicateTitle,
    ),
    CmsReadinessItem(
      key: 'mood_tags',
      labelAr: 'تحديد وسم مزاج واحد على الأقل للتخصيص',
      labelEn: 'At least 1 mood tag selected',
      passed: hasMoodTags,
    ),
    CmsReadinessItem(
      key: 'en_tag',
      labelAr: 'تعبئة الوسم بالإنجليزية (EN Tag)',
      labelEn: 'English category/tag filled',
      passed: hasEnglishCategory,
    ),
  ]);
}
