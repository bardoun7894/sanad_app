import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Per-content performance, completions, 7-day conversion attribution
/// (subscriptions & bookings), and honest explicit rating model for the
/// Admin Analytics dashboard.
class ContentConversionMetric {
  final String contentId;
  final String title;
  final String type; // 'article' | 'exercise' | 'video'
  final String category;
  final bool isPublished;
  final int views;
  final int uniqueViewers;
  final int completions;
  final int subscriptionConversions;
  final int bookingConversions;
  final double? ratingScore; // 1.0 - 5.0, or null when unrated (never fake 3.0)
  final int ratingCount;
  final bool isRatingExplicit;

  const ContentConversionMetric({
    required this.contentId,
    required this.title,
    required this.type,
    required this.category,
    required this.isPublished,
    required this.views,
    required this.uniqueViewers,
    this.completions = 0,
    required this.subscriptionConversions,
    required this.bookingConversions,
    required this.ratingScore,
    required this.ratingCount,
    required this.isRatingExplicit,
  });

  int get _rateDenominator => uniqueViewers > 0 ? uniqueViewers : views;

  double get completionRate =>
      views > 0 ? ((completions / views) * 100.0).clamp(0.0, 100.0) : 0.0;

  double get subscriptionConversionRate => _rateDenominator > 0
      ? ((subscriptionConversions / _rateDenominator) * 100.0).clamp(0.0, 100.0)
      : 0.0;

  double get bookingConversionRate => _rateDenominator > 0
      ? ((bookingConversions / _rateDenominator) * 100.0).clamp(0.0, 100.0)
      : 0.0;

  double get combinedConversionRate => _rateDenominator > 0
      ? (((subscriptionConversions + bookingConversions) / _rateDenominator) *
              100.0)
          .clamp(0.0, 100.0)
      : 0.0;

  factory ContentConversionMetric.fromMap(Map<String, dynamic> map) {
    final rawScore = map['ratingScore'];
    final ratingCount = (map['ratingCount'] as num?)?.toInt() ?? 0;
    final parsedScore = rawScore is num && ratingCount > 0 && rawScore > 0
        ? double.parse(rawScore.toDouble().clamp(1.0, 5.0).toStringAsFixed(1))
        : null;

    return ContentConversionMetric(
      contentId: (map['contentId'] ?? '').toString(),
      title: (map['title'] ?? 'بدون عنوان').toString(),
      type: (map['type'] ?? 'article').toString(),
      category: (map['category'] ?? 'عام').toString(),
      isPublished: map['isPublished'] == true,
      views: (map['views'] as num?)?.toInt() ?? 0,
      uniqueViewers: (map['uniqueViewers'] as num?)?.toInt() ?? 0,
      completions: (map['completions'] as num?)?.toInt() ?? 0,
      subscriptionConversions:
          (map['subscriptionConversions'] as num?)?.toInt() ?? 0,
      bookingConversions: (map['bookingConversions'] as num?)?.toInt() ?? 0,
      ratingScore: parsedScore,
      ratingCount: ratingCount,
      isRatingExplicit: map['isRatingExplicit'] == true && parsedScore != null,
    );
  }
}

class ContentConversionAnalyticsState {
  final bool isLoading;
  final String? error;
  final List<ContentConversionMetric> metrics;
  final bool hasLiveTelemetry;
  final DateTime? generatedAt;
  final bool cached;

  const ContentConversionAnalyticsState({
    this.isLoading = false,
    this.error,
    this.metrics = const [],
    this.hasLiveTelemetry = false,
    this.generatedAt,
    this.cached = false,
  });

  int get totalViews => metrics.fold(0, (acc, m) => acc + m.views);
  int get totalCompletions => metrics.fold(0, (acc, m) => acc + m.completions);
  int get totalSubscriptions =>
      metrics.fold(0, (acc, m) => acc + m.subscriptionConversions);
  int get totalBookings =>
      metrics.fold(0, (acc, m) => acc + m.bookingConversions);

  int get ratedCount =>
      metrics.where((m) => m.ratingCount > 0 && m.ratingScore != null).length;

  /// Averages ONLY items with real explicit ratings (`ratingCount > 0`).
  /// Returns `null` when zero items are rated — never polluted by synthetic 3.0.
  double? get averageRatingScore {
    final rated = metrics
        .where((m) => m.ratingCount > 0 && m.ratingScore != null)
        .toList();
    if (rated.isEmpty) return null;
    final avg =
        rated.fold<double>(0.0, (acc, m) => acc + m.ratingScore!) / rated.length;
    return double.parse(avg.toStringAsFixed(1));
  }
}

const Set<String> _kPaidPaymentStatuses = {
  'completed',
  'paid',
  'active',
  'approved',
  'succeeded',
  'verified',
  'captured',
};

const Set<String> _kNonPaidPaymentStatuses = {
  'failed',
  'rejected',
  'cancelled',
  'canceled',
  'refunded',
  'pending',
  'expired',
};

bool _isPaidPayment(Map<String, dynamic> p) {
  final paymentStatus = (p['payment_status'] ?? '').toString().toLowerCase().trim();
  if (paymentStatus == 'paid') return true;
  final status = (p['status'] ?? '').toString().toLowerCase().trim();
  if (_kNonPaidPaymentStatuses.contains(status)) return false;
  if (_kPaidPaymentStatuses.contains(status)) return true;
  return status.isEmpty && p['paid_at'] != null;
}

/// Pure computation helper (100% unit-testable without live Firestore).
/// Computes real views, completions, 7-day subscription & booking attribution,
/// and nullable explicit ratings (zero synthetic 3.0/3.2 fallbacks).
List<ContentConversionMetric> computeContentConversionMetrics({
  required List<Map<String, dynamic>> contentDocs,
  List<Map<String, dynamic>> engagementEvents = const [],
  List<Map<String, dynamic>> journeyEvents = const [],
  required List<Map<String, dynamic>> bookings,
  required List<Map<String, dynamic>> payments,
  Duration attributionWindow = const Duration(days: 7),
}) {
  final allEvents =
      engagementEvents.isNotEmpty ? engagementEvents : journeyEvents;

  final userSubTimes = <String, List<DateTime>>{};
  for (final p in payments) {
    if (!_isPaidPayment(p)) continue;
    final uid = (p['user_id'] ?? p['uid'] ?? '').toString().trim();
    if (uid.isEmpty) continue;
    final ts = _parseDate(p['created_at'] ?? p['paid_at'] ?? p['updated_at']);
    if (ts != null) {
      userSubTimes.putIfAbsent(uid, () => []).add(ts);
    }
  }

  final userBookingTimes = <String, List<DateTime>>{};
  for (final b in bookings) {
    final uid = (b['client_id'] ?? b['user_id'] ?? '').toString().trim();
    final status = (b['status'] ?? '').toString().toLowerCase().trim();
    if (uid.isEmpty ||
        status == 'cancelled' ||
        status == 'canceled' ||
        status == 'rejected') {
      continue;
    }
    final ts = _parseDate(b['created_at'] ?? b['scheduled_time']);
    if (ts != null) {
      userBookingTimes.putIfAbsent(uid, () => []).add(ts);
    }
  }

  final eventsByContentId = <String, List<Map<String, dynamic>>>{};
  for (final ev in allEvents) {
    final contentId = (ev['content_id'] ?? ev['item_id'] ?? '').toString().trim();
    if (contentId.isNotEmpty) {
      eventsByContentId.putIfAbsent(contentId, () => []).add(ev);
    }
  }

  final results = <ContentConversionMetric>[];
  for (final doc in contentDocs) {
    final id = (doc['id'] ?? '').toString().trim();
    if (id.isEmpty) continue;
    final title = (doc['title'] ?? doc['title_en'] ?? 'بدون عنوان').toString();
    final type = (doc['type'] ?? 'article').toString();
    final category = (doc['category'] ?? 'عام').toString();
    final isPublished = doc['is_published'] == true;

    final directEvents = eventsByContentId[id] ?? const [];
    final viewers = <String>{};
    final completers = <String>{};
    final subConvertedUsers = <String>{};
    final bookingConvertedUsers = <String>{};
    int viewEvents = 0;
    int completeEvents = 0;

    for (final ev in directEvents) {
      final eventType =
          (ev['event_type'] ?? 'view').toString().toLowerCase().trim();
      final uid = (ev['uid'] ?? ev['user_id'] ?? '').toString().trim();

      if (eventType == 'complete') {
        completeEvents++;
        if (uid.isNotEmpty) {
          completers.add(uid);
          viewers.add(uid);
        }
      } else {
        viewEvents++;
        if (uid.isNotEmpty) viewers.add(uid);
      }

      if (uid.isEmpty) continue;
      final viewedAt =
          _parseDate(ev['created_at'] ?? ev['timestamp'] ?? ev['entered_at']);
      if (viewedAt == null) continue;

      final subs = userSubTimes[uid] ?? const [];
      if (subs.any((t) =>
          !t.isBefore(viewedAt) && t.difference(viewedAt) <= attributionWindow)) {
        subConvertedUsers.add(uid);
      }

      final bks = userBookingTimes[uid] ?? const [];
      if (bks.any((t) =>
          !t.isBefore(viewedAt) && t.difference(viewedAt) <= attributionWindow)) {
        bookingConvertedUsers.add(uid);
      }
    }

    final storedViews = (doc['views_count'] as num?)?.toInt() ?? 0;
    final storedCompletions = (doc['completions_count'] as num?)?.toInt() ?? 0;
    final views = [viewEvents, viewers.length, storedViews]
        .reduce((a, b) => a > b ? a : b);
    final completions = [completeEvents, completers.length, storedCompletions]
        .reduce((a, b) => a > b ? a : b);

    final storedSubs = (doc['subscription_conversions'] as num?)?.toInt() ?? 0;
    final storedBookings = (doc['booking_conversions'] as num?)?.toInt() ?? 0;
    final subCount =
        subConvertedUsers.length > storedSubs ? subConvertedUsers.length : storedSubs;
    final bookingCount = bookingConvertedUsers.length > storedBookings
        ? bookingConvertedUsers.length
        : storedBookings;

    final explicitAvg = (doc['rating_avg'] as num?)?.toDouble() ??
        (doc['admin_rating_score'] as num?)?.toDouble() ??
        0.0;
    final explicitCount = (doc['rating_count'] as num?)?.toInt() ?? 0;

    final bool hasRealRating = explicitCount > 0 && explicitAvg > 0;
    final double? ratingScore = hasRealRating
        ? double.parse(explicitAvg.clamp(1.0, 5.0).toStringAsFixed(1))
        : null;

    results.add(
      ContentConversionMetric(
        contentId: id,
        title: title,
        type: type,
        category: category,
        isPublished: isPublished,
        views: views,
        uniqueViewers: viewers.length,
        completions: completions,
        subscriptionConversions: subCount,
        bookingConversions: bookingCount,
        ratingScore: ratingScore,
        ratingCount: explicitCount,
        isRatingExplicit: hasRealRating,
      ),
    );
  }

  results.sort((a, b) {
    final convDiff = (b.subscriptionConversions + b.bookingConversions)
        .compareTo(a.subscriptionConversions + a.bookingConversions);
    if (convDiff != 0) return convDiff;
    if (b.views != a.views) return b.views.compareTo(a.views);
    final scoreA = a.ratingScore ?? -1.0;
    final scoreB = b.ratingScore ?? -1.0;
    return scoreB.compareTo(scoreA);
  });

  return results;
}

DateTime? _parseDate(dynamic raw) {
  if (raw == null) return null;
  if (raw is Timestamp) return raw.toDate();
  if (raw is DateTime) return raw;
  if (raw is String) return DateTime.tryParse(raw);
  if (raw is int) return DateTime.fromMillisecondsSinceEpoch(raw);
  return null;
}

class ContentConversionAnalyticsNotifier
    extends StateNotifier<ContentConversionAnalyticsState> {
  final FirebaseFirestore? _firestore;
  final FirebaseFunctions? _functions;
  final bool _autoLoad;

  ContentConversionAnalyticsNotifier({
    FirebaseFirestore? firestore,
    FirebaseFunctions? functions,
    bool autoLoad = true,
  })  : _firestore = firestore,
        _functions = functions,
        _autoLoad = autoLoad,
        super(ContentConversionAnalyticsState(isLoading: autoLoad)) {
    if (_autoLoad) {
      refresh();
    }
  }

  /// For widget testing with pre-populated states without hitting Firebase.
  ContentConversionAnalyticsNotifier.seeded(
    ContentConversionAnalyticsState initialState,
  )   : _firestore = null,
        _functions = null,
        _autoLoad = false,
        super(initialState);

  Future<void> refresh({bool forceRefresh = false}) async {
    state = ContentConversionAnalyticsState(
      isLoading: true,
      metrics: state.metrics,
      hasLiveTelemetry: state.hasLiveTelemetry,
      generatedAt: state.generatedAt,
      cached: state.cached,
    );

    try {
      final fns =
          _functions ?? FirebaseFunctions.instanceFor(region: 'us-central1');
      final callable = fns.httpsCallable(
        'getContentConversionAnalytics',
        options: HttpsCallableOptions(timeout: const Duration(seconds: 15)),
      );
      final result = await callable
          .call({'forceRefresh': forceRefresh})
          .timeout(const Duration(seconds: 15));

      final raw = result.data;
      final data =
          raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};
      final rawMetrics = (data['metrics'] as List? ?? const [])
          .whereType<Map>()
          .map((m) => ContentConversionMetric.fromMap(Map<String, dynamic>.from(m)))
          .toList();
      final summary = data['summary'] is Map
          ? Map<String, dynamic>.from(data['summary'] as Map)
          : const <String, dynamic>{};
      final generatedAt = _parseDate(data['generatedAt']);
      final hasLive = summary['hasLiveTelemetry'] == true ||
          rawMetrics.any((m) => m.views > 0);

      state = ContentConversionAnalyticsState(
        isLoading: false,
        metrics: rawMetrics,
        hasLiveTelemetry: hasLive,
        generatedAt: generatedAt ?? DateTime.now(),
        cached: data['cached'] == true,
      );
      return;
    } on FirebaseFunctionsException catch (e) {
      // Fallback only when function is not yet deployed (`not-found` / `unimplemented`).
      if (e.code != 'not-found' && e.code != 'unimplemented') {
        state = ContentConversionAnalyticsState(
          isLoading: false,
          error: e.message ?? e.code,
          metrics: state.metrics,
          hasLiveTelemetry: state.hasLiveTelemetry,
          generatedAt: state.generatedAt,
          cached: state.cached,
        );
        return;
      }
    } catch (e) {
      // If a non-Functions error occurs (e.g. timeout), surface clean error without hanging.
      if (_firestore == null) {
        state = ContentConversionAnalyticsState(
          isLoading: false,
          error: e.toString(),
          metrics: state.metrics,
          hasLiveTelemetry: state.hasLiveTelemetry,
          generatedAt: state.generatedAt,
          cached: state.cached,
        );
        return;
      }
    }

    // Bounded direct Firestore fallback when callable isn't deployed yet.
    try {
      final db = _firestore ?? FirebaseFirestore.instance;
      final results = await Future.wait([
        db
            .collection('content')
            .orderBy('created_at', descending: true)
            .limit(200)
            .get()
            .timeout(const Duration(seconds: 12)),
        db
            .collection('content_engagement_events')
            .orderBy('created_at', descending: true)
            .limit(1000)
            .get()
            .timeout(const Duration(seconds: 12))
            .catchError(
              (_) => db.collection('content_engagement_events').limit(1).get(),
            ),
        db
            .collection('bookings')
            .orderBy('created_at', descending: true)
            .limit(500)
            .get()
            .timeout(const Duration(seconds: 12)),
        db
            .collection('payments')
            .orderBy('created_at', descending: true)
            .limit(500)
            .get()
            .timeout(const Duration(seconds: 12)),
      ]);

      final contentDocs =
          results[0].docs.map((d) => {'id': d.id, ...d.data()}).toList();
      final eventDocs = results[1].docs.map((d) => d.data()).toList();
      final bookingDocs = results[2].docs.map((d) => d.data()).toList();
      final paymentDocs = results[3].docs.map((d) => d.data()).toList();

      final metrics = computeContentConversionMetrics(
        contentDocs: contentDocs,
        engagementEvents: eventDocs,
        bookings: bookingDocs,
        payments: paymentDocs,
      );

      state = ContentConversionAnalyticsState(
        isLoading: false,
        metrics: metrics,
        hasLiveTelemetry:
            eventDocs.isNotEmpty || metrics.any((m) => m.views > 0),
        generatedAt: DateTime.now(),
        cached: false,
      );
    } catch (e) {
      state = ContentConversionAnalyticsState(
        isLoading: false,
        error: e.toString(),
        metrics: state.metrics,
        hasLiveTelemetry: state.hasLiveTelemetry,
        generatedAt: state.generatedAt,
        cached: state.cached,
      );
    }
  }

  /// Allow admin to record/update the explicit editorial/quality rating score
  /// (1.0 - 5.0) for a specific content item.
  Future<void> setContentRatingScore({
    required String contentId,
    required double score,
  }) async {
    final db = _firestore ?? FirebaseFirestore.instance;
    final clamped = double.parse(score.clamp(1.0, 5.0).toStringAsFixed(1));
    await db.collection('content').doc(contentId).update({
      'admin_rating_score': clamped,
      'rating_avg': clamped,
      'rating_count': FieldValue.increment(1),
      'updated_at': FieldValue.serverTimestamp(),
    });
    await refresh(forceRefresh: true);
  }
}

final contentConversionAnalyticsProvider = StateNotifierProvider<
    ContentConversionAnalyticsNotifier, ContentConversionAnalyticsState>((ref) {
  return ContentConversionAnalyticsNotifier();
});
