import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../../../core/config/store_profile.dart';
import '../../../routes/app_routes.dart';

export 'musaid_extras.dart';

/// Closed-set categories used by both local JSON matching and the last-resort
/// lightweight AI classifier (<= 80 tokens, JSON only).
enum MusaidCategory {
  anxiety,
  sleep,
  relationships,
  loneliness,
  stress,
  sadness,
  anger,
  fearOfOthers,
  familyBurden,
  unsure,
  other,
  danger;

  static MusaidCategory fromKey(String? raw) {
    final key = (raw ?? '').trim().toLowerCase();
    return switch (key) {
      'anxiety' || 'قلق' => MusaidCategory.anxiety,
      'sleep' || 'نوم' => MusaidCategory.sleep,
      'relationships' || 'علاقات' => MusaidCategory.relationships,
      'loneliness' || 'وحدة' => MusaidCategory.loneliness,
      'stress' || 'ضغط' => MusaidCategory.stress,
      'sadness' || 'حزن' => MusaidCategory.sadness,
      'anger' || 'غضب' => MusaidCategory.anger,
      'fear_of_others' || 'fearofothers' => MusaidCategory.fearOfOthers,
      'family_burden' || 'familyburden' => MusaidCategory.familyBurden,
      'unsure' => MusaidCategory.unsure,
      'danger' || 'خطر' || 'crisis' => MusaidCategory.danger,
      _ => MusaidCategory.other,
    };
  }

  String get key => switch (this) {
    MusaidCategory.anxiety => 'anxiety',
    MusaidCategory.sleep => 'sleep',
    MusaidCategory.relationships => 'relationships',
    MusaidCategory.loneliness => 'loneliness',
    MusaidCategory.stress => 'stress',
    MusaidCategory.sadness => 'sadness',
    MusaidCategory.anger => 'anger',
    MusaidCategory.fearOfOthers => 'fear_of_others',
    MusaidCategory.familyBurden => 'family_burden',
    MusaidCategory.unsure => 'unsure',
    MusaidCategory.other => 'other',
    MusaidCategory.danger => 'danger',
  };
}

/// How a Musaid Sanad guidance response was resolved.
enum MusaidResolutionSource {
  suggestion,
  localJson,
  cache,
  aiClassifier,
  localCrisis,
  spamBlocked,
  quotaExceeded,
  monthlyCapReached,
}

/// Verified Sudan emergency numbers (researched & approved 2026-12-14).
class SudanEmergencyContact {
  final String number;
  final String labelAr;
  final String labelEn;
  final String notesAr;
  final String notesEn;

  const SudanEmergencyContact({
    required this.number,
    required this.labelAr,
    required this.labelEn,
    required this.notesAr,
    required this.notesEn,
  });
}

const List<SudanEmergencyContact> kSudanEmergencyNumbers = [
  SudanEmergencyContact(
    number: '999',
    labelAr: 'الطوارئ العامة',
    labelEn: 'General Emergency',
    notesAr: 'شرطة / إسعاف / إطفاء',
    notesEn: 'Police / Ambulance / Fire',
  ),
  SudanEmergencyContact(
    number: '333',
    labelAr: 'الإسعاف المركزي',
    labelEn: 'Central Ambulance',
    notesAr: 'ولاية الخرطوم',
    notesEn: 'Khartoum State',
  ),
  SudanEmergencyContact(
    number: '66622',
    labelAr: 'الخط الساخن للدعم النفسي والاجتماعي',
    labelEn: 'Psychosocial Support Hotline',
    notesAr: 'وزارة الصحة وWHO — الأحد–الخميس، 8 صباحاً–8 مساءً',
    notesEn: 'Federal MoH & WHO — Sun–Thu, 8:00 AM–8:00 PM',
  ),
  SudanEmergencyContact(
    number: '1700',
    labelAr: 'جمعية تنظيم الأسرة السودانية',
    labelEn: 'Sudan Family Planning Association',
    notesAr: 'الدعم النفسي والعنف الأسري',
    notesEn: 'Psychological support & domestic safety',
  ),
  SudanEmergencyContact(
    number: '9696',
    labelAr: 'حماية الأسرة والطفل',
    labelEn: 'Family & Child Protection',
    notesAr: 'وحدة حماية الأسرة والطفل',
    notesEn: 'Family & Child Protection Unit',
  ),
];

/// Fixed, pre-approved safety message (NEVER model-generated on the fly).
const String kMusaidFixedCrisisMessageAr =
    'سمعتك، وسلامتك أهم من أي حاجة هسي. أنا ما بقدر أكون بديل مساعدة فورية. '
    'لو في خطر عليك الآن اتصل فوراً بـ 999 أو 333 في الخرطوم، أو امشِ لأقرب مستشفى، '
    'وخلي زول بتثق فيهو يكون جنبك. للدعم النفسي: 66622 (الأحد–الخميس 8 صباحاً–8 مساءً) '
    'و1700 و9696. ولو كنت خارج السودان اتصل برقم الطوارئ المحلي في بلدك. '
    'وفريق سند حيوصلك رسالة دعم هسي.';

const String kMusaidFixedCrisisMessageEn =
    'I hear you, and your safety matters more than anything right now. I cannot replace '
    'immediate human help. If you are in immediate danger, please call 999 or 333 (Khartoum), '
    'or your local emergency number if you are outside Sudan, go to the nearest hospital, and '
    'stay close to someone you trust. For psychological support in Sudan: 66622 (Sun–Thu, '
    '8 AM–8 PM), 1700, or 9696. The Sanad support team will reach out to you right away.';

/// A single actionable step pointing ONLY to a real existing app destination.
class MusaidStepAction {
  final String id;
  final String titleAr;
  final String titleEn;
  final String subtitleAr;
  final String subtitleEn;
  final String route;
  final String iconName;
  final bool isExercise;

  const MusaidStepAction({
    required this.id,
    required this.titleAr,
    required this.titleEn,
    required this.subtitleAr,
    required this.subtitleEn,
    required this.route,
    this.iconName = 'spa',
    this.isExercise = false,
  });

  String title(bool isArabic) => isArabic ? titleAr : titleEn;
  String subtitle(bool isArabic) => isArabic ? subtitleAr : subtitleEn;

  Map<String, dynamic> toMap() => {
    'id': id,
    'title_ar': titleAr,
    'title_en': titleEn,
    'subtitle_ar': subtitleAr,
    'subtitle_en': subtitleEn,
    'route': route,
    'icon_name': iconName,
    'is_exercise': isExercise,
  };

  factory MusaidStepAction.fromMap(Map<String, dynamic> map) {
    return MusaidStepAction(
      id: (map['id'] as String?) ?? 'step',
      titleAr: (map['title_ar'] as String?) ?? '',
      titleEn: (map['title_en'] as String?) ?? '',
      subtitleAr: (map['subtitle_ar'] as String?) ?? '',
      subtitleEn: (map['subtitle_en'] as String?) ?? '',
      route: (map['route'] as String?) ?? AppRoutes.exercises,
      iconName: (map['icon_name'] as String?) ?? 'spa',
      isExercise: (map['is_exercise'] as bool?) ?? false,
    );
  }
}

/// Curated in-app step library (strictly real existing app routes).
class MusaidStepLibrary {
  static String get _specialistTitleAr =>
      isAppleCoachingBuild ? 'جلسة مع مرشد معتمد' : 'جلسة مع أخصائي مرخص';
  static String get _specialistTitleEn =>
      isAppleCoachingBuild ? 'Session with a certified coach' : 'Session with a licensed specialist';
  static String get _relationsTitleAr =>
      isAppleCoachingBuild ? 'جلسة مع مرشد علاقات' : 'جلسة مع أخصائي علاقات';
  static String get _relationsTitleEn =>
      isAppleCoachingBuild ? 'Session with a relationship coach' : 'Session with a relationship specialist';

  static MusaidStepAction breathing3Min() => const MusaidStepAction(
    id: 'ex_breathing_3m',
    titleAr: 'تمرين تنفس 3 دقائق',
    titleEn: '3-Minute Breathing Exercise',
    subtitleAr: 'نهدى الجسم أولاً — شهيق 4، احبس 4، زفير 6',
    subtitleEn: 'Calm your body first — inhale 4, hold 4, exhale 6',
    route: AppRoutes.exercises,
    iconName: 'air',
    isExercise: true,
  );

  static MusaidStepAction grounding54321() => const MusaidStepAction(
    id: 'ex_grounding',
    titleAr: 'تمرين التأريض وتهدئة الأفكار',
    titleEn: 'Grounding & Calming Exercise',
    subtitleAr: 'خطوة عملية ترجعك للحظة الحالية',
    subtitleEn: 'A practical step to anchor you in the present moment',
    route: AppRoutes.exercises,
    iconName: 'self_improvement',
    isExercise: true,
  );

  static MusaidStepAction sleepWindDown() => const MusaidStepAction(
    id: 'ex_sleep_calm',
    titleAr: 'تمرين استرخاء قبل النوم',
    titleEn: 'Pre-Sleep Relaxation Exercise',
    subtitleAr: 'تهدئة الذهن وتفريغ التوتر قبل النوم',
    subtitleEn: 'Quiet racing thoughts before sleep',
    route: AppRoutes.exercises,
    iconName: 'bedtime',
    isExercise: true,
  );

  static MusaidStepAction writeInJournal() => const MusaidStepAction(
    id: 'journal_write',
    titleAr: 'اكتب في مذكرتي',
    titleEn: 'Write in My Journal',
    subtitleAr: 'فرّغ الأفكار البتدور في راسك بخصوصية تامة',
    subtitleEn: 'Unload what is on your mind in total privacy',
    route: AppRoutes.journal,
    iconName: 'menu_book',
  );

  static MusaidStepAction anonymousCommunity() => const MusaidStepAction(
    id: 'community_anon',
    titleAr: 'شارك مجهول في المجتمع',
    titleEn: 'Share Anonymously in Community',
    subtitleAr: 'تلاقي ناس حاسين بيك بدون ما يظهر اسمك',
    subtitleEn: 'Connect with understanding people without showing your name',
    route: AppRoutes.community,
    iconName: 'groups',
  );

  static MusaidStepAction talkToSupport() => const MusaidStepAction(
    id: 'support_chat',
    titleAr: 'اتكلم مع دعم سند',
    titleEn: 'Talk to Sanad Support',
    subtitleAr: 'فريق سند معاك خطوة بخطوة',
    subtitleEn: 'The Sanad team is here to guide you',
    route: AppRoutes.userSupportChat,
    iconName: 'support_agent',
  );

  static MusaidStepAction bookSpecialist({bool relationships = false}) =>
      MusaidStepAction(
        id: relationships ? 'book_relations' : 'book_specialist',
        titleAr: relationships ? _relationsTitleAr : _specialistTitleAr,
        titleEn: relationships ? _relationsTitleEn : _specialistTitleEn,
        subtitleAr: 'لو الموضوع بيتكرر ومحتاج مساحة أعمق',
        subtitleEn: 'If this keeps repeating and you want deeper guidance',
        route: AppRoutes.therapists,
        iconName: 'calendar_month',
      );

  static IconData iconFor(String iconName) {
    return switch (iconName) {
      'air' => Icons.air_rounded,
      'bedtime' => Icons.bedtime_rounded,
      'favorite' => Icons.favorite_border_rounded,
      'menu_book' => Icons.menu_book_rounded,
      'groups' => Icons.groups_rounded,
      'support_agent' => Icons.support_agent_rounded,
      'calendar_month' => Icons.calendar_month_rounded,
      'work' => Icons.work_outline_rounded,
      'cloud' => Icons.cloud_outlined,
      'flash' => Icons.bolt_rounded,
      'people' => Icons.people_outline_rounded,
      'home' => Icons.family_restroom_rounded,
      'help' => Icons.help_outline_rounded,
      'self_improvement' => Icons.self_improvement_rounded,
      _ => Icons.spa_rounded,
    };
  }
}

/// A sub-card node used in the 3-level Musaid Sanad guided card tree
/// (Level 1 suggestion -> Level 2 sub-cards -> Level 3 sub-cards -> Final explanation + next step).
/// All sub-cards start empty in Admin Dashboard so the admin authors AR & EN text freely.
class MusaidSubCard {
  final String id;
  final String titleAr;
  final String titleEn;
  final String explanationAr;
  final String explanationEn;
  final MusaidStepAction? nextStep;
  final List<MusaidSubCard> children;
  final bool isActive;
  final int order;

  const MusaidSubCard({
    required this.id,
    this.titleAr = '',
    this.titleEn = '',
    this.explanationAr = '',
    this.explanationEn = '',
    this.nextStep,
    this.children = const [],
    this.isActive = true,
    this.order = 0,
  });

  bool get hasTitle => titleAr.trim().isNotEmpty || titleEn.trim().isNotEmpty;

  bool get hasExplanation =>
      explanationAr.trim().isNotEmpty || explanationEn.trim().isNotEmpty;

  String title(bool isArabic) {
    final primary = isArabic ? titleAr.trim() : titleEn.trim();
    if (primary.isNotEmpty) return primary;
    return isArabic ? titleEn.trim() : titleAr.trim();
  }

  String explanation(bool isArabic) {
    final primary = isArabic ? explanationAr.trim() : explanationEn.trim();
    if (primary.isNotEmpty) return primary;
    return isArabic ? explanationEn.trim() : explanationAr.trim();
  }

  /// Active child sub-cards that have at least AR or EN title filled in, sorted by order.
  List<MusaidSubCard> get activePopulatedChildren {
    final list = children.where((c) => c.isActive && c.hasTitle).toList()
      ..sort((a, b) => a.order.compareTo(b.order));
    return list;
  }

  MusaidSubCard copyWith({
    String? id,
    String? titleAr,
    String? titleEn,
    String? explanationAr,
    String? explanationEn,
    MusaidStepAction? nextStep,
    bool clearNextStep = false,
    List<MusaidSubCard>? children,
    bool? isActive,
    int? order,
  }) {
    return MusaidSubCard(
      id: id ?? this.id,
      titleAr: titleAr ?? this.titleAr,
      titleEn: titleEn ?? this.titleEn,
      explanationAr: explanationAr ?? this.explanationAr,
      explanationEn: explanationEn ?? this.explanationEn,
      nextStep: clearNextStep ? null : (nextStep ?? this.nextStep),
      children: children ?? this.children,
      isActive: isActive ?? this.isActive,
      order: order ?? this.order,
    );
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'title_ar': titleAr,
    'title_en': titleEn,
    'explanation_ar': explanationAr,
    'explanation_en': explanationEn,
    if (nextStep != null) 'next_step': nextStep!.toMap(),
    'children': children.map((c) => c.toMap()).toList(),
    'is_active': isActive,
    'order': order,
  };

  factory MusaidSubCard.fromMap(Map<String, dynamic> map) {
    final rawChildren = map['children'] as List<dynamic>? ?? const [];
    final rawNextStep = map['next_step'];
    return MusaidSubCard(
      id: (map['id'] as String?) ?? '',
      titleAr: (map['title_ar'] as String?) ?? '',
      titleEn: (map['title_en'] as String?) ?? '',
      explanationAr: (map['explanation_ar'] as String?) ?? '',
      explanationEn: (map['explanation_en'] as String?) ?? '',
      nextStep: rawNextStep is Map<String, dynamic>
          ? MusaidStepAction.fromMap(rawNextStep)
          : null,
      children: rawChildren
          .whereType<Map<String, dynamic>>()
          .map(MusaidSubCard.fromMap)
          .toList(),
      isActive: (map['is_active'] as bool?) ?? true,
      order: (map['order'] as num?)?.toInt() ?? 0,
    );
  }
}

/// A pre-built suggestion card editable from Admin Dashboard.
class MusaidSuggestion {
  final String id;
  final String titleAr;
  final String titleEn;
  final MusaidCategory category;
  final String iconName;

  /// Schedule window: 'all_day' | 'morning' | 'evening' | 'night' | 'exams'
  final String scheduleWindow;
  final String summaryAr;
  final String summaryEn;

  /// Multiple rotating response variants so replies never feel robotic/repetitive.
  /// When non-empty, `MusaidService` rotates automatically across these entries
  /// (falling back to `[summaryAr]` / `[summaryEn]` if empty).
  final List<String> responseVariantsAr;
  final List<String> responseVariantsEn;

  final MusaidStepAction primaryStep;
  final List<MusaidStepAction> alternativeSteps;

  /// Optional 3-level sub-card tree (Level 2 cards, each containing Level 3 cards).
  /// Starts empty by default so the admin enters Arabic & English copy in Dashboard.
  final List<MusaidSubCard> subCards;

  final bool isActive;
  final int order;
  final int clicks;
  final int helpfulYes;
  final int helpfulNo;

  const MusaidSuggestion({
    required this.id,
    required this.titleAr,
    required this.titleEn,
    required this.category,
    this.iconName = 'spa',
    this.scheduleWindow = 'all_day',
    required this.summaryAr,
    required this.summaryEn,
    this.responseVariantsAr = const [],
    this.responseVariantsEn = const [],
    required this.primaryStep,
    required this.alternativeSteps,
    this.subCards = const [],
    this.isActive = true,
    this.order = 0,
    this.clicks = 0,
    this.helpfulYes = 0,
    this.helpfulNo = 0,
  });

  String title(bool isArabic) => isArabic ? titleAr : titleEn;
  String summary(bool isArabic) => isArabic ? summaryAr : summaryEn;

  /// Active Level-2 sub-cards with filled titles, sorted by order.
  List<MusaidSubCard> get activePopulatedSubCards {
    final list = subCards.where((c) => c.isActive && c.hasTitle).toList()
      ..sort((a, b) => a.order.compareTo(b.order));
    return list;
  }

  /// Total Level-3 cards configured across all Level-2 branches.
  int get totalLevel3Count =>
      subCards.fold<int>(0, (sum, l2) => sum + l2.children.length);

  /// Effective rotating response pool (always contains at least the primary summary).
  List<String> effectiveVariants(bool isArabic) {
    final primary = (isArabic ? summaryAr : summaryEn).trim();
    final extras = (isArabic ? responseVariantsAr : responseVariantsEn)
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    final merged = <String>[
      if (primary.isNotEmpty) primary,
      ...extras.where((e) => e != primary),
    ];
    if (merged.isEmpty) {
      return [
        isArabic
            ? 'سمعتك. خلينا نبدأ بخطوة بسيطة وهادئة الآن.'
            : 'I hear you. Let us start with one calm step right now.',
      ];
    }
    return merged;
  }

  String summaryAtIndex(int index, {required bool isArabic}) {
    final pool = effectiveVariants(isArabic);
    return pool[index.abs() % pool.length];
  }

  int get helpfulPercent {
    final total = helpfulYes + helpfulNo;
    if (total == 0) return 0;
    return ((helpfulYes / total) * 100).round();
  }

  MusaidSuggestion copyWith({
    String? id,
    String? titleAr,
    String? titleEn,
    MusaidCategory? category,
    String? iconName,
    String? scheduleWindow,
    String? summaryAr,
    String? summaryEn,
    List<String>? responseVariantsAr,
    List<String>? responseVariantsEn,
    MusaidStepAction? primaryStep,
    List<MusaidStepAction>? alternativeSteps,
    List<MusaidSubCard>? subCards,
    bool? isActive,
    int? order,
    int? clicks,
    int? helpfulYes,
    int? helpfulNo,
  }) {
    return MusaidSuggestion(
      id: id ?? this.id,
      titleAr: titleAr ?? this.titleAr,
      titleEn: titleEn ?? this.titleEn,
      category: category ?? this.category,
      iconName: iconName ?? this.iconName,
      scheduleWindow: scheduleWindow ?? this.scheduleWindow,
      summaryAr: summaryAr ?? this.summaryAr,
      summaryEn: summaryEn ?? this.summaryEn,
      responseVariantsAr: responseVariantsAr ?? this.responseVariantsAr,
      responseVariantsEn: responseVariantsEn ?? this.responseVariantsEn,
      primaryStep: primaryStep ?? this.primaryStep,
      alternativeSteps: alternativeSteps ?? this.alternativeSteps,
      subCards: subCards ?? this.subCards,
      isActive: isActive ?? this.isActive,
      order: order ?? this.order,
      clicks: clicks ?? this.clicks,
      helpfulYes: helpfulYes ?? this.helpfulYes,
      helpfulNo: helpfulNo ?? this.helpfulNo,
    );
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'title_ar': titleAr,
    'title_en': titleEn,
    'category': category.key,
    'icon_name': iconName,
    'schedule_window': scheduleWindow,
    'summary_ar': summaryAr,
    'summary_en': summaryEn,
    'response_variants_ar': responseVariantsAr,
    'response_variants_en': responseVariantsEn,
    'primary_step': primaryStep.toMap(),
    'alternative_steps': alternativeSteps.map((s) => s.toMap()).toList(),
    'sub_cards': subCards.map((c) => c.toMap()).toList(),
    'is_active': isActive,
    'order': order,
    'clicks': clicks,
    'helpful_yes': helpfulYes,
    'helpful_no': helpfulNo,
  };

  factory MusaidSuggestion.fromMap(Map<String, dynamic> map) {
    final altsRaw = map['alternative_steps'] as List<dynamic>? ?? const [];
    final subCardsRaw = map['sub_cards'] as List<dynamic>? ?? const [];
    return MusaidSuggestion(
      id: (map['id'] as String?) ?? '',
      titleAr: (map['title_ar'] as String?) ?? '',
      titleEn: (map['title_en'] as String?) ?? '',
      category: MusaidCategory.fromKey(map['category'] as String?),
      iconName: (map['icon_name'] as String?) ?? 'spa',
      scheduleWindow: (map['schedule_window'] as String?) ?? 'all_day',
      summaryAr: (map['summary_ar'] as String?) ?? '',
      summaryEn: (map['summary_en'] as String?) ?? '',
      responseVariantsAr: (map['response_variants_ar'] as List<dynamic>? ?? const [])
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList(),
      responseVariantsEn: (map['response_variants_en'] as List<dynamic>? ?? const [])
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList(),
      primaryStep: map['primary_step'] is Map<String, dynamic>
          ? MusaidStepAction.fromMap(map['primary_step'] as Map<String, dynamic>)
          : MusaidStepLibrary.breathing3Min(),
      alternativeSteps: altsRaw
          .whereType<Map<String, dynamic>>()
          .map(MusaidStepAction.fromMap)
          .toList(),
      subCards: subCardsRaw
          .whereType<Map<String, dynamic>>()
          .map(MusaidSubCard.fromMap)
          .toList(),
      isActive: (map['is_active'] as bool?) ?? true,
      order: (map['order'] as num?)?.toInt() ?? 0,
      clicks: (map['clicks'] as num?)?.toInt() ?? 0,
      helpfulYes: (map['helpful_yes'] as num?)?.toInt() ?? 0,
      helpfulNo: (map['helpful_no'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Complete Firestore-backed Musaid Sanad configuration editable in Admin Dashboard.
class MusaidConfig {
  final String titleAr;
  final String titleEn;
  final String questionAr;
  final String questionEn;
  final String placeholderAr;
  final String placeholderEn;
  final String privacyLineAr;
  final String privacyLineEn;
  final List<String> homeSuggestionIds;
  final int freeDailyAiLimit;
  final int premiumDailyAiLimit;
  final int freeDailyChatLimit;
  final int premiumDailyChatLimit;
  final double monthlyCostCapUsd;
  final String classifierModel;
  final bool enabled;
  final bool postMoodEnabled;
  final bool nextDayFollowUpEnabled;
  final bool firstUseCoinEnabled;

  /// Locked to false in this release per Mohaned's decision (DB storage savings).
  final bool voiceInputEnabled;
  final String displaySchedule; // 'all_day' | 'morning' | 'night'
  final String seasonalTag; // 'none' | 'exams' | 'ramadan'
  final String conversionCopyVariant; // 'A' | 'B'
  final int homeOrder;
  final List<MusaidSuggestion> suggestions;

  const MusaidConfig({
    this.titleAr = 'مساعد سند',
    this.titleEn = 'Sanad Assistant',
    this.questionAr = 'شنو محتاج هسي؟ اكتب إحساسك',
    this.questionEn = 'What do you need right now? Write how you feel',
    this.placeholderAr = 'اكتب إحساسك أو اسألني عن أي شيء في بالك...',
    this.placeholderEn = 'Write how you feel or ask me anything on your mind...',
    this.privacyLineAr = 'كلامك ما بيتنشر ولا بيظهر باسمك',
    this.privacyLineEn = 'Your words are never posted or shown with your name',
    this.homeSuggestionIds = const [
      'anxiety',
      'sleep',
      'relationships',
      'loneliness',
    ],
    this.freeDailyAiLimit = 1,
    this.premiumDailyAiLimit = 5,
    this.freeDailyChatLimit = 7,
    this.premiumDailyChatLimit = 15,
    this.monthlyCostCapUsd = 50.0,
    this.classifierModel = 'gemini-4-hydrogen',
    this.enabled = true,
    this.postMoodEnabled = true,
    this.nextDayFollowUpEnabled = true,
    this.firstUseCoinEnabled = true,
    this.voiceInputEnabled = false,
    this.displaySchedule = 'all_day',
    this.seasonalTag = 'none',
    this.conversionCopyVariant = 'A',
    this.homeOrder = 1,
    required this.suggestions,
  });

  String title(bool isArabic) => isArabic ? titleAr : titleEn;
  String question(bool isArabic) => isArabic ? questionAr : questionEn;
  String placeholder(bool isArabic) => isArabic ? placeholderAr : placeholderEn;
  String privacyLine(bool isArabic) => isArabic ? privacyLineAr : privacyLineEn;

  /// Whether the Home card should show at [now] per [displaySchedule].
  bool isVisibleAt(DateTime now) {
    if (!enabled) return false;
    final h = now.hour;
    switch (displaySchedule) {
      case 'morning':
        return h >= 5 && h < 17;
      case 'night':
        return h >= 19 || h < 5;
      default:
        return true;
    }
  }

  /// Dynamically selects up to [limit] (default 4) Home pills respecting
  /// time-of-day & seasonal boosts (Spec 013 + Mohaned 2026-12-16 update).
  List<MusaidSuggestion> resolveHomeSuggestions({
    DateTime? now,
    int limit = 4,
  }) {
    final dt = now ?? DateTime.now();
    final hour = dt.hour;
    final currentWindow = (hour >= 21 || hour < 5)
        ? 'night'
        : (hour >= 17 && hour < 21)
        ? 'evening'
        : 'morning';

    final active = suggestions.where((s) => s.isActive).toList()
      ..sort((a, b) => a.order.compareTo(b.order));
    final activeById = {for (final s in active) s.id: s};

    final ordered = <MusaidSuggestion>[];
    void addIfPresent(MusaidSuggestion? s) {
      if (s != null && !ordered.any((x) => x.id == s.id)) {
        ordered.add(s);
      }
    }

    // 1. Seasonal boost (e.g. exam season highlights stress/anxiety first)
    if (seasonalTag == 'exams') {
      addIfPresent(activeById['stress']);
      addIfPresent(activeById['anxiety']);
    }

    // 2. Time-of-day priority pill (e.g. sleep at night, work stress in morning, loneliness in evening)
    for (final s in active) {
      if (s.scheduleWindow == currentWindow) {
        addIfPresent(s);
        break;
      }
    }

    // 3. Configured Home quick chips
    for (final id in homeSuggestionIds) {
      addIfPresent(activeById[id]);
      if (ordered.length >= limit) break;
    }

    // 4. Fill any remaining slots up to [limit]
    for (final s in active) {
      addIfPresent(s);
      if (ordered.length >= limit) break;
    }
    return ordered.take(limit).toList();
  }

  MusaidConfig copyWith({
    String? titleAr,
    String? titleEn,
    String? questionAr,
    String? questionEn,
    String? placeholderAr,
    String? placeholderEn,
    String? privacyLineAr,
    String? privacyLineEn,
    List<String>? homeSuggestionIds,
    int? freeDailyAiLimit,
    int? premiumDailyAiLimit,
    int? freeDailyChatLimit,
    int? premiumDailyChatLimit,
    double? monthlyCostCapUsd,
    String? classifierModel,
    bool? enabled,
    bool? postMoodEnabled,
    bool? nextDayFollowUpEnabled,
    bool? firstUseCoinEnabled,
    bool? voiceInputEnabled,
    String? displaySchedule,
    String? seasonalTag,
    String? conversionCopyVariant,
    int? homeOrder,
    List<MusaidSuggestion>? suggestions,
  }) {
    return MusaidConfig(
      titleAr: titleAr ?? this.titleAr,
      titleEn: titleEn ?? this.titleEn,
      questionAr: questionAr ?? this.questionAr,
      questionEn: questionEn ?? this.questionEn,
      placeholderAr: placeholderAr ?? this.placeholderAr,
      placeholderEn: placeholderEn ?? this.placeholderEn,
      privacyLineAr: privacyLineAr ?? this.privacyLineAr,
      privacyLineEn: privacyLineEn ?? this.privacyLineEn,
      homeSuggestionIds: homeSuggestionIds ?? this.homeSuggestionIds,
      freeDailyAiLimit: freeDailyAiLimit ?? this.freeDailyAiLimit,
      premiumDailyAiLimit: premiumDailyAiLimit ?? this.premiumDailyAiLimit,
      freeDailyChatLimit: freeDailyChatLimit ?? this.freeDailyChatLimit,
      premiumDailyChatLimit:
          premiumDailyChatLimit ?? this.premiumDailyChatLimit,
      monthlyCostCapUsd: monthlyCostCapUsd ?? this.monthlyCostCapUsd,
      classifierModel: classifierModel ?? this.classifierModel,
      enabled: enabled ?? this.enabled,
      postMoodEnabled: postMoodEnabled ?? this.postMoodEnabled,
      nextDayFollowUpEnabled:
          nextDayFollowUpEnabled ?? this.nextDayFollowUpEnabled,
      firstUseCoinEnabled: firstUseCoinEnabled ?? this.firstUseCoinEnabled,
      voiceInputEnabled: false, // Explicitly locked per client spec
      displaySchedule: displaySchedule ?? this.displaySchedule,
      seasonalTag: seasonalTag ?? this.seasonalTag,
      conversionCopyVariant:
          conversionCopyVariant ?? this.conversionCopyVariant,
      homeOrder: homeOrder ?? this.homeOrder,
      suggestions: suggestions ?? this.suggestions,
    );
  }

  Map<String, dynamic> toMap() => {
    'title_ar': titleAr,
    'title_en': titleEn,
    'question_ar': questionAr,
    'question_en': questionEn,
    'placeholder_ar': placeholderAr,
    'placeholder_en': placeholderEn,
    'privacy_line_ar': privacyLineAr,
    'privacy_line_en': privacyLineEn,
    'home_suggestion_ids': homeSuggestionIds,
    'free_daily_ai_limit': freeDailyAiLimit,
    'premium_daily_ai_limit': premiumDailyAiLimit,
    'free_daily_chat_limit': freeDailyChatLimit,
    'premium_daily_chat_limit': premiumDailyChatLimit,
    'monthly_cost_cap_usd': monthlyCostCapUsd,
    'classifier_model': classifierModel,
    'enabled': enabled,
    'post_mood_enabled': postMoodEnabled,
    'next_day_followup_enabled': nextDayFollowUpEnabled,
    'first_use_coin_enabled': firstUseCoinEnabled,
    'voice_input_enabled': false,
    'display_schedule': displaySchedule,
    'seasonal_tag': seasonalTag,
    'conversion_copy_variant': conversionCopyVariant,
    'home_order': homeOrder,
    'suggestions': suggestions.map((s) => s.toMap()).toList(),
    'updated_at': FieldValue.serverTimestamp(),
  };

  factory MusaidConfig.defaults() {
    return MusaidConfig(suggestions: defaultSuggestions());
  }

  factory MusaidConfig.fromMap(Map<String, dynamic>? map) {
    if (map == null || map.isEmpty) return MusaidConfig.defaults();
    final defaults = MusaidConfig.defaults();
    final rawSuggestions = map['suggestions'] as List<dynamic>?;
    final parsedSuggestions = rawSuggestions != null && rawSuggestions.isNotEmpty
        ? rawSuggestions
              .whereType<Map<String, dynamic>>()
              .map(MusaidSuggestion.fromMap)
              .toList()
        : defaults.suggestions;

    final rawHomeIds = map['home_suggestion_ids'] as List<dynamic>?;

    return MusaidConfig(
      titleAr: (map['title_ar'] as String?)?.isNotEmpty == true
          ? map['title_ar'] as String
          : defaults.titleAr,
      titleEn: (map['title_en'] as String?)?.isNotEmpty == true
          ? map['title_en'] as String
          : defaults.titleEn,
      questionAr: (map['question_ar'] as String?)?.isNotEmpty == true
          ? map['question_ar'] as String
          : defaults.questionAr,
      questionEn: (map['question_en'] as String?)?.isNotEmpty == true
          ? map['question_en'] as String
          : defaults.questionEn,
      placeholderAr: (map['placeholder_ar'] as String?)?.isNotEmpty == true
          ? map['placeholder_ar'] as String
          : defaults.placeholderAr,
      placeholderEn: (map['placeholder_en'] as String?)?.isNotEmpty == true
          ? map['placeholder_en'] as String
          : defaults.placeholderEn,
      privacyLineAr: (map['privacy_line_ar'] as String?)?.isNotEmpty == true
          ? map['privacy_line_ar'] as String
          : defaults.privacyLineAr,
      privacyLineEn: (map['privacy_line_en'] as String?)?.isNotEmpty == true
          ? map['privacy_line_en'] as String
          : defaults.privacyLineEn,
      homeSuggestionIds: rawHomeIds != null && rawHomeIds.isNotEmpty
          ? rawHomeIds.map((e) => e.toString()).toList()
          : defaults.homeSuggestionIds,
      freeDailyAiLimit: (map['free_daily_ai_limit'] as num?)?.toInt() ?? 1,
      premiumDailyAiLimit:
          (map['premium_daily_ai_limit'] as num?)?.toInt() ?? 5,
      freeDailyChatLimit:
          (map['free_daily_chat_limit'] as num?)?.toInt() ?? 7,
      premiumDailyChatLimit:
          (map['premium_daily_chat_limit'] as num?)?.toInt() ?? 15,
      monthlyCostCapUsd:
          (map['monthly_cost_cap_usd'] as num?)?.toDouble() ?? 50.0,
      classifierModel:
          (map['classifier_model'] as String?) ?? 'gemini-4-hydrogen',
      enabled: (map['enabled'] as bool?) ?? true,
      postMoodEnabled: (map['post_mood_enabled'] as bool?) ?? true,
      nextDayFollowUpEnabled:
          (map['next_day_followup_enabled'] as bool?) ?? true,
      firstUseCoinEnabled: (map['first_use_coin_enabled'] as bool?) ?? true,
      voiceInputEnabled: false,
      displaySchedule: (map['display_schedule'] as String?) ?? 'all_day',
      seasonalTag: (map['seasonal_tag'] as String?) ?? 'none',
      conversionCopyVariant:
          (map['conversion_copy_variant'] as String?) == 'B' ? 'B' : 'A',
      homeOrder: (map['home_order'] as num?)?.toInt() ?? 1,
      suggestions: parsedSuggestions,
    );
  }

  /// Default 10 pre-built suggestions matching Mohaned's spec (AR + EN).
  static List<MusaidSuggestion> defaultSuggestions() {
    return [
      MusaidSuggestion(
        id: 'anxiety',
        titleAr: 'قلق وتفكير زائد',
        titleEn: 'Anxiety & overthinking',
        category: MusaidCategory.anxiety,
        iconName: 'air',
        scheduleWindow: 'all_day',
        summaryAr:
            'الباين من كلامك إنو في قلق وتفكير زائد ضاغط عليك هسي. خلينا نبدأ بخطوة هادية وبسيطة.',
        summaryEn:
            'It sounds like anxiety and racing thoughts are weighing on you right now. Let us start with one calm step.',
        responseVariantsAr: const [
          'أفكارك المتسارعة متعبة فعلاً — ناخد نفس عميق سوا ونرجع للهدوء خطوة بخطوة.',
          'ما تضغط على نفسك هسي؛ 3 دقائق تنفس هادئ تقدر تخفف شدة القلق فوراً.',
        ],
        responseVariantsEn: const [
          'Racing thoughts can feel exhausting — let us slow down together with one simple step.',
          'You do not have to solve everything at once; three calm minutes can ease the tension right now.',
        ],
        primaryStep: MusaidStepLibrary.breathing3Min(),
        alternativeSteps: [
          MusaidStepLibrary.writeInJournal(),
          MusaidStepLibrary.bookSpecialist(),
        ],
        order: 0,
      ),
      MusaidSuggestion(
        id: 'sleep',
        titleAr: 'ما قادر أنوم',
        titleEn: "Can't sleep",
        category: MusaidCategory.sleep,
        iconName: 'bedtime',
        scheduleWindow: 'night',
        summaryAr:
            'قلة النوم بتتعب الجسم والراس. نبدأ بتهدئة بسيطة تريح بالك وتساعدك تنوم أهدى.',
        summaryEn:
            'Trouble sleeping drains both body and mind. Let us start with a gentle wind-down step.',
        responseVariantsAr: const [
          'السهر والتفكير بالليل بيزيد التوتر؛ جرب تمرين استرخاء خفيف يهيئ جسمك للنوم.',
          'خلينا نطفي زحمة الأفكار بهدوء عشان تقدر تغفى بارتياح الليلة.',
        ],
        responseVariantsEn: const [
          'Late-night thoughts keep the mind alert; let us try a brief relaxation reset for sleep.',
          'Let us gently quiet the mental noise so your body can settle into rest tonight.',
        ],
        primaryStep: MusaidStepLibrary.sleepWindDown(),
        alternativeSteps: [
          MusaidStepLibrary.writeInJournal(),
          MusaidStepLibrary.breathing3Min(),
        ],
        order: 1,
      ),
      MusaidSuggestion(
        id: 'relationships',
        titleAr: 'مشاكل مع شريكي',
        titleEn: 'Issues with my partner',
        category: MusaidCategory.relationships,
        iconName: 'favorite',
        scheduleWindow: 'all_day',
        summaryAr:
            'الخلافات مع شريك الحياة بتستهلك طاقة كبيرة. ناخد نفس هادي ونرتب أفكارنا خطوة بخطوة.',
        summaryEn:
            'Tension with a partner takes a real emotional toll. Let us slow down and choose a clear next step.',
        primaryStep: MusaidStepLibrary.bookSpecialist(relationships: true),
        alternativeSteps: [
          MusaidStepLibrary.writeInJournal(),
          MusaidStepLibrary.anonymousCommunity(),
        ],
        order: 2,
      ),
      MusaidSuggestion(
        id: 'loneliness',
        titleAr: 'حاسس بوحدة في الغربة',
        titleEn: 'Feeling lonely abroad',
        category: MusaidCategory.loneliness,
        iconName: 'groups',
        scheduleWindow: 'evening',
        summaryAr:
            'إحساس الوحدة صعب خصوصاً في الغربة. أنت ما براك، وفي ناس بتفهمك وتسمعك هنا.',
        summaryEn:
            'Loneliness feels heavy, especially far from home. You are not alone — supportive spaces are right here.',
        responseVariantsAr: const [
          'الشعور بالوحدة ثقيل، لكن وجودك هنا خطوة شجاعة. خلينا نفتح مساحة دافئة تسمعك.',
          'مرات نحتاج بس نحس إنو في زول شايفنا وفاهمنا — تقدر تشارك براحتك وبخصوصية تامة.',
        ],
        responseVariantsEn: const [
          'Loneliness weighs heavily, and reaching out takes courage. Let us open a warm space for you.',
          'Sometimes we just need to feel heard — you can share safely and privately right now.',
        ],
        primaryStep: MusaidStepLibrary.anonymousCommunity(),
        alternativeSteps: [
          MusaidStepLibrary.talkToSupport(),
          MusaidStepLibrary.writeInJournal(),
        ],
        order: 3,
      ),
      MusaidSuggestion(
        id: 'stress',
        titleAr: 'ضغط شغل ومسؤولية',
        titleEn: 'Work pressure & responsibility',
        category: MusaidCategory.stress,
        iconName: 'work',
        scheduleWindow: 'morning',
        summaryAr:
            'الضغط المتواصل بيخلي الواحد يحس إنه مثقل. ناخد 3 دقائق نفصل فيها ونرجع أهدى.',
        summaryEn:
            'Constant pressure wears anyone down. Let us take 3 minutes to reset before your next task.',
        responseVariantsAr: const [
          'كثرة المسؤوليات بتستنزف طاقتك — وقفة قصيرة الآن بترجع ليك تركيزك وتوازنك.',
          'خذ استراحة سريعة لنفسك؛ دقيقة وعي وتأريض بتفرق شديد وسط زحمة اليوم.',
        ],
        responseVariantsEn: const [
          'Carrying too much drains your energy — a short reset right now helps restore clarity.',
          'Pause for a brief breather; a grounding exercise makes a real difference in a heavy day.',
        ],
        primaryStep: MusaidStepLibrary.grounding54321(),
        alternativeSteps: [
          MusaidStepLibrary.breathing3Min(),
          MusaidStepLibrary.writeInJournal(),
        ],
        order: 4,
      ),
      MusaidSuggestion(
        id: 'sadness',
        titleAr: 'حزن بدون سبب واضح',
        titleEn: 'Sadness without a clear reason',
        category: MusaidCategory.sadness,
        iconName: 'cloud',
        scheduleWindow: 'all_day',
        summaryAr:
            'مرات الحزن بيجي تقيل من غير سبب واضح، ودا طبيعي يحصل. خلينا نطلع الجواك بلطف بدون ضغط.',
        summaryEn:
            'Sometimes heaviness arrives without an obvious reason, and that is okay. Let us take one gentle step.',
        primaryStep: MusaidStepLibrary.writeInJournal(),
        alternativeSteps: [
          MusaidStepLibrary.talkToSupport(),
          MusaidStepLibrary.bookSpecialist(),
        ],
        order: 5,
      ),
      MusaidSuggestion(
        id: 'anger',
        titleAr: 'غضب سريع وندم بعده',
        titleEn: 'Quick anger & regret afterward',
        category: MusaidCategory.anger,
        iconName: 'flash',
        scheduleWindow: 'all_day',
        summaryAr:
            'لحظات الغضب السريع بتتعب القلب بعدها. نبدأ بتمرين يهدي التوتر في الجسم هسي.',
        summaryEn:
            'Sudden anger often leaves exhaustion behind. Let us cool down the body tension first.',
        primaryStep: MusaidStepLibrary.breathing3Min(),
        alternativeSteps: [
          MusaidStepLibrary.writeInJournal(),
          MusaidStepLibrary.bookSpecialist(),
        ],
        order: 6,
      ),
      MusaidSuggestion(
        id: 'fear_of_others',
        titleAr: 'خوف من كلام الناس',
        titleEn: "Fear of others' judgment",
        category: MusaidCategory.fearOfOthers,
        iconName: 'people',
        scheduleWindow: 'all_day',
        summaryAr:
            'التفكير في نظرة الناس وكلامهم بيقيد الواحد. خلينا نفرّغ الأفكار دي ونبني مساحة أمان لنفسك.',
        summaryEn:
            'Worrying about judgment can feel exhausting. Let us unpack those thoughts gently in private.',
        primaryStep: MusaidStepLibrary.grounding54321(),
        alternativeSteps: [
          MusaidStepLibrary.writeInJournal(),
          MusaidStepLibrary.anonymousCommunity(),
        ],
        order: 7,
      ),
      MusaidSuggestion(
        id: 'family_burden',
        titleAr: 'إرهاق ومسؤولية الأهل',
        titleEn: 'Exhaustion & family obligations',
        category: MusaidCategory.familyBurden,
        iconName: 'home',
        scheduleWindow: 'all_day',
        summaryAr:
            'شيل هم الأهل والمسؤولية الكبيرة بيحتاج نفس طويل ودعم ليك إنت برضو.',
        summaryEn:
            'Carrying heavy family responsibilities means you deserve care and breathing room too.',
        primaryStep: MusaidStepLibrary.talkToSupport(),
        alternativeSteps: [
          MusaidStepLibrary.breathing3Min(),
          MusaidStepLibrary.bookSpecialist(),
        ],
        order: 8,
      ),
      MusaidSuggestion(
        id: 'unsure',
        titleAr: 'ما عارف أسمي إحساسي',
        titleEn: "I can't name what I'm feeling",
        category: MusaidCategory.unsure,
        iconName: 'help',
        scheduleWindow: 'all_day',
        summaryAr:
            'عادي جداً ما تكون عارف تسمي إحساسك هسي. نبدأ بكتابة سطرين براحتك أو تمرين هادي.',
        summaryEn:
            "It is completely fine not to have a label for what you feel. Let's start with a gentle, low-pressure step.",
        primaryStep: MusaidStepLibrary.writeInJournal(),
        alternativeSteps: [
          MusaidStepLibrary.breathing3Min(),
          MusaidStepLibrary.talkToSupport(),
        ],
        order: 9,
      ),
    ];
  }
}

/// Resolved result displayed on Stage 4 (Guidance) or Safety Screen.
class MusaidGuidanceResult {
  final MusaidCategory category;
  final MusaidResolutionSource source;
  final String? suggestionId;
  final String empathyAr;
  final String empathyEn;
  final String summaryAr;
  final String summaryEn;
  final MusaidStepAction primaryStep;
  final List<MusaidStepAction> alternatives;
  final bool isDanger;
  final bool suggestSpecialistForRepeat;
  final bool awardedFirstUseCoin;
  final String? noticeAr;
  final String? noticeEn;

  const MusaidGuidanceResult({
    required this.category,
    required this.source,
    this.suggestionId,
    this.empathyAr = 'سمعتك، وشكراً لثقتك',
    this.empathyEn = 'I hear you, and thank you for trusting me',
    required this.summaryAr,
    required this.summaryEn,
    required this.primaryStep,
    required this.alternatives,
    this.isDanger = false,
    this.suggestSpecialistForRepeat = false,
    this.awardedFirstUseCoin = false,
    this.noticeAr,
    this.noticeEn,
  });

  String empathy(bool isArabic) => isArabic ? empathyAr : empathyEn;
  String summary(bool isArabic) => isArabic ? summaryAr : summaryEn;
  String? notice(bool isArabic) => isArabic ? noticeAr : noticeEn;
}

/// Privacy-safe risk alert record (NEVER contains raw user message text).
class MusaidRiskAlert {
  final String id;
  final String userId;
  final String userName;
  final String status; // 'new' | 'contacted' | 'contained'
  final DateTime createdAt;
  final DateTime? updatedAt;

  const MusaidRiskAlert({
    required this.id,
    required this.userId,
    required this.userName,
    required this.status,
    required this.createdAt,
    this.updatedAt,
  });

  factory MusaidRiskAlert.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? const {};
    return MusaidRiskAlert(
      id: doc.id,
      userId: (data['user_id'] as String?) ?? '',
      userName: (data['user_name'] as String?) ?? 'مستخدم',
      status: (data['status'] as String?) ?? 'new',
      createdAt:
          (data['created_at'] as Timestamp?)?.toDate() ?? DateTime.now(),
      updatedAt: (data['updated_at'] as Timestamp?)?.toDate(),
    );
  }
}

/// Monthly/daily KPI snapshot read by the Admin Musaid Sanad tab.
class MusaidDashboardStats {
  final int todayUses;
  final int aiFreeTextCalls;
  final double estimatedMonthlyCostUsd;
  final int conversions;
  final int conversionsVariantA;
  final int conversionsVariantB;

  const MusaidDashboardStats({
    this.todayUses = 0,
    this.aiFreeTextCalls = 0,
    this.estimatedMonthlyCostUsd = 0.0,
    this.conversions = 0,
    this.conversionsVariantA = 0,
    this.conversionsVariantB = 0,
  });
}

/// A single turn in the Musaid Sanad free-text AI conversation.
class MusaidChatMessage {
  final String role; // 'user' | 'assistant'
  final String content;
  final DateTime timestamp;
  final bool isError;

  const MusaidChatMessage({
    required this.role,
    required this.content,
    required this.timestamp,
    this.isError = false,
  });

  bool get isUser => role == 'user';
}

/// Server-resolved result from `chatWithMusaidSanad`.
class MusaidChatTurnResult {
  final String reply;
  final bool isDanger;
  final bool quotaExceeded;
  final bool monthlyCapReached;
  final int usedToday;
  final int dailyLimit;
  final int remainingToday;
  final String? model;
  final bool awardedFirstUseCoin;
  final String? errorMessage;

  const MusaidChatTurnResult({
    this.reply = '',
    this.isDanger = false,
    this.quotaExceeded = false,
    this.monthlyCapReached = false,
    this.usedToday = 0,
    this.dailyLimit = 5,
    this.remainingToday = 0,
    this.model,
    this.awardedFirstUseCoin = false,
    this.errorMessage,
  });
}

