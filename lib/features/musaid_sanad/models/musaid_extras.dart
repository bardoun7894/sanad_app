import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../routes/app_routes.dart';
import 'musaid_models.dart';

/// Adapts Sudanese/Arabic copy when the user's profile explicitly records female gender.
class MusaidGenderText {
  const MusaidGenderText._();

  static bool isFemale(String? gender) {
    if (gender == null) return false;
    final g = gender.trim().toLowerCase();
    return g == 'female' || g == 'f' || g == 'أنثى' || g == 'انثى';
  }

  /// Gently adapts common Sudanese/Arabic masculine forms to feminine forms when [gender] is female.
  static String adapt(String text, {String? gender}) {
    if (!isFemale(gender) || text.isEmpty) return text;
    var out = text;
    const replacements = <String, String>{
      'قلقان': 'قلقانة',
      'ما قادر': 'ما قادرة',
      'حاسس': 'حاسة',
      'عايز': 'عايزة',
      'داير': 'دايرة',
      'متوتر': 'متوترة',
      'ما عارف': 'ما عارفة',
      'هديت شوية؟': 'هديتي شوية؟',
      'أنت ما براك': 'أنتِ ما براكِ',
      'بيجهز ليك': 'بيجهز ليكي',
      'ليك خطوة': 'ليكي خطوة',
      'محتاج هسي': 'محتاجة هسي',
      'عاش عليك': 'عاش عليكي',
      'حاسس نفسك': 'حاسة نفسك',
      'تكرر معاك': 'تكرر معاكي',
      'تفرق معاك': 'تفرق معاكي',
    };
    replacements.forEach((m, f) {
      out = out.replaceAll(m, f);
    });
    return out;
  }
}

/// Single day inside the subscriber 7-day personalized Musaid category plan.
class MusaidWeeklyPlanDay {
  final int day;
  final String titleAr;
  final String titleEn;
  final String subtitleAr;
  final String subtitleEn;
  final String route;

  const MusaidWeeklyPlanDay({
    required this.day,
    required this.titleAr,
    required this.titleEn,
    required this.subtitleAr,
    required this.subtitleEn,
    required this.route,
  });

  String title(bool isAr) => isAr ? titleAr : titleEn;
  String subtitle(bool isAr) => isAr ? subtitleAr : subtitleEn;
}

/// 7-day personalized micro-step plans unlocked for Premium subscribers (Spec 013 line 75).
class MusaidWeeklyPlan {
  const MusaidWeeklyPlan._();

  static List<MusaidWeeklyPlanDay> forCategory(MusaidCategory category) {
    switch (category) {
      case MusaidCategory.sleep:
        return const [
          MusaidWeeklyPlanDay(
            day: 1,
            titleAr: 'تفريغ الأفكار قبل النوم',
            titleEn: 'Pre-sleep brain dump',
            subtitleAr: 'اكتب 3 أمور شاغلة بالك في مذكرتي قبل السرير.',
            subtitleEn: 'Write 3 racing thoughts in My Journal before bed.',
            route: AppRoutes.journal,
          ),
          MusaidWeeklyPlanDay(
            day: 2,
            titleAr: 'تنفس 4-7-8 للتهدئة',
            titleEn: '4-7-8 sleep breathing',
            subtitleAr: '3 دقائق تنفس بطيء لإرخاء الجهاز العصبي.',
            subtitleEn: '3 minutes of slow breathing to settle your nervous system.',
            route: AppRoutes.exercises,
          ),
          MusaidWeeklyPlanDay(
            day: 3,
            titleAr: 'إرخاء العضلات التدريجي',
            titleEn: 'Progressive muscle relaxation',
            subtitleAr: 'فك توتر الكتفين والفك قبل إطفاء النور.',
            subtitleEn: 'Release shoulder and jaw tension before lights out.',
            route: AppRoutes.exercises,
          ),
          MusaidWeeklyPlanDay(
            day: 4,
            titleAr: 'تسجيل نمط المزاج المسائي',
            titleEn: 'Evening mood check-in',
            subtitleAr: 'لاحظ كيف يرتبط مزاجك المسائي بجودة نومك.',
            subtitleEn: 'Track how your evening mood links to sleep quality.',
            route: AppRoutes.moodTracker,
          ),
          MusaidWeeklyPlanDay(
            day: 5,
            titleAr: 'هدوء قبل الشاشات بـ 30 دقيقة',
            titleEn: '30-minute screen wind-down',
            subtitleAr: 'جرّب تمرين تهدئة قصير بدل التصفح.',
            subtitleEn: 'Try a short wind-down exercise instead of scrolling.',
            route: AppRoutes.exercises,
          ),
          MusaidWeeklyPlanDay(
            day: 6,
            titleAr: 'تأمل الامتنان الليلي',
            titleEn: 'Night gratitude reflection',
            subtitleAr: 'دوّن لحظة واحدة مطمئنة مرّت بك اليوم.',
            subtitleEn: 'Note one grounding moment from your day.',
            route: AppRoutes.journal,
          ),
          MusaidWeeklyPlanDay(
            day: 7,
            titleAr: 'مراجعة أسبوع النوم',
            titleEn: 'Weekly sleep check-in',
            subtitleAr: 'قيّم تحسن نومك أو احجز جلسة دعم إضافية.',
            subtitleEn: 'Review your progress or book a support session.',
            route: AppRoutes.therapists,
          ),
        ];
      case MusaidCategory.anxiety:
      case MusaidCategory.stress:
        return const [
          MusaidWeeklyPlanDay(
            day: 1,
            titleAr: 'تنفس هادئ 3 دقائق',
            titleEn: '3-minute calm breathing',
            subtitleAr: 'خفّض تسارع الأفكار الآن بخطوة قصيرة.',
            subtitleEn: 'Slow down racing thoughts with a short breathing reset.',
            route: AppRoutes.exercises,
          ),
          MusaidWeeklyPlanDay(
            day: 2,
            titleAr: 'تمرين التأريض 5-4-3-2-1',
            titleEn: '5-4-3-2-1 grounding',
            subtitleAr: 'ارجع للحظة الحالية عبر الحواس الخمس.',
            subtitleEn: 'Reconnect to the present moment using your five senses.',
            route: AppRoutes.exercises,
          ),
          MusaidWeeklyPlanDay(
            day: 3,
            titleAr: 'فرز القلق في مذكرتي',
            titleEn: 'Sort worries in Journal',
            subtitleAr: 'فرّق بين ما يمكنك التحكم به وما هو خارج يدك.',
            subtitleEn: 'Separate what you can influence from what you cannot.',
            route: AppRoutes.journal,
          ),
          MusaidWeeklyPlanDay(
            day: 4,
            titleAr: 'متابعة مؤشر المزاج',
            titleEn: 'Mid-week mood check',
            subtitleAr: 'سجّل شعورك ولاحظ الأوقات الأكثر ضغطاً.',
            subtitleEn: 'Log your mood and spot your highest-stress hours.',
            route: AppRoutes.moodTracker,
          ),
          MusaidWeeklyPlanDay(
            day: 5,
            titleAr: 'مشاركة مجهولة في المجتمع',
            titleEn: 'Anonymous community support',
            subtitleAr: 'اطلع على تجارب داعمة وشارك بدون إظهار اسمك.',
            subtitleEn: 'Read supportive stories or share anonymously.',
            route: AppRoutes.community,
          ),
          MusaidWeeklyPlanDay(
            day: 6,
            titleAr: 'قراءة مقال عملي للتعامل مع الضغط',
            titleEn: 'Read a practical guide',
            subtitleAr: 'استكشف أدوات بسيطة من مكتبة سند.',
            subtitleEn: 'Explore bite-sized tools in the Sanad library.',
            route: AppRoutes.content,
          ),
          MusaidWeeklyPlanDay(
            day: 7,
            titleAr: 'خطوة المتابعة الأسبوعية',
            titleEn: 'Weekly wrap-up',
            subtitleAr: 'احتفل بتقدمك أو تواصل مع مختص لمتابعة أعمق.',
            subtitleEn: 'Celebrate progress or book a deeper 1-on-1 session.',
            route: AppRoutes.therapists,
          ),
        ];
      default:
        return const [
          MusaidWeeklyPlanDay(
            day: 1,
            titleAr: 'وقفة تنفس هادئة',
            titleEn: 'Calm breathing pause',
            subtitleAr: '3 دقائق لاستعادة التوازن الداخلي.',
            subtitleEn: '3 minutes to restore inner balance.',
            route: AppRoutes.exercises,
          ),
          MusaidWeeklyPlanDay(
            day: 2,
            titleAr: 'تسمية الشعور في مذكرتي',
            titleEn: 'Name the feeling in Journal',
            subtitleAr: 'اكتب بحرية وخصوصية كاملة دون حكم.',
            subtitleEn: 'Write freely in complete privacy without judgment.',
            route: AppRoutes.journal,
          ),
          MusaidWeeklyPlanDay(
            day: 3,
            titleAr: 'تمرين تأريض قصير',
            titleEn: 'Short grounding exercise',
            subtitleAr: 'خطوة عملية لتخفيف الثقل النفسي.',
            subtitleEn: 'A practical step to lighten emotional heaviness.',
            route: AppRoutes.exercises,
          ),
          MusaidWeeklyPlanDay(
            day: 4,
            titleAr: 'التواصل مع مساحة آمنة',
            titleEn: 'Connect in a safe space',
            subtitleAr: 'تفاعل بهوية مجهولة في مجتمع سند.',
            subtitleEn: 'Engage anonymously in the Sanad community.',
            route: AppRoutes.community,
          ),
          MusaidWeeklyPlanDay(
            day: 5,
            titleAr: 'متابعة مزاج الأسبوع',
            titleEn: 'Weekly mood reflection',
            subtitleAr: 'سجّل شعورك اليوم وتابع خط التقدم.',
            subtitleEn: 'Log today’s mood and track your trend.',
            route: AppRoutes.moodTracker,
          ),
          MusaidWeeklyPlanDay(
            day: 6,
            titleAr: 'تواصل مع دعم سند أو المكتبة',
            titleEn: 'Sanad Support or Library',
            subtitleAr: 'تصفح مقالاً مختاراً أو راسل فريق دعم سند.',
            subtitleEn: 'Browse a curated article or reach out to Sanad Support.',
            route: AppRoutes.content,
          ),
          MusaidWeeklyPlanDay(
            day: 7,
            titleAr: 'جلسة دعم مخصصة (اختياري)',
            titleEn: 'Optional 1-on-1 session',
            subtitleAr: 'لو حابب متابعة شخصية، احجز مع مختص معتمد.',
            subtitleEn: 'Book a personal session if you want deeper support.',
            route: AppRoutes.therapists,
          ),
        ];
    }
  }
}

/// Aggregated anonymous click + "فادتني؟" feedback stats per suggestion.
class MusaidSuggestionStat {
  final String suggestionId;
  final int clicks;
  final int helpfulYes;
  final int helpfulNo;

  const MusaidSuggestionStat({
    required this.suggestionId,
    this.clicks = 0,
    this.helpfulYes = 0,
    this.helpfulNo = 0,
  });

  int get totalFeedback => helpfulYes + helpfulNo;
  double? get helpfulRate =>
      totalFeedback > 0 ? (helpfulYes / totalFeedback) * 100 : null;

  factory MusaidSuggestionStat.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? const {};
    return MusaidSuggestionStat(
      suggestionId: doc.id,
      clicks: (data['clicks'] as num?)?.toInt() ?? 0,
      helpfulYes: (data['helpful_yes'] as num?)?.toInt() ?? 0,
      helpfulNo: (data['helpful_no'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Two A/B conversion copy variants tested from Admin (Spec 013 line 77).
class MusaidConversionCopy {
  const MusaidConversionCopy._();

  static String postExercisePrompt({
    required String variant,
    required bool isArabic,
    String? gender,
  }) {
    if (!isArabic) {
      return variant == 'B'
          ? 'Keep this calm going — unlock a personalized 7-day plan for this topic.'
          : 'Want a full 7-day guided plan tailored to this topic?';
    }
    final raw = variant == 'B'
        ? 'خلّي الهدوء دا يستمر — افتح خطة 7 أيام مخصصة لحالتك مع بريميوم.'
        : 'داير خطة أسبوع كاملة على نفس الموضوع؟';
    return MusaidGenderText.adapt(raw, gender: gender);
  }

  static String ctaLabel({
    required String variant,
    required bool isArabic,
  }) {
    if (!isArabic) {
      return variant == 'B' ? 'Unlock 7-day plan' : 'Explore Sanad Premium';
    }
    return variant == 'B' ? 'افتح خطة 7 أيام' : 'استكشف باقات سند';
  }
}
