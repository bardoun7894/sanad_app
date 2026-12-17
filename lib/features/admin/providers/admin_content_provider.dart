import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../models/cms_models.dart';
import '../services/admin_chat_service.dart';

class AdminContentState {
  final bool isLoading;
  final String? error;
  final List<DailyQuote> quotes;
  final List<AppContent> contentList;
  final List<DailyChallenge> challenges;
  final List<JournalPromptCms> journalPrompts;
  final List<MoodAdvice> moodAdvice;

  const AdminContentState({
    this.isLoading = false,
    this.error,
    this.quotes = const [],
    this.contentList = const [],
    this.challenges = const [],
    this.journalPrompts = const [],
    this.moodAdvice = const [],
  });

  AdminContentState copyWith({
    bool? isLoading,
    String? error,
    List<DailyQuote>? quotes,
    List<AppContent>? contentList,
    List<DailyChallenge>? challenges,
    List<JournalPromptCms>? journalPrompts,
    List<MoodAdvice>? moodAdvice,
  }) {
    return AdminContentState(
      isLoading: isLoading ?? this.isLoading,
      error: error,
      quotes: quotes ?? this.quotes,
      contentList: contentList ?? this.contentList,
      challenges: challenges ?? this.challenges,
      journalPrompts: journalPrompts ?? this.journalPrompts,
      moodAdvice: moodAdvice ?? this.moodAdvice,
    );
  }
}

class AdminContentNotifier extends StateNotifier<AdminContentState> {
  final FirebaseFirestore? _firestoreOverride;
  final bool _isSeeded;

  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;

  AdminContentNotifier({FirebaseFirestore? firestore})
      : _firestoreOverride = firestore,
        _isSeeded = false,
        super(const AdminContentState());

  AdminContentNotifier.seeded(AdminContentState initialState)
      : _firestoreOverride = null,
        _isSeeded = true,
        super(initialState);

  /// Bump the shared content-revision doc so user-app listeners refetch.
  /// Best-effort — never throws upward.
  Future<void> _bumpContentRevision() async {
    try {
      await _firestore.collection('meta').doc('content_revision').set({
        'updated_at': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {
      // Never break a write because the signaling doc failed.
    }
  }

  /// Broadcast a content-event notification to every user.
  ///
  /// Best-effort: a failure here never aborts the underlying write. Used
  /// from the add*/update* flows when the admin opted in via the
  /// "Notify all users" checkbox on the form.
  Future<void> _maybeBroadcast({
    required bool notify,
    required String title,
    required String body,
    String? actionRoute,
  }) async {
    if (!notify) return;
    try {
      await AdminChatService().broadcastNotificationToAllUsers(
        title: title,
        body: body,
        actionRoute: actionRoute,
      );
    } catch (e) {
      debugPrint('[AdminContent] notification broadcast failed: $e');
    }
  }

  // --- Quotes ---

  Future<void> loadQuotes() async {
    if (_isSeeded) return;
    state = state.copyWith(isLoading: true, error: null);
    try {
      // Do NOT use `.orderBy('publish_date')` — Firestore silently omits docs
      // keyed by `scheduled_date` (created by Monthly Calendar import). Fetch
      // bounded docs and sort descending in memory by resolved date.
      final snapshot = await _firestore
          .collection('daily_quotes')
          .limit(200)
          .get()
          .timeout(const Duration(seconds: 12));
      final quotes = <DailyQuote>[];
      for (final doc in snapshot.docs) {
        try {
          quotes.add(DailyQuote.fromFirestore(doc));
        } catch (e) {
          debugPrint('[AdminContent] skipped malformed quote ${doc.id}: $e');
        }
      }
      quotes.sort((a, b) {
        final da = a.publishDate ?? DateTime.fromMillisecondsSinceEpoch(0);
        final db = b.publishDate ?? DateTime.fromMillisecondsSinceEpoch(0);
        return db.compareTo(da);
      });
      state = state.copyWith(isLoading: false, quotes: quotes, error: null);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  Future<void> addQuote(DailyQuote quote, {bool notifyUsers = false}) async {
    state = state.copyWith(isLoading: true);
    try {
      await _firestore.collection('daily_quotes').add(quote.toMap());
      await _maybeBroadcast(
        notify: notifyUsers,
        title: 'اقتباس جديد',
        body: quote.text,
        actionRoute: '/home',
      );
      await loadQuotes(); // Refresh
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  Future<void> updateQuote(DailyQuote quote, {bool notifyUsers = false}) async {
    state = state.copyWith(isLoading: true);
    try {
      await _firestore
          .collection('daily_quotes')
          .doc(quote.id)
          .update(quote.toMap());
      await _maybeBroadcast(
        notify: notifyUsers,
        title: 'تحديث الاقتباس',
        body: quote.text,
        actionRoute: '/home',
      );
      await loadQuotes();
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  Future<void> deleteQuote(String quoteId) async {
    state = state.copyWith(isLoading: true);
    try {
      await _firestore.collection('daily_quotes').doc(quoteId).delete();
      await loadQuotes();
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  Future<void> _commitChunkedIds(
    List<String> ids,
    void Function(WriteBatch batch, DocumentReference<Map<String, dynamic>> ref)
        apply,
    String collection,
  ) async {
    const chunkSize = 400;
    for (var i = 0; i < ids.length; i += chunkSize) {
      final chunk = ids.sublist(
        i,
        i + chunkSize > ids.length ? ids.length : i + chunkSize,
      );
      final batch = _firestore.batch();
      for (final id in chunk) {
        apply(batch, _firestore.collection(collection).doc(id));
      }
      await batch.commit();
    }
  }

  Future<void> bulkSetQuotesActive(List<String> quoteIds, bool isActive) async {
    if (quoteIds.isEmpty) return;
    state = state.copyWith(isLoading: true, error: null);
    try {
      await _commitChunkedIds(
        quoteIds,
        (batch, ref) => batch.update(ref, {'is_active': isActive}),
        'daily_quotes',
      );
      await _bumpContentRevision();
      await loadQuotes();
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  Future<void> bulkDeleteQuotes(List<String> quoteIds) async {
    if (quoteIds.isEmpty) return;
    state = state.copyWith(isLoading: true, error: null);
    try {
      await _commitChunkedIds(
        quoteIds,
        (batch, ref) => batch.delete(ref),
        'daily_quotes',
      );
      await _bumpContentRevision();
      await loadQuotes();
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  // --- Content (Articles/Recommendations) ---

  Future<void> loadContent() async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      // Do NOT use `.orderBy('created_at')` here — Firestore silently drops
      // content docs missing `created_at` (causing 162 vs 187 mismatch with
      // Dashboard). Fetch all docs and sort newest-first locally.
      final snapshot = await _firestore.collection('content').get();
      final content = snapshot.docs
          .map((doc) => AppContent.fromFirestore(doc))
          .toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      state = state.copyWith(isLoading: false, contentList: content);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  Future<void> addContent(AppContent content, {bool notifyUsers = false}) async {
    state = state.copyWith(isLoading: true);
    try {
      await _firestore.collection('content').add(content.toMap());
      await _bumpContentRevision();
      await _maybeBroadcast(
        notify: content.isPublished && notifyUsers,
        title: _newContentTitle(content),
        body: content.title,
        actionRoute: _routeForContent(content),
      );
      await loadContent();
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  Future<void> deleteContent(String contentId) async {
    state = state.copyWith(isLoading: true);
    try {
      await _firestore.collection('content').doc(contentId).delete();
      await _bumpContentRevision();
      await loadContent();
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  Future<void> updateContent(
    AppContent content, {
    bool notifyUsers = false,
  }) async {
    state = state.copyWith(isLoading: true);
    try {
      await _firestore
          .collection('content')
          .doc(content.id)
          .update(content.toMap());
      await _bumpContentRevision();
      await _maybeBroadcast(
        notify: content.isPublished && notifyUsers,
        title: _updateContentTitle(content),
        body: content.title,
        actionRoute: _routeForContent(content),
      );
      await loadContent();
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  Future<void> bulkSetContentPublished(
    List<String> contentIds,
    bool isPublished,
  ) async {
    if (contentIds.isEmpty) return;
    state = state.copyWith(isLoading: true, error: null);
    try {
      await _commitChunkedIds(
        contentIds,
        (batch, ref) => batch.update(ref, {'is_published': isPublished}),
        'content',
      );
      await _bumpContentRevision();
      await loadContent();
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  Future<void> bulkUpdateContentCategory(
    List<String> contentIds,
    String category,
  ) async {
    if (contentIds.isEmpty) return;
    state = state.copyWith(isLoading: true, error: null);
    try {
      await _commitChunkedIds(
        contentIds,
        (batch, ref) => batch.update(ref, {'category': category}),
        'content',
      );
      await _bumpContentRevision();
      await loadContent();
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  Future<void> bulkDeleteContent(List<String> contentIds) async {
    if (contentIds.isEmpty) return;
    state = state.copyWith(isLoading: true, error: null);
    try {
      await _commitChunkedIds(
        contentIds,
        (batch, ref) => batch.delete(ref),
        'content',
      );
      await _bumpContentRevision();
      await loadContent();
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  String _newContentTitle(AppContent c) {
    switch (c.type) {
      case ContentType.article:
        return 'مقال جديد';
      case ContentType.exercise:
        return 'تمرين جديد';
      case ContentType.video:
        return 'فيديو جديد';
    }
  }

  String _updateContentTitle(AppContent c) {
    switch (c.type) {
      case ContentType.article:
        return 'تم تحديث مقال';
      case ContentType.exercise:
        return 'تم تحديث تمرين';
      case ContentType.video:
        return 'تم تحديث فيديو';
    }
  }

  String _routeForContent(AppContent c) {
    switch (c.type) {
      case ContentType.article:
        return '/blog';
      case ContentType.exercise:
        return '/exercises';
      case ContentType.video:
        return '/sanad-tube';
    }
  }

  // --- Daily Challenges ---

  Future<void> loadChallenges() async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      // Do NOT use orderBy('order') in the query: Firestore silently drops
      // documents missing the field, which hid every seeded challenge that
      // lacked an `order` value from the admin list. Fetch all and sort
      // client-side instead (fromFirestore reads a missing `order` as 0, so
      // unordered seeds cluster first; tiebreak by id for stable display).
      final snapshot = await _firestore.collection('daily_challenges').get();
      final challenges = snapshot.docs
          .map((doc) => DailyChallenge.fromFirestore(doc))
          .toList()
        ..sort((a, b) {
          if (a.order != b.order) return a.order.compareTo(b.order);
          return a.id.compareTo(b.id);
        });
      state = state.copyWith(isLoading: false, challenges: challenges);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  Future<void> addChallenge(
    DailyChallenge challenge, {
    bool notifyUsers = false,
  }) async {
    state = state.copyWith(isLoading: true);
    try {
      await _firestore.collection('daily_challenges').add(challenge.toMap());
      await _maybeBroadcast(
        notify: notifyUsers,
        title: 'تحدٍ جديد',
        body: challenge.title,
        actionRoute: '/home',
      );
      await loadChallenges();
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  Future<void> updateChallenge(
    DailyChallenge challenge, {
    bool notifyUsers = false,
  }) async {
    state = state.copyWith(isLoading: true);
    try {
      await _firestore
          .collection('daily_challenges')
          .doc(challenge.id)
          .update(challenge.toMap());
      await _maybeBroadcast(
        notify: notifyUsers,
        title: 'تم تحديث التحدي',
        body: challenge.title,
        actionRoute: '/home',
      );
      await loadChallenges();
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  Future<void> deleteChallenge(String challengeId) async {
    state = state.copyWith(isLoading: true);
    try {
      await _firestore.collection('daily_challenges').doc(challengeId).delete();
      await loadChallenges();
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  // --- Journaling Prompts (مذكرتي) ---

  Future<void> loadJournalPrompts() async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      // Fetch all + sort client-side (avoid Firestore dropping docs missing `order`).
      final snapshot = await _firestore.collection('journaling_prompts').get();
      final prompts = snapshot.docs
          .map((doc) => JournalPromptCms.fromFirestore(doc))
          .toList()
        ..sort((a, b) {
          if (a.order != b.order) return a.order.compareTo(b.order);
          return a.id.compareTo(b.id);
        });
      state = state.copyWith(isLoading: false, journalPrompts: prompts);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  Future<void> addJournalPrompt(JournalPromptCms prompt) async {
    state = state.copyWith(isLoading: true);
    try {
      await _firestore.collection('journaling_prompts').add(prompt.toMap());
      await _bumpContentRevision();
      await loadJournalPrompts();
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  Future<void> updateJournalPrompt(JournalPromptCms prompt) async {
    state = state.copyWith(isLoading: true);
    try {
      await _firestore
          .collection('journaling_prompts')
          .doc(prompt.id)
          .update(prompt.toMap());
      await _bumpContentRevision();
      await loadJournalPrompts();
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  Future<void> deleteJournalPrompt(String promptId) async {
    state = state.copyWith(isLoading: true);
    try {
      await _firestore
          .collection('journaling_prompts')
          .doc(promptId)
          .delete();
      await _bumpContentRevision();
      await loadJournalPrompts();
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  // --- Mood Advice (مذكرتي) ---

  Future<void> loadMoodAdvice() async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final snapshot = await _firestore.collection('mood_advice').get();
      final advice =
          snapshot.docs.map((doc) => MoodAdvice.fromFirestore(doc)).toList();
      state = state.copyWith(isLoading: false, moodAdvice: advice);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  /// Create/overwrite the advice doc for a mood (doc id = mood name).
  Future<void> saveMoodAdvice(MoodAdvice advice) async {
    state = state.copyWith(isLoading: true);
    try {
      await _firestore
          .collection('mood_advice')
          .doc(advice.mood)
          .set(advice.toMap());
      await _bumpContentRevision();
      await loadMoodAdvice();
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  /// Load all content types at once
  Future<void> loadAll() async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      await Future.wait([
        loadQuotes(),
        loadContent(),
        loadChallenges(),
      ]);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }
}

final adminContentProvider =
    StateNotifierProvider<AdminContentNotifier, AdminContentState>((ref) {
      return AdminContentNotifier();
    });
