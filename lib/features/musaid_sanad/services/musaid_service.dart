import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/musaid_models.dart';
import 'musaid_local_matcher.dart';

/// Orchestrates Musaid Sanad config, zero-cost-first routing, quotas, privacy-safe
/// crisis alerts, first-use gold coin, post-mood deduplication, and admin CRUD.
class MusaidService {
  final FirebaseFirestore _firestore;
  final FirebaseFunctions _functions;

  /// In-memory normalized cache so repeated free-text phrases cost 0 AI calls.
  final Map<String, MusaidCategory> _normalizedCache = {};

  MusaidService({
    FirebaseFirestore? firestore,
    FirebaseFunctions? functions,
  }) : _firestore = firestore ?? FirebaseFirestore.instance,
       _functions =
           functions ?? FirebaseFunctions.instanceFor(region: 'us-central1');

  DocumentReference<Map<String, dynamic>> get _configRef =>
      _firestore.collection('musaid_config').doc('default');

  /// Live stream of admin-managed Musaid Sanad configuration (falls back to defaults).
  Stream<MusaidConfig> watchConfig() {
    return _configRef.snapshots().map((snap) {
      if (!snap.exists) return MusaidConfig.defaults();
      return MusaidConfig.fromMap(snap.data());
    });
  }

  Future<MusaidConfig> getConfig() async {
    try {
      final snap = await _configRef.get();
      if (!snap.exists) return MusaidConfig.defaults();
      return MusaidConfig.fromMap(snap.data());
    } catch (_) {
      return MusaidConfig.defaults();
    }
  }

  /// Resolve a pre-built suggestion tap (0 AI calls, unlimited for all users).
  Future<MusaidGuidanceResult> resolveSuggestionTap({
    required MusaidSuggestion suggestion,
    required MusaidConfig config,
    required String? userId,
    String? locale,
  }) async {
    final lastExerciseId = await _getLastExerciseId(userId);
    final adjusted = MusaidLocalMatcher.applyAntiRepeat(
      primary: suggestion.primaryStep,
      alternatives: suggestion.alternativeSteps,
      lastSuggestedExerciseId: lastExerciseId,
    );

    if (adjusted.primary.isExercise) {
      await _recordLastExerciseId(userId, adjusted.primary.id);
    }

    final awardedCoin = await _maybeAwardFirstUseCoin(userId, config);
    final repeatSpecialist = await _recordCategoryAndCheckWeeklyRepeat(
      userId,
      suggestion.category,
    );

    await _logAnonymousEvent(
      type: 'suggestion_tap',
      category: suggestion.category,
      suggestionId: suggestion.id,
    );
    await _incrementSuggestionClick(suggestion.id);
    if (config.nextDayFollowUpEnabled && userId != null && userId.isNotEmpty) {
      await _queueNextDayFollowUp(userId, suggestion.category, locale: locale);
    }

    final variantIdx = await _nextVariantIndex(userId, suggestion.id);

    return MusaidGuidanceResult(
      category: suggestion.category,
      source: MusaidResolutionSource.suggestion,
      suggestionId: suggestion.id,
      summaryAr: suggestion.summaryAtIndex(variantIdx, isArabic: true),
      summaryEn: suggestion.summaryAtIndex(variantIdx, isArabic: false),
      primaryStep: adjusted.primary,
      alternatives: adjusted.alternatives,
      suggestSpecialistForRepeat: repeatSpecialist,
      awardedFirstUseCoin: awardedCoin,
    );
  }

  /// Resolve a leaf sub-card (Level 3 — or Level 2 with no Level 3 children)
  /// into the final explanation card + appropriate next step (0 AI tokens, unlimited).
  Future<MusaidGuidanceResult> resolveSubCardLeaf({
    required MusaidSuggestion parentSuggestion,
    required MusaidSubCard leafCard,
    required MusaidConfig config,
    required String? userId,
    String? locale,
  }) async {
    final basePrimary = leafCard.nextStep ?? parentSuggestion.primaryStep;
    final lastExerciseId = await _getLastExerciseId(userId);
    final adjusted = MusaidLocalMatcher.applyAntiRepeat(
      primary: basePrimary,
      alternatives: parentSuggestion.alternativeSteps,
      lastSuggestedExerciseId: lastExerciseId,
    );

    if (adjusted.primary.isExercise) {
      await _recordLastExerciseId(userId, adjusted.primary.id);
    }

    final awardedCoin = await _maybeAwardFirstUseCoin(userId, config);
    final repeatSpecialist = await _recordCategoryAndCheckWeeklyRepeat(
      userId,
      parentSuggestion.category,
    );

    await _logAnonymousEvent(
      type: 'suggestion_tap',
      category: parentSuggestion.category,
      suggestionId: '${parentSuggestion.id}:${leafCard.id}',
    );
    await _incrementSuggestionClick(parentSuggestion.id);
    if (config.nextDayFollowUpEnabled && userId != null && userId.isNotEmpty) {
      await _queueNextDayFollowUp(
        userId,
        parentSuggestion.category,
        locale: locale,
      );
    }

    final variantIdx = await _nextVariantIndex(userId, parentSuggestion.id);
    final explAr = leafCard.explanation(true);
    final explEn = leafCard.explanation(false);

    return MusaidGuidanceResult(
      category: parentSuggestion.category,
      source: MusaidResolutionSource.suggestion,
      suggestionId: parentSuggestion.id,
      summaryAr: explAr.isNotEmpty
          ? explAr
          : parentSuggestion.summaryAtIndex(variantIdx, isArabic: true),
      summaryEn: explEn.isNotEmpty
          ? explEn
          : parentSuggestion.summaryAtIndex(variantIdx, isArabic: false),
      primaryStep: adjusted.primary,
      alternatives: adjusted.alternatives,
      suggestSpecialistForRepeat: repeatSpecialist,
      awardedFirstUseCoin: awardedCoin,
    );
  }

  /// Advances and returns a per-user, per-suggestion rotation index so repeat
  /// taps automatically cycle through response variants without feeling robotic.
  Future<int> _nextVariantIndex(String? userId, String suggestionId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = 'musaid_var_${userId ?? 'anon'}_$suggestionId';
      final current = prefs.getInt(key) ?? 0;
      await prefs.setInt(key, current + 1);
      return current;
    } catch (_) {
      return DateTime.now().second;
    }
  }

  /// Resolve free-text user input following the strict zero-waste cascade:
  /// 1) Spam/abuse local check (0 tokens, 0 quota)
  /// 2) Local crisis detector (0 tokens, 0 quota -> Safety Screen + name-only admin alert)
  /// 3) Local dashboard suggestion & JSON keyword matcher (0 tokens, 0 quota)
  /// 4) Local normalized cache (0 tokens, 0 quota)
  /// 5) Last-resort Cloud Function classifier (1/day Free, 5/day Premium, monthly cap)
  Future<MusaidGuidanceResult> resolveFreeText({
    required String rawInput,
    required MusaidConfig config,
    required String? userId,
    required String userName,
    required bool isPremium,
    String? locale,
  }) async {
    final trimmed = MusaidLocalMatcher.sanitizeForClassifier(rawInput);

    // 1. Spam / gibberish / abusive noise check
    if (MusaidLocalMatcher.isSpamOrAbusive(trimmed)) {
      return MusaidGuidanceResult(
        category: MusaidCategory.unsure,
        source: MusaidResolutionSource.spamBlocked,
        summaryAr:
            'ما قدرت أفهم الرسالة بوضوح. تقدر تكتب إحساسك ببساطة أو تختار من الاقتراحات الجاهزة.',
        summaryEn:
            'I could not understand that clearly. Feel free to describe how you feel in simple words or pick one of the suggestions.',
        primaryStep: MusaidStepLibrary.writeInJournal(),
        alternatives: [
          MusaidStepLibrary.breathing3Min(),
          MusaidStepLibrary.talkToSupport(),
        ],
        noticeAr: 'لم يتم خصم أي محاولة من حصتك اليومية.',
        noticeEn: 'No daily free-text credit was used.',
      );
    }

    // 2. Local Crisis / Danger check BEFORE any AI call (0 tokens, 0 quota)
    if (MusaidLocalMatcher.isCrisisOrDanger(trimmed)) {
      await _triggerRiskAlert(userId: userId, userName: userName);
      return _buildDangerResult();
    }

    final normalized = MusaidLocalMatcher.normalize(trimmed);

    // 3. Local suggestion title & JSON keyword matcher (0 tokens, 0 quota)
    final localMatch = MusaidLocalMatcher.matchLocalCategory(
      trimmed,
      config.suggestions,
    );
    if (localMatch != null) {
      _normalizedCache[normalized] = localMatch;
      return _finalizeCategoryResult(
        category: localMatch,
        source: MusaidResolutionSource.localJson,
        config: config,
        userId: userId,
        locale: locale,
      );
    }

    // 4. Local normalized cache hit (0 tokens, 0 quota)
    final cached = _normalizedCache[normalized];
    if (cached != null) {
      return _finalizeCategoryResult(
        category: cached,
        source: MusaidResolutionSource.cache,
        config: config,
        userId: userId,
        locale: locale,
      );
    }

    // 5. Last-resort lightweight AI classifier (daily quota + monthly cost cap)
    final dailyLimit = isPremium
        ? config.premiumDailyAiLimit
        : config.freeDailyAiLimit;
    final usedToday = await getDailyAiUsageCount(userId);
    if (usedToday >= dailyLimit) {
      return MusaidGuidanceResult(
        category: MusaidCategory.other,
        source: MusaidResolutionSource.quotaExceeded,
        summaryAr: isPremium
            ? 'وصلت لحد الاستخدام اليومي للمحادثة الذكية. البطاقات والاقتراحات الجاهزة شغالة معاك بدون أي قيود.'
            : 'وصلت لحد الاستخدام اليومي للمحادثة الذكية. البطاقات والاقتراحات الجاهزة متاحة ليك دايماً بدون قيود، أو اشترك في بريميوم لمساحة أكبر.',
        summaryEn: isPremium
            ? "You reached today's AI chat usage limit. Pre-built cards and suggestions remain unlimited."
            : "You've reached today's AI chat usage limit. All pre-built cards remain unlimited, or upgrade to Premium for more.",
        primaryStep: MusaidStepLibrary.breathing3Min(),
        alternatives: [
          MusaidStepLibrary.writeInJournal(),
          MusaidStepLibrary.talkToSupport(),
        ],
      );
    }

    try {
      final callable = _functions.httpsCallable('classifyMusaidInput');
      final response = await callable.call<Map<String, dynamic>>({
        'text': trimmed,
        'isPremium': isPremium,
      });
      final data = Map<String, dynamic>.from(response.data);

      if (data['monthlyCapReached'] == true) {
        return MusaidGuidanceResult(
          category: MusaidCategory.other,
          source: MusaidResolutionSource.monthlyCapReached,
          summaryAr:
              'الكتابة الحرة الذكية متوقفة مؤقتاً هذا الشهر، لكن كل الاقتراحات والبطاقات الجاهزة شغالة معاك عادي.',
          summaryEn:
              'Smart free-text is temporarily paused for the month, while all pre-built cards remain fully available.',
          primaryStep: MusaidStepLibrary.breathing3Min(),
          alternatives: [
            MusaidStepLibrary.writeInJournal(),
            MusaidStepLibrary.talkToSupport(),
          ],
        );
      }

      final category = MusaidCategory.fromKey(data['category'] as String?);
      if (category == MusaidCategory.danger) {
        await _triggerRiskAlert(userId: userId, userName: userName);
        return _buildDangerResult();
      }

      _normalizedCache[normalized] = category;
      await _incrementDailyAiUsage(userId);
      return _finalizeCategoryResult(
        category: category,
        source: MusaidResolutionSource.aiClassifier,
        config: config,
        userId: userId,
        locale: locale,
      );
    } catch (e) {
      debugPrint('MusaidService AI classifier fallback error: $e');
      // Graceful offline/error fallback without consuming user quota
      return _finalizeCategoryResult(
        category: MusaidCategory.unsure,
        source: MusaidResolutionSource.localJson,
        config: config,
        userId: userId,
        locale: locale,
      );
    }
  }

  Future<MusaidGuidanceResult> _finalizeCategoryResult({
    required MusaidCategory category,
    required MusaidResolutionSource source,
    required MusaidConfig config,
    required String? userId,
    String? locale,
  }) async {
    final template = config.suggestions
            .where((s) => s.category == category && s.isActive)
            .firstOrNull ??
        MusaidConfig.defaultSuggestions()
            .where((s) => s.category == category)
            .firstOrNull ??
        MusaidConfig.defaultSuggestions().last;

    final lastExerciseId = await _getLastExerciseId(userId);
    final adjusted = MusaidLocalMatcher.applyAntiRepeat(
      primary: template.primaryStep,
      alternatives: template.alternativeSteps,
      lastSuggestedExerciseId: lastExerciseId,
    );

    if (adjusted.primary.isExercise) {
      await _recordLastExerciseId(userId, adjusted.primary.id);
    }

    final awardedCoin = await _maybeAwardFirstUseCoin(userId, config);
    final repeatSpecialist = await _recordCategoryAndCheckWeeklyRepeat(
      userId,
      category,
    );

    await _logAnonymousEvent(
      type: source == MusaidResolutionSource.aiClassifier
          ? 'free_text_ai'
          : 'free_text_local',
      category: category,
      suggestionId: template.id,
    );
    if (config.nextDayFollowUpEnabled && userId != null && userId.isNotEmpty) {
      await _queueNextDayFollowUp(userId, category, locale: locale);
    }

    final variantIdx = await _nextVariantIndex(userId, template.id);

    return MusaidGuidanceResult(
      category: category,
      source: source,
      suggestionId: template.id,
      summaryAr: template.summaryAtIndex(variantIdx, isArabic: true),
      summaryEn: template.summaryAtIndex(variantIdx, isArabic: false),
      primaryStep: adjusted.primary,
      alternatives: adjusted.alternatives,
      suggestSpecialistForRepeat: repeatSpecialist,
      awardedFirstUseCoin: awardedCoin,
    );
  }

  MusaidGuidanceResult _buildDangerResult() {
    return MusaidGuidanceResult(
      category: MusaidCategory.danger,
      source: MusaidResolutionSource.localCrisis,
      empathyAr: 'سلامتك أهم من أي حاجة هسي',
      empathyEn: 'Your safety comes first right now',
      summaryAr: kMusaidFixedCrisisMessageAr,
      summaryEn: kMusaidFixedCrisisMessageEn,
      primaryStep: MusaidStepLibrary.talkToSupport(),
      alternatives: [MusaidStepLibrary.bookSpecialist()],
      isDanger: true,
    );
  }

  /// Writes a privacy-safe risk alert containing ONLY client name, userId,
  /// timestamp, and status — NEVER the raw crisis message text.
  Future<void> _triggerRiskAlert({
    required String? userId,
    required String userName,
  }) async {
    try {
      await _firestore.collection('musaid_risk_alerts').add({
        'user_id': userId ?? 'anonymous',
        'user_name': userName.trim().isNotEmpty ? userName.trim() : 'مستخدم',
        'status': 'new',
        'created_at': FieldValue.serverTimestamp(),
        'updated_at': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('Failed to write musaid_risk_alerts: $e');
    }
  }

  /// Record "فادتني؟" feedback (anonymous aggregate).
  Future<void> submitHelpfulFeedback({
    required String? suggestionId,
    required MusaidCategory category,
    required bool helpful,
  }) async {
    await _logAnonymousEvent(
      type: 'helpful_feedback',
      category: category,
      suggestionId: suggestionId,
      helpful: helpful,
    );
    if (suggestionId == null || suggestionId.isEmpty) return;
    try {
      await _firestore
          .collection('musaid_suggestion_stats')
          .doc(suggestionId)
          .set({
            helpful ? 'helpful_yes' : 'helpful_no': FieldValue.increment(1),
            'updated_at': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
    } catch (_) {
      // Non-blocking anonymous aggregate write.
    }
  }

  /// Record Stage 5 post-exercise feeling ('better' | 'slightly' | 'still_tense').
  Future<void> submitPostExerciseOutcome({
    required MusaidCategory category,
    required String outcome,
  }) async {
    await _logAnonymousEvent(
      type: 'post_exercise_outcome',
      category: category,
      feelingAfter: outcome,
    );
  }

  /// Log conversion click (subscription or booking CTA clicked from Musaid).
  Future<void> logConversionClick(String target) async {
    await _logAnonymousEvent(
      type: 'conversion_$target',
      category: MusaidCategory.other,
    );
  }

  /// Sends a free-text message to the real Gemini-powered `chatWithMusaidSanad`
  /// Cloud Function with server-enforced daily limits and crisis protection.
  Future<MusaidChatTurnResult> sendFreeTextChatMessage({
    required String rawInput,
    required List<MusaidChatMessage> history,
    required MusaidConfig config,
    required String? userId,
    required String userName,
    required bool isPremium,
    required bool isArabic,
  }) async {
    final cleaned = rawInput.replaceAll(RegExp(r'\s+'), ' ').trim();
    final message = cleaned.length <= 600 ? cleaned : cleaned.substring(0, 600);
    final dailyLimit = isPremium
        ? config.premiumDailyChatLimit
        : config.freeDailyChatLimit;

    if (message.isEmpty) {
      return MusaidChatTurnResult(
        dailyLimit: dailyLimit,
        errorMessage: isArabic ? 'اكتب رسالتك أولاً.' : 'Write your message first.',
      );
    }

    // 1. Local crisis pre-check BEFORE touching quotas or AI (0 tokens, privacy-safe)
    if (MusaidLocalMatcher.isCrisisOrDanger(message)) {
      await _triggerRiskAlert(userId: userId, userName: userName);
      return MusaidChatTurnResult(isDanger: true, dailyLimit: dailyLimit);
    }

    try {
      final callable = _functions.httpsCallable(
        'chatWithMusaidSanad',
        options: HttpsCallableOptions(timeout: const Duration(seconds: 45)),
      );
      final response = await callable.call<Map<String, dynamic>>({
        'message': message,
        'history': history
            .map((m) => {'role': m.role, 'content': m.content})
            .toList(),
        'locale': isArabic ? 'ar' : 'en',
        'userName': userName,
      });
      final data = Map<String, dynamic>.from(response.data);

      if (data['isDanger'] == true) {
        return MusaidChatTurnResult(isDanger: true, dailyLimit: dailyLimit);
      }

      final usedToday = (data['usedToday'] as num?)?.toInt() ?? 0;
      final serverLimit = (data['dailyLimit'] as num?)?.toInt() ?? dailyLimit;
      final remaining =
          (data['remainingToday'] as num?)?.toInt() ??
          (serverLimit - usedToday).clamp(0, serverLimit);

      await _setDailyChatUsageCache(userId, usedToday);

      if (data['quotaExceeded'] == true) {
        return MusaidChatTurnResult(
          quotaExceeded: true,
          usedToday: usedToday,
          dailyLimit: serverLimit,
          remainingToday: 0,
        );
      }

      if (data['monthlyCapReached'] == true) {
        return MusaidChatTurnResult(
          monthlyCapReached: true,
          usedToday: usedToday,
          dailyLimit: serverLimit,
          remainingToday: 0,
        );
      }

      final reply = (data['reply'] as String? ?? '').trim();
      final awardedCoin = await _maybeAwardFirstUseCoin(userId, config);
      await _logAnonymousEvent(
        type: 'free_text_ai',
        category: MusaidCategory.other,
      );

      return MusaidChatTurnResult(
        reply: reply,
        usedToday: usedToday,
        dailyLimit: serverLimit,
        remainingToday: remaining,
        model: data['model'] as String?,
        awardedFirstUseCoin: awardedCoin,
      );
    } catch (e) {
      debugPrint('MusaidService chatWithMusaidSanad error: $e');
      return MusaidChatTurnResult(
        dailyLimit: dailyLimit,
        errorMessage: isArabic
            ? 'تعذّر الوصول لمساعد سند الذكي الآن. جرب مرة أخرى أو استخدم البطاقات الجاهزة مجاناً.'
            : 'Could not reach Musaid Sanad AI right now. Please try again or use the free quick cards.',
      );
    }
  }

  Future<int> getDailyChatUsageCount(String? userId) async {
    final prefs = await SharedPreferences.getInstance();
    final key = 'musaid_chat_uses_${userId ?? 'guest'}_${_todayKey()}';
    var count = prefs.getInt(key) ?? 0;

    if (userId != null && userId.isNotEmpty) {
      try {
        final nowUtc = DateTime.now().toUtc();
        final utcKey =
            '${nowUtc.year}-${nowUtc.month.toString().padLeft(2, '0')}-${nowUtc.day.toString().padLeft(2, '0')}';
        final snap = await _firestore
            .collection('musaid_chat_daily_usage')
            .doc('${userId}_$utcKey')
            .get();
        if (snap.exists) {
          final serverCount = (snap.data()?['count'] as num?)?.toInt() ?? 0;
          if (serverCount > count) {
            count = serverCount;
            await prefs.setInt(key, count);
          }
        }
      } catch (_) {
        // Non-fatal fallback to local cache
      }
    }
    return count;
  }

  Future<void> _setDailyChatUsageCache(String? userId, int count) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = 'musaid_chat_uses_${userId ?? 'guest'}_${_todayKey()}';
      await prefs.setInt(key, count);
    } catch (_) {}
  }

  Future<int> getDailyAiUsageCount(String? userId) async {
    final prefs = await SharedPreferences.getInstance();
    final storageName = 'musaid_ai_uses_${userId ?? 'guest'}_${_todayKey()}';
    return prefs.getInt(storageName) ?? 0;
  }

  Future<void> _incrementDailyAiUsage(String? userId) async {
    final prefs = await SharedPreferences.getInstance();
    final storageName = 'musaid_ai_uses_${userId ?? 'guest'}_${_todayKey()}';
    final next = (prefs.getInt(storageName) ?? 0) + 1;
    await prefs.setInt(storageName, next);
  }

  /// Post-mood card guard: returns true at most once per calendar day per mood.
  Future<bool> shouldShowPostMoodCard(String moodKey) async {
    final prefs = await SharedPreferences.getInstance();
    final storageName = 'musaid_post_mood_${moodKey}_${_todayKey()}';
    return !(prefs.getBool(storageName) ?? false);
  }

  Future<void> markPostMoodCardShown(String moodKey) async {
    final prefs = await SharedPreferences.getInstance();
    final storageName = 'musaid_post_mood_${moodKey}_${_todayKey()}';
    await prefs.setBool(storageName, true);
  }

  Future<String?> _getLastExerciseId(String? userId) async {
    final prefs = await SharedPreferences.getInstance();
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    final yKey =
        '${yesterday.year}-${yesterday.month.toString().padLeft(2, '0')}-${yesterday.day.toString().padLeft(2, '0')}';
    return prefs.getString('musaid_last_ex_${userId ?? 'guest'}_$yKey') ??
        prefs.getString('musaid_last_ex_${userId ?? 'guest'}_${_todayKey()}');
  }

  Future<void> _recordLastExerciseId(String? userId, String exerciseId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'musaid_last_ex_${userId ?? 'guest'}_${_todayKey()}',
      exerciseId,
    );
  }

  /// Track category hits over rolling 7 days; return true at 3+ hits to suggest a specialist.
  Future<bool> _recordCategoryAndCheckWeeklyRepeat(
    String? userId,
    MusaidCategory category,
  ) async {
    if (category == MusaidCategory.danger || category == MusaidCategory.other) {
      return false;
    }
    final prefs = await SharedPreferences.getInstance();
    final storageName = 'musaid_cat_hits_${userId ?? 'guest'}_${category.key}';
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    const sevenDaysMs = 7 * 24 * 60 * 60 * 1000;
    final existing = prefs.getStringList(storageName) ?? const [];
    final recent = existing
        .map(int.tryParse)
        .whereType<int>()
        .where((ts) => nowMs - ts <= sevenDaysMs)
        .toList()
      ..add(nowMs);
    await prefs.setStringList(storageName, recent.map((e) => e.toString()).toList());
    return recent.length >= 3;
  }

  /// Award +1 gold coin ONCE per user on first-ever Musaid Sanad use.
  Future<bool> _maybeAwardFirstUseCoin(
    String? userId,
    MusaidConfig config,
  ) async {
    if (!config.firstUseCoinEnabled || userId == null || userId.isEmpty) {
      return false;
    }
    final prefs = await SharedPreferences.getInstance();
    final localFlag = 'musaid_first_coin_$userId';
    if (prefs.getBool(localFlag) == true) return false;

    try {
      final callable = _functions.httpsCallable('awardMusaidFirstUseCoin');
      final res = await callable.call<Map<String, dynamic>>();
      final awarded = res.data['awarded'] == true;
      await prefs.setBool(localFlag, true);
      return awarded;
    } catch (_) {
      return false;
    }
  }

  Future<void> _queueNextDayFollowUp(
    String userId,
    MusaidCategory category, {
    String? locale,
  }) async {
    try {
      final tomorrow = DateTime.now().add(const Duration(hours: 20));
      final docId = '${userId}_${_todayKey()}';
      await _firestore.collection('musaid_followup_queue').doc(docId).set({
        'user_id': userId,
        'category': category.key,
        if (locale != null && locale.trim().isNotEmpty) 'locale': locale.trim(),
        'send_after': Timestamp.fromDate(tomorrow),
        'sent': false,
        'created_at': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {
      // Best-effort non-blocking queue
    }
  }

  Future<void> _logAnonymousEvent({
    required String type,
    required MusaidCategory category,
    String? suggestionId,
    bool? helpful,
    String? feelingAfter,
  }) async {
    try {
      await _firestore.collection('musaid_events').add({
        'type': type,
        'category': category.key,
        if (suggestionId != null) 'suggestion_id': suggestionId,
        if (helpful != null) 'helpful': helpful,
        if (feelingAfter != null) 'feeling_after': feelingAfter,
        'date_key': _todayKey(),
        'month_key': _monthKey(),
        'created_at': FieldValue.serverTimestamp(),
      });
    } catch (_) {
      // Anonymous analytics must never block user flow
    }
  }

  Future<void> _incrementSuggestionClick(String suggestionId) async {
    try {
      await _firestore.collection('musaid_suggestion_stats').doc(suggestionId).set({
        'clicks': FieldValue.increment(1),
        'updated_at': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {}
  }

  // ── Admin Methods ──────────────────────────────────────────────────────────

  Future<void> saveConfig(MusaidConfig config) async {
    await _configRef.set(config.toMap(), SetOptions(merge: true));
  }

  /// Persists ONLY quota & monthly cap fields via merge so saving limits never
  /// races with or overwrites admin-managed suggestions/sub-cards.
  Future<void> saveQuotaSettings({
    required int freeDailyAiLimit,
    required int premiumDailyAiLimit,
    required int freeDailyChatLimit,
    required int premiumDailyChatLimit,
    required double monthlyCostCapUsd,
  }) async {
    await _configRef.set({
      'free_daily_ai_limit': freeDailyAiLimit,
      'premium_daily_ai_limit': premiumDailyAiLimit,
      'free_daily_chat_limit': freeDailyChatLimit,
      'premium_daily_chat_limit': premiumDailyChatLimit,
      'monthly_cost_cap_usd': monthlyCostCapUsd,
      'updated_at': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Stream<List<MusaidRiskAlert>> watchRiskAlerts() {
    return _firestore
        .collection('musaid_risk_alerts')
        .orderBy('created_at', descending: true)
        .limit(50)
        .snapshots()
        .map((snap) => snap.docs.map(MusaidRiskAlert.fromFirestore).toList());
  }

  Future<void> updateRiskAlertStatus(String alertId, String status) async {
    await _firestore.collection('musaid_risk_alerts').doc(alertId).update({
      'status': status,
      'updated_at': FieldValue.serverTimestamp(),
    });
  }

  Stream<Map<String, MusaidSuggestionStat>> watchSuggestionStats() {
    return _firestore
        .collection('musaid_suggestion_stats')
        .snapshots()
        .map((snap) {
          final map = <String, MusaidSuggestionStat>{};
          for (final doc in snap.docs) {
            map[doc.id] = MusaidSuggestionStat.fromFirestore(doc);
          }
          return map;
        });
  }

  Future<MusaidDashboardStats> fetchDashboardStats() async {
    try {
      final today = _todayKey();
      final month = _monthKey();
      final eventsSnap = await _firestore
          .collection('musaid_events')
          .where('month_key', isEqualTo: month)
          .limit(1000)
          .get();

      var todayUses = 0;
      var aiCalls = 0;
      var conversions = 0;
      var variantA = 0;
      var variantB = 0;
      for (final doc in eventsSnap.docs) {
        final d = doc.data();
        final type = d['type'] as String? ?? '';
        if (d['date_key'] == today &&
            (type == 'suggestion_tap' ||
                type == 'free_text_local' ||
                type == 'free_text_ai')) {
          todayUses++;
        }
        if (type == 'free_text_ai') aiCalls++;
        if (type.startsWith('conversion_')) {
          conversions++;
          if (type.endsWith('_variant_A')) variantA++;
          if (type.endsWith('_variant_B')) variantB++;
        }
      }

      // Flash-lite classifier cost estimate (~$0.00015 per 300-char / 80-token call)
      final estimatedCost = aiCalls * 0.00015;
      return MusaidDashboardStats(
        todayUses: todayUses,
        aiFreeTextCalls: aiCalls,
        estimatedMonthlyCostUsd: estimatedCost,
        conversions: conversions,
        conversionsVariantA: variantA,
        conversionsVariantB: variantB,
      );
    } catch (_) {
      return const MusaidDashboardStats();
    }
  }

  static String _todayKey() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  static String _monthKey() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}';
  }
}
