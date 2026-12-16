import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Per-content performance, conversion attribution (subscriptions & bookings),
/// and rating score model for the Admin Analytics dashboard.
class ContentConversionMetric {
  final String contentId;
  final String title;
  final String type; // 'article' | 'exercise' | 'video'
  final String category;
  final bool isPublished;
  final int views;
  final int uniqueViewers;
  final int subscriptionConversions;
  final int bookingConversions;
  final double ratingScore; // 1.0 - 5.0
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
    required this.subscriptionConversions,
    required this.bookingConversions,
    required this.ratingScore,
    required this.ratingCount,
    required this.isRatingExplicit,
  });

  double get subscriptionConversionRate =>
      uniqueViewers > 0 ? (subscriptionConversions / uniqueViewers) * 100.0 : 0.0;

  double get bookingConversionRate =>
      uniqueViewers > 0 ? (bookingConversions / uniqueViewers) * 100.0 : 0.0;

  double get combinedConversionRate => uniqueViewers > 0
      ? ((subscriptionConversions + bookingConversions) / uniqueViewers) * 100.0
      : 0.0;
}

class ContentConversionAnalyticsState {
  final bool isLoading;
  final String? error;
  final List<ContentConversionMetric> metrics;

  const ContentConversionAnalyticsState({
    this.isLoading = false,
    this.error,
    this.metrics = const [],
  });

  int get totalViews => metrics.fold(0, (acc, m) => acc + m.views);
  int get totalSubscriptions =>
      metrics.fold(0, (acc, m) => acc + m.subscriptionConversions);
  int get totalBookings =>
      metrics.fold(0, (acc, m) => acc + m.bookingConversions);

  double get averageRatingScore {
    final rated = metrics.where((m) => m.ratingScore > 0).toList();
    if (rated.isEmpty) return 0.0;
    return rated.fold<double>(0.0, (acc, m) => acc + m.ratingScore) /
        rated.length;
  }
}

/// Pure computation helper (100% unit-testable without live Firestore).
List<ContentConversionMetric> computeContentConversionMetrics({
  required List<Map<String, dynamic>> contentDocs,
  required List<Map<String, dynamic>> journeyEvents,
  required List<Map<String, dynamic>> bookings,
  required List<Map<String, dynamic>> payments,
  Duration attributionWindow = const Duration(days: 7),
}) {
  // Build user -> earliest/all conversion timestamps for subscriptions & bookings.
  final userSubTimes = <String, List<DateTime>>{};
  for (final p in payments) {
    final uid = (p['user_id'] ?? p['uid'] ?? '').toString().trim();
    final status = (p['status'] ?? '').toString().toLowerCase();
    if (uid.isEmpty) continue;
    if (status == 'failed' || status == 'rejected' || status == 'cancelled') {
      continue;
    }
    final ts = _parseDate(p['created_at'] ?? p['paid_at'] ?? p['updated_at']);
    if (ts != null) {
      userSubTimes.putIfAbsent(uid, () => []).add(ts);
    }
  }

  final userBookingTimes = <String, List<DateTime>>{};
  for (final b in bookings) {
    final uid = (b['client_id'] ?? b['user_id'] ?? '').toString().trim();
    final status = (b['status'] ?? '').toString().toLowerCase();
    if (uid.isEmpty || status == 'cancelled') continue;
    final ts = _parseDate(b['created_at'] ?? b['scheduled_time']);
    if (ts != null) {
      userBookingTimes.putIfAbsent(uid, () => []).add(ts);
    }
  }

  // Group journey events by content_id OR matching section (articles/exercises).
  final eventsByContentId = <String, List<Map<String, dynamic>>>{};
  final eventsBySection = <String, List<Map<String, dynamic>>>{};
  for (final ev in journeyEvents) {
    final contentId = (ev['content_id'] ?? ev['item_id'] ?? '').toString().trim();
    if (contentId.isNotEmpty) {
      eventsByContentId.putIfAbsent(contentId, () => []).add(ev);
    }
    final section = (ev['section'] ?? '').toString().toLowerCase().trim();
    if (section.isNotEmpty) {
      eventsBySection.putIfAbsent(section, () => []).add(ev);
    }
  }

  final results = <ContentConversionMetric>[];
  for (final doc in contentDocs) {
    final id = (doc['id'] ?? '').toString();
    final title = (doc['title'] ?? doc['title_en'] ?? 'بدون عنوان').toString();
    final type = (doc['type'] ?? 'article').toString();
    final category = (doc['category'] ?? 'عام').toString();
    final isPublished = doc['is_published'] == true;

    final directEvents = eventsByContentId[id] ?? const [];
    final sectionKey = type == 'exercise' ? 'exercises' : 'articles';
    final fallbackEvents = directEvents.isNotEmpty
        ? directEvents
        : (eventsBySection[sectionKey] ?? const [])
            .where((e) => (e['content_id'] ?? '').toString().isEmpty)
            .toList();

    final viewsCount = directEvents.isNotEmpty
        ? directEvents.length
        : ((doc['views_count'] as num?)?.toInt() ?? 0);

    final viewers = <String>{};
    final subConvertedUsers = <String>{};
    final bookingConvertedUsers = <String>{};

    final eventsForAttribution =
        directEvents.isNotEmpty ? directEvents : fallbackEvents;

    for (final ev in eventsForAttribution) {
      final uid = (ev['uid'] ?? ev['user_id'] ?? '').toString().trim();
      if (uid.isEmpty) continue;
      viewers.add(uid);
      final viewedAt = _parseDate(ev['created_at'] ?? ev['timestamp']);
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

    // Explicit stored conversion overrides (if incremented directly on doc)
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

    // Derive quality score (1.0..5.0) when explicit user/admin ratings haven't been set yet.
    double score;
    bool isExplicit;
    if (explicitAvg > 0) {
      score = explicitAvg.clamp(1.0, 5.0);
      isExplicit = true;
    } else if (viewsCount > 0 || subCount > 0 || bookingCount > 0) {
      final base = 3.2;
      final conversionBoost =
          ((subCount * 0.45) + (bookingCount * 0.35)).clamp(0.0, 1.5);
      final reachBoost = (viewsCount / 50.0).clamp(0.0, 0.3);
      score = (base + conversionBoost + reachBoost).clamp(1.0, 5.0);
      isExplicit = false;
    } else {
      score = isPublished ? 3.0 : 0.0;
      isExplicit = false;
    }

    results.add(
      ContentConversionMetric(
        contentId: id,
        title: title,
        type: type,
        category: category,
        isPublished: isPublished,
        views: viewsCount > viewers.length ? viewsCount : viewers.length,
        uniqueViewers: viewers.length,
        subscriptionConversions: subCount,
        bookingConversions: bookingCount,
        ratingScore: double.parse(score.toStringAsFixed(1)),
        ratingCount: explicitCount,
        isRatingExplicit: isExplicit,
      ),
    );
  }

  results.sort((a, b) {
    final convDiff = (b.subscriptionConversions + b.bookingConversions)
        .compareTo(a.subscriptionConversions + a.bookingConversions);
    if (convDiff != 0) return convDiff;
    return b.ratingScore.compareTo(a.ratingScore);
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
  final FirebaseFirestore _firestore;

  ContentConversionAnalyticsNotifier({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance,
        super(const ContentConversionAnalyticsState(isLoading: true)) {
    refresh();
  }

  Future<void> refresh() async {
    state = ContentConversionAnalyticsState(
      isLoading: true,
      metrics: state.metrics,
    );
    try {
      final results = await Future.wait([
        _firestore
            .collection('content')
            .orderBy('created_at', descending: true)
            .limit(200)
            .get()
            .timeout(const Duration(seconds: 12)),
        _firestore
            .collection('user_journey_events')
            .orderBy('created_at', descending: true)
            .limit(1000)
            .get()
            .timeout(const Duration(seconds: 12))
            .catchError((_) => _firestore.collection('user_journey_events').limit(1).get()),
        _firestore
            .collection('bookings')
            .orderBy('created_at', descending: true)
            .limit(500)
            .get()
            .timeout(const Duration(seconds: 12)),
        _firestore
            .collection('payments')
            .orderBy('created_at', descending: true)
            .limit(500)
            .get()
            .timeout(const Duration(seconds: 12)),
      ]);

      final contentDocs = results[0].docs
          .map((d) => {'id': d.id, ...d.data()})
          .toList();
      final journeyDocs = results[1].docs.map((d) => d.data()).toList();
      final bookingDocs = results[2].docs.map((d) => d.data()).toList();
      final paymentDocs = results[3].docs.map((d) => d.data()).toList();

      final metrics = computeContentConversionMetrics(
        contentDocs: contentDocs,
        journeyEvents: journeyDocs,
        bookings: bookingDocs,
        payments: paymentDocs,
      );

      state = ContentConversionAnalyticsState(
        isLoading: false,
        metrics: metrics,
      );
    } catch (e) {
      state = ContentConversionAnalyticsState(
        isLoading: false,
        error: e.toString(),
        metrics: state.metrics,
      );
    }
  }

  /// Allow admin to record/update the explicit editorial/quality rating score
  /// (1.0 - 5.0) for a specific content item.
  Future<void> setContentRatingScore({
    required String contentId,
    required double score,
  }) async {
    final clamped = double.parse(score.clamp(1.0, 5.0).toStringAsFixed(1));
    await _firestore.collection('content').doc(contentId).update({
      'admin_rating_score': clamped,
      'rating_avg': clamped,
      'rating_count': FieldValue.increment(1),
      'updated_at': FieldValue.serverTimestamp(),
    });
    await refresh();
  }
}

final contentConversionAnalyticsProvider = StateNotifierProvider<
    ContentConversionAnalyticsNotifier, ContentConversionAnalyticsState>((ref) {
  return ContentConversionAnalyticsNotifier();
});
