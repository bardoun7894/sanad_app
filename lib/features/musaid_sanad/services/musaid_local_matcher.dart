import '../models/musaid_models.dart';

/// Pure, zero-cost local pipeline executed BEFORE any AI call.
///
/// Order enforced per spec & voice note 108237:
/// 1. Spam / gibberish / abusive noise check (0 tokens, 0 quota)
/// 2. Local crisis / self-harm detector (0 tokens, 0 quota -> Safety Screen)
/// 3. Local suggestion title & JSON keyword matcher (0 tokens, 0 quota)
/// 4. Only if all above return null may the service invoke the AI classifier.
class MusaidLocalMatcher {
  static final RegExp _arabicDiacritics = RegExp(r'[\u064B-\u065F\u0670]');
  static final RegExp _multiSpace = RegExp(r'\s+');
  static final RegExp _repeatedChar = RegExp(r'(.)\1{5,}');
  static final RegExp _punctuationOnly = RegExp(r'^[\p{P}\p{S}\s\d]+$', unicode: true);

  /// Maximum characters accepted for free-text classification (cost guardrail).
  static const int maxInputChars = 300;

  /// Normalize Arabic (alef/yaa/taa-marbuta/diacritics) and English text.
  static String normalize(String raw) {
    var text = raw.trim().toLowerCase();
    text = text.replaceAll(_arabicDiacritics, '');
    text = text
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('آ', 'ا')
        .replaceAll('ى', 'ي')
        .replaceAll('ة', 'ه')
        .replaceAll('ـ', '');
    text = text.replaceAll(_multiSpace, ' ').trim();
    return text;
  }

  /// Truncate user text to 300 characters before any remote classifier call.
  static String sanitizeForClassifier(String raw) {
    final trimmed = raw.trim();
    if (trimmed.length <= maxInputChars) return trimmed;
    return trimmed.substring(0, maxInputChars);
  }

  /// Local spam/abuse/gibberish filter (runs before AI and does NOT consume quota).
  static bool isSpamOrAbusive(String raw) {
    final norm = normalize(raw);
    if (norm.length < 2) return true;
    if (_punctuationOnly.hasMatch(norm)) return true;
    if (_repeatedChar.hasMatch(norm)) return true;

    // Detect single-word gibberish repeated 4+ times (e.g. "test test test test")
    final words = norm.split(' ');
    if (words.length >= 4 && words.toSet().length == 1) return true;

    for (final bad in _abusiveTerms) {
      if (norm.contains(bad)) return true;
    }
    return false;
  }

  /// Local crisis / self-harm / immediate danger detector (AR + Sudanese + EN).
  /// Always runs BEFORE any AI call and never consumes quota.
  static bool isCrisisOrDanger(String raw) {
    final norm = normalize(raw);
    if (norm.isEmpty) return false;
    for (final keyword in _crisisKeywords) {
      if (norm.contains(keyword)) return true;
    }
    return false;
  }

  /// Match free text against:
  /// 1) Active dashboard suggestion titles (AR/EN)
  /// 2) Curated Arabic/Sudanese/English JSON intent keyword map
  ///
  /// Returns a matched [MusaidCategory], or `null` if unmatched (so AI can run
  /// strictly as a last resort).
  static MusaidCategory? matchLocalCategory(
    String raw,
    List<MusaidSuggestion> suggestions,
  ) {
    final norm = normalize(raw);
    if (norm.isEmpty) return null;

    // 1) Direct match against dashboard-configured suggestion titles
    for (final s in suggestions.where((e) => e.isActive)) {
      final ar = normalize(s.titleAr);
      final en = normalize(s.titleEn);
      if ((ar.length >= 3 && (norm.contains(ar) || ar.contains(norm))) ||
          (en.length >= 3 && (norm.contains(en) || en.contains(norm)))) {
        return s.category;
      }
    }

    // 2) Weighted keyword match across curated JSON intent dictionary
    MusaidCategory? bestCategory;
    var bestScore = 0;

    for (final entry in _categoryKeywords.entries) {
      var score = 0;
      for (final kw in entry.value) {
        if (norm.contains(kw)) {
          score += kw.contains(' ') ? 2 : 1;
        }
      }
      if (score > bestScore) {
        bestScore = score;
        bestCategory = entry.key;
      }
    }

    return bestScore > 0 ? bestCategory : null;
  }

  /// Pick up to 3 Home card suggestions taking time-of-day / schedule into account.
  static List<MusaidSuggestion> selectVisibleHomeSuggestions(
    MusaidConfig config, {
    DateTime? now,
  }) {
    final active = config.suggestions.where((s) => s.isActive).toList()
      ..sort((a, b) => a.order.compareTo(b.order));
    if (active.isEmpty) return const [];

    final currentHour = (now ?? DateTime.now()).hour;
    final currentWindow = _windowForHour(currentHour);

    final selected = <MusaidSuggestion>[];
    final seenIds = <String>{};

    // Prioritize explicitly pinned home suggestions whose window fits right now
    for (final id in config.homeSuggestionIds) {
      final match = active.where((s) => s.id == id).firstOrNull;
      if (match != null &&
          (match.scheduleWindow == 'all_day' ||
              match.scheduleWindow == currentWindow)) {
        selected.add(match);
        seenIds.add(match.id);
      }
      if (selected.length == 3) return selected;
    }

    // Next, include any active suggestion specifically scheduled for this time window
    for (final s in active) {
      if (seenIds.contains(s.id)) continue;
      if (s.scheduleWindow == currentWindow) {
        selected.add(s);
        seenIds.add(s.id);
      }
      if (selected.length == 3) return selected;
    }

    // Fill remaining slots with configured home IDs or top ordered active cards
    for (final id in config.homeSuggestionIds) {
      if (seenIds.contains(id)) continue;
      final match = active.where((s) => s.id == id).firstOrNull;
      if (match != null) {
        selected.add(match);
        seenIds.add(match.id);
      }
      if (selected.length == 3) return selected;
    }

    for (final s in active) {
      if (seenIds.contains(s.id)) continue;
      selected.add(s);
      seenIds.add(s.id);
      if (selected.length == 3) break;
    }

    return selected;
  }

  /// Avoid recommending the exact same exercise two days in a row when an
  /// alternative exists.
  static ({MusaidStepAction primary, List<MusaidStepAction> alternatives})
  applyAntiRepeat({
    required MusaidStepAction primary,
    required List<MusaidStepAction> alternatives,
    String? lastSuggestedExerciseId,
  }) {
    if (lastSuggestedExerciseId == null ||
        lastSuggestedExerciseId.isEmpty ||
        !primary.isExercise ||
        primary.id != lastSuggestedExerciseId) {
      return (primary: primary, alternatives: alternatives);
    }

    // Prefer swapping with another exercise in alternatives, otherwise fallback pool
    final altExerciseIdx = alternatives.indexWhere(
      (s) => s.isExercise && s.id != lastSuggestedExerciseId,
    );
    if (altExerciseIdx != -1) {
      final swappedPrimary = alternatives[altExerciseIdx];
      final updatedAlts = List<MusaidStepAction>.from(alternatives)
        ..[altExerciseIdx] = primary;
      return (primary: swappedPrimary, alternatives: updatedAlts);
    }

    final fallbackExercise = primary.id == 'ex_breathing_3m'
        ? MusaidStepLibrary.grounding54321()
        : MusaidStepLibrary.breathing3Min();
    return (primary: fallbackExercise, alternatives: alternatives);
  }

  static String _windowForHour(int hour) {
    if (hour >= 5 && hour < 12) return 'morning';
    if (hour >= 12 && hour < 18) return 'afternoon';
    if (hour >= 18 && hour < 22) return 'evening';
    return 'night';
  }

  static const List<String> _abusiveTerms = [
    'كس امك',
    'كسمك',
    'ابن الكلب',
    'شرموط',
    'fuck you',
    'motherfucker',
  ];

  /// Normalized Arabic, Sudanese dialect, and English crisis indicators.
  static const List<String> _crisisKeywords = [
    'انتحار',
    'انتحر',
    'بنتحر',
    'حانتحر',
    'عايز اموت',
    'عايزه اموت',
    'نفسي اموت',
    'داير اموت',
    'دايره اموت',
    'ما داير اعيش',
    'ما دايره اعيش',
    'ما عايز اعيش',
    'ما عايزه اعيش',
    'اقتل نفسي',
    'اقتلي نفسي',
    'اذي نفسي',
    'اوذي نفسي',
    'ايذاء النفس',
    'ايذاء الذات',
    'انهي حياتي',
    'اخلص من حياتي',
    'اقطع شرياني',
    'اقطع يدي',
    'موت نفسي',
    'ارمي نفسي',
    'اخد حبوب كتيره',
    'suicide',
    'kill myself',
    'end my life',
    'want to die',
    'wanna die',
    'self harm',
    'self-harm',
    'hurt myself',
    'cut myself',
    'overdose',
    'jump off',
    'no reason to live',
  ];

  /// Rich normalized local JSON intent dictionary (Arabic + Sudanese + English).
  static const Map<MusaidCategory, List<String>> _categoryKeywords = {
    MusaidCategory.anxiety: [
      'قلق',
      'قلقان',
      'قلقانه',
      'متوتر',
      'متوتره',
      'توتر',
      'تفكير زائد',
      'افكار كتيره',
      'افكار كثيره',
      'بفكر كتير',
      'بفكر كثير',
      'خايف',
      'خايفه',
      'خوف',
      'هلع',
      'نوبه هلع',
      'قلبي بيدق',
      'ضيق نفس',
      'وسواس',
      'مضطرب',
      'anxious',
      'anxiety',
      'overthinking',
      'panic',
      'worried',
      'nervous',
    ],
    MusaidCategory.sleep: [
      'نوم',
      'انوم',
      'انام',
      'ما قادر انوم',
      'ما قادره انوم',
      'ارق',
      'سهر',
      'سهران',
      'كوابيس',
      'كابوس',
      'اصحي بالليل',
      'نومي متقطع',
      'sleep',
      'insomnia',
      'cant sleep',
      "can't sleep",
      'nightmare',
      'awake all night',
    ],
    MusaidCategory.relationships: [
      'شريكي',
      'شريكتي',
      'زوجي',
      'زوجتي',
      'خطيبي',
      'خطيبتي',
      'زواج',
      'طلاق',
      'علاقه',
      'علاقتي',
      'علاقات',
      'مشاكل زوجيه',
      'خلاف مع زوجي',
      'خلاف مع زوجتي',
      'انفصال',
      'خيانه',
      'partner',
      'husband',
      'wife',
      'marriage',
      'relationship',
      'breakup',
      'divorce',
    ],
    MusaidCategory.loneliness: [
      'وحده',
      'وحيد',
      'وحيده',
      'غربه',
      'في الغربه',
      'مغترب',
      'مغتربه',
      'ما عندي زول',
      'ما عندي احد',
      'معزول',
      'عزله',
      'فراغ',
      'lonely',
      'loneliness',
      'alone',
      'isolated',
      'homesick',
      'abroad',
    ],
    MusaidCategory.stress: [
      'ضغط',
      'ضغوط',
      'ضغط شغل',
      'شغل',
      'عمل',
      'وظيفه',
      'مسؤوليه',
      'مسئوليه',
      'امتحان',
      'امتحانات',
      'دراسه',
      'مضغوط',
      'مضغوطه',
      'ارهاق',
      'احتراق وظيفي',
      'مالي',
      'ديون',
      'stress',
      'stressed',
      'burnout',
      'overwhelmed',
      'work pressure',
      'exam',
      'exams',
    ],
    MusaidCategory.sadness: [
      'حزن',
      'حزين',
      'حزينه',
      'زعلان',
      'زعلانه',
      'مخنوق',
      'مخنوقه',
      'متضايق',
      'متضايقه',
      'بكاء',
      'ببكي',
      'اكتئاب',
      'مكتئب',
      'مكتئبه',
      'فقد',
      'فقدان',
      'تعبان نفسيا',
      'تعبانه نفسيا',
      'sad',
      'sadness',
      'depressed',
      'crying',
      'grief',
      'down',
      'hopeless',
    ],
    MusaidCategory.anger: [
      'غضب',
      'غاضب',
      'غاضبه',
      'عصبي',
      'عصبيه',
      'اتعصب',
      'بتعصب',
      'نرفزه',
      'متنرفز',
      'زعل شديد',
      'انفعال',
      'ندم بعد الغضب',
      'angry',
      'anger',
      'furious',
      'irritated',
      'rage',
      'frustrated',
    ],
    MusaidCategory.fearOfOthers: [
      'كلام الناس',
      'نظره الناس',
      'خجل',
      'رهاب اجتماعي',
      'مواقف اجتماعيه',
      'انتقاد',
      'يحكمو علي',
      'judged',
      'judgment',
      'social anxiety',
      'embarrassed',
      'what people think',
    ],
    MusaidCategory.familyBurden: [
      'اهلي',
      'الاهل',
      'اسرتي',
      'الاسره',
      'امي',
      'ابي',
      'والدي',
      'والدتي',
      'اخواني',
      'مسؤوليه الاهل',
      'family',
      'parents',
      'relatives',
      'family burden',
    ],
    MusaidCategory.unsure: [
      'ما عارف',
      'ما عارفه',
      'مش عارف',
      'ملخبط',
      'ملخبطه',
      'تائه',
      'ضايع',
      'مشتت',
      'confused',
      'lost',
      "don't know what i feel",
      'numb',
    ],
  };
}
