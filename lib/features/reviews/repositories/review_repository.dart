import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/review.dart';

/// Repository for managing verified therapist reviews (Spec 014).
class ReviewRepository {
  final FirebaseFirestore _firestore;

  ReviewRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  CollectionReference get _reviewsCollection =>
      _firestore.collection('reviews');

  /// Get all reviews for a specific therapist
  Stream<List<Review>> getTherapistReviews(String therapistId) {
    return _reviewsCollection
        .where('therapist_id', isEqualTo: therapistId)
        .orderBy('created_at', descending: true)
        .snapshots()
        .map((snapshot) {
          return snapshot.docs.map((doc) => Review.fromFirestore(doc)).toList();
        });
  }

  /// Get reviews for a specific therapist (future)
  Future<List<Review>> getTherapistReviewsFuture(String therapistId) async {
    final snapshot = await _reviewsCollection
        .where('therapist_id', isEqualTo: therapistId)
        .orderBy('created_at', descending: true)
        .get();

    return snapshot.docs.map((doc) => Review.fromFirestore(doc)).toList();
  }

  /// Get review for a specific booking
  Future<Review?> getReviewByBooking(String bookingId) async {
    if (bookingId.isEmpty) return null;
    final direct = await _reviewsCollection.doc(bookingId).get();
    if (direct.exists) return Review.fromFirestore(direct);

    final snapshot = await _reviewsCollection
        .where('booking_id', isEqualTo: bookingId)
        .limit(1)
        .get();

    if (snapshot.docs.isEmpty) return null;
    return Review.fromFirestore(snapshot.docs.first);
  }

  /// Create a verified post-session review (Spec 014):
  /// - Rating must be 1..5 stars.
  /// - No self-rating (`userId != therapistId`).
  /// - Booking must exist, belong to `userId`, and have `status == 'completed'`.
  /// - Strictly once per completed booking (doc ID == `bookingId`).
  /// - Updates therapist aggregate rating, count, and 5-star distribution.
  Future<void> createReview(Review review) async {
    if (!review.isValidRating) {
      throw Exception('التقييم يجب أن يكون بين 1 و 5 نجوم');
    }
    if (review.bookingId.isEmpty) {
      throw Exception('معرّف الجلسة مطلوب لتأكيد التقييم');
    }
    if (review.userId.isEmpty || review.userId == review.therapistId) {
      throw Exception('لا يمكن للأخصائي تقييم نفسه');
    }

    await _firestore.runTransaction((transaction) async {
      final reviewRef = _reviewsCollection.doc(review.bookingId);
      final existing = await transaction.get(reviewRef);
      if (existing.exists) {
        throw Exception('تم تقييم هذه الجلسة مسبقاً — التقييم مرة واحدة فقط');
      }

      final bookingRef = _firestore
          .collection('bookings')
          .doc(review.bookingId);
      final bookingDoc = await transaction.get(bookingRef);
      if (!bookingDoc.exists) {
        throw Exception('لا يمكن التقييم بدون جلسة مكتملة موثّقة');
      }
      final bookingData = bookingDoc.data() ?? const <String, dynamic>{};
      final bookingOwner =
          (bookingData['client_id'] as String?) ??
          (bookingData['user_id'] as String?) ??
          '';
      final bookingStatus =
          (bookingData['status'] as String?)?.toLowerCase() ?? '';
      if (bookingOwner != review.userId) {
        throw Exception('هذا الحجز لا يخص حسابك');
      }
      if (bookingStatus != 'completed') {
        throw Exception('يمكن التقييم فقط بعد اكتمال الجلسة');
      }

      final therapistRef = _firestore
          .collection('therapists')
          .doc(review.therapistId);
      final therapistDoc = await transaction.get(therapistRef);
      if (!therapistDoc.exists) {
        throw Exception('المعالج غير موجود');
      }

      final data = therapistDoc.data() ?? const <String, dynamic>{};
      final currentRating = (data['rating'] as num?)?.toDouble() ?? 0.0;
      final currentCount = (data['review_count'] as num?)?.toInt() ?? 0;

      final rawDist =
          (data['rating_distribution'] as Map<String, dynamic>?) ?? const {};
      final distribution = <String, int>{
        '1': (rawDist['1'] as num?)?.toInt() ?? 0,
        '2': (rawDist['2'] as num?)?.toInt() ?? 0,
        '3': (rawDist['3'] as num?)?.toInt() ?? 0,
        '4': (rawDist['4'] as num?)?.toInt() ?? 0,
        '5': (rawDist['5'] as num?)?.toInt() ?? 0,
      };
      final starKey = review.starCount.toString();
      distribution[starKey] = (distribution[starKey] ?? 0) + 1;

      final newCount = currentCount + 1;
      final newRating =
          ((currentRating * currentCount) + review.rating) / newCount;

      transaction.update(therapistRef, {
        'rating': double.parse(newRating.toStringAsFixed(2)),
        'review_count': newCount,
        'rating_distribution': distribution,
      });

      final reviewData = review.toFirestore();
      reviewData['id'] = reviewRef.id;
      transaction.set(reviewRef, reviewData);
    });
  }

  /// Admin comment moderation (Spec 014):
  /// Hide an offensive comment ONLY with a mandatory logged reason.
  /// NEVER deletes the review or alters its star rating.
  Future<void> hideReviewComment({
    required String reviewId,
    required String adminId,
    required String reason,
  }) async {
    final trimmedReason = reason.trim();
    if (trimmedReason.isEmpty) {
      throw Exception('سبب الإخفاء مطلوب لتوثيق الإجراء');
    }
    await _reviewsCollection.doc(reviewId).update({
      'comment_hidden': true,
      'hidden_reason': trimmedReason,
      'hidden_by': adminId,
      'hidden_at': FieldValue.serverTimestamp(),
      'updated_at': FieldValue.serverTimestamp(),
    });
  }

  /// Admin comment moderation (Spec 014): restore a previously hidden comment.
  Future<void> restoreReviewComment({
    required String reviewId,
    required String adminId,
  }) async {
    await _reviewsCollection.doc(reviewId).update({
      'comment_hidden': false,
      'hidden_reason': FieldValue.delete(),
      'hidden_by': adminId,
      'hidden_at': FieldValue.delete(),
      'updated_at': FieldValue.serverTimestamp(),
    });
  }

  /// Optional therapist public reply to a verified review.
  Future<void> replyToReview({
    required String reviewId,
    required String reply,
  }) async {
    final trimmed = reply.trim();
    if (trimmed.isEmpty) return;
    await _reviewsCollection.doc(reviewId).update({
      'therapist_reply': trimmed,
      'therapist_replied_at': FieldValue.serverTimestamp(),
      'updated_at': FieldValue.serverTimestamp(),
    });
  }

  /// Legacy private comment lookup kept as fallback for pre-Spec-014 reviews.
  Future<String?> getReviewComment(String reviewId) async {
    if (reviewId.isEmpty) return null;
    try {
      final doc = await _reviewsCollection.doc(reviewId).get();
      final publicComment =
          (doc.data() as Map<String, dynamic>?)?['comment'] as String?;
      if (publicComment != null && publicComment.trim().isNotEmpty) {
        return publicComment;
      }
      final snap = await _reviewsCollection
          .doc(reviewId)
          .collection('private')
          .doc('data')
          .get();
      if (!snap.exists) return null;
      return snap.data()?['comment'] as String?;
    } catch (_) {
      return null;
    }
  }

  /// Deleting ratings is strictly forbidden per Spec 014.
  /// Admins may only hide offensive comments via [hideReviewComment].
  Future<void> deleteReview(String reviewId) async {
    throw UnsupportedError(
      'Deleting star ratings is disabled. Use hideReviewComment() instead.',
    );
  }

  /// Get average rating for a therapist
  Future<double> getAverageRating(String therapistId) async {
    final reviews = await getTherapistReviewsFuture(therapistId);

    if (reviews.isEmpty) return 0.0;

    final total = reviews.fold<double>(
      0,
      (totalScore, review) => totalScore + review.rating,
    );
    return total / reviews.length;
  }

  /// Get rating distribution for a therapist
  Future<Map<int, int>> getRatingDistribution(String therapistId) async {
    final reviews = await getTherapistReviewsFuture(therapistId);

    final distribution = <int, int>{1: 0, 2: 0, 3: 0, 4: 0, 5: 0};

    for (final review in reviews) {
      final stars = review.starCount;
      distribution[stars] = (distribution[stars] ?? 0) + 1;
    }

    return distribution;
  }

  /// Check if user has reviewed a booking
  Future<bool> hasUserReviewed(String userId, String bookingId) async {
    if (bookingId.isEmpty) return false;
    final direct = await _reviewsCollection.doc(bookingId).get();
    if (direct.exists) return true;

    final snapshot = await _reviewsCollection
        .where('user_id', isEqualTo: userId)
        .where('booking_id', isEqualTo: bookingId)
        .limit(1)
        .get();

    return snapshot.docs.isNotEmpty;
  }

  /// Return the set of booking IDs the user has already reviewed.
  Future<Set<String>> getReviewedBookingIds(String userId) async {
    if (userId.isEmpty) return const <String>{};
    final snapshot = await _reviewsCollection
        .where('user_id', isEqualTo: userId)
        .get();

    return snapshot.docs
        .map((doc) {
          final data = doc.data() as Map<String, dynamic>?;
          return data?['booking_id'] as String? ?? doc.id;
        })
        .where((id) => id.isNotEmpty)
        .toSet();
  }

  /// Get recent reviews across all therapists (for admin)
  Stream<List<Review>> getRecentReviews({int limit = 20}) {
    return _reviewsCollection
        .orderBy('created_at', descending: true)
        .limit(limit)
        .snapshots()
        .map((snapshot) {
          return snapshot.docs.map((doc) => Review.fromFirestore(doc)).toList();
        });
  }
}

/// Provider for ReviewRepository
final reviewRepositoryProvider = Provider<ReviewRepository>((ref) {
  return ReviewRepository();
});
