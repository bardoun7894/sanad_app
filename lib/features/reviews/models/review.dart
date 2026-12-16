import 'package:cloud_firestore/cloud_firestore.dart';

/// Minimum number of verified reviews required before displaying a numeric
/// average rating on therapist cards & profiles (Spec 014).
const int kMinReviewsForPublicRating = 5;

/// Verified post-session review model (Spec 014).
/// Document ID MUST equal `bookingId` (strictly once per completed booking).
class Review {
  final String id;
  final String therapistId;
  final String userId;
  final String bookingId;
  final double rating; // 1.0 to 5.0
  final String? comment;
  final bool isAnonymous;
  final String? authorDisplayName; // First name only when !isAnonymous
  final bool commentHidden;
  final String? hiddenReason;
  final String? hiddenBy;
  final DateTime? hiddenAt;
  final String? therapistReply;
  final DateTime? therapistRepliedAt;
  final DateTime createdAt;
  final DateTime? updatedAt;

  const Review({
    required this.id,
    required this.therapistId,
    required this.userId,
    required this.bookingId,
    required this.rating,
    this.comment,
    this.isAnonymous = false,
    this.authorDisplayName,
    this.commentHidden = false,
    this.hiddenReason,
    this.hiddenBy,
    this.hiddenAt,
    this.therapistReply,
    this.therapistRepliedAt,
    required this.createdAt,
    this.updatedAt,
  });

  /// Extract first name only so full identity is never exposed publicly.
  static String? extractFirstName(String? fullName) {
    final trimmed = (fullName ?? '').trim();
    if (trimmed.isEmpty) return null;
    final parts = trimmed.split(RegExp(r'\s+'));
    return parts.first.isNotEmpty ? parts.first : null;
  }

  /// Display name shown on therapist profile review cards.
  String visibleAuthorLabel({required bool isArabic}) {
    if (isAnonymous) {
      return isArabic ? 'اسم مخفي' : 'Anonymous';
    }
    final first = extractFirstName(authorDisplayName);
    if (first != null && first.isNotEmpty) return first;
    return isArabic ? 'مراجع موثّق' : 'Verified client';
  }

  bool get hasComment => comment != null && comment!.trim().isNotEmpty;

  bool get hasVisiblePublicComment => !commentHidden && hasComment;

  bool get hasTherapistReply =>
      therapistReply != null && therapistReply!.trim().isNotEmpty;

  /// Create Review from Firestore document
  factory Review.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? const {};

    return Review(
      id: doc.id,
      therapistId: data['therapist_id'] as String? ?? '',
      userId: data['user_id'] as String? ?? '',
      bookingId: data['booking_id'] as String? ?? doc.id,
      rating: (data['rating'] as num?)?.toDouble() ?? 0.0,
      comment: data['comment'] as String?,
      isAnonymous: data['is_anonymous'] as bool? ?? false,
      authorDisplayName: data['author_display_name'] as String?,
      commentHidden: data['comment_hidden'] as bool? ?? false,
      hiddenReason: data['hidden_reason'] as String?,
      hiddenBy: data['hidden_by'] as String?,
      hiddenAt: (data['hidden_at'] as Timestamp?)?.toDate(),
      therapistReply: data['therapist_reply'] as String?,
      therapistRepliedAt: (data['therapist_replied_at'] as Timestamp?)?.toDate(),
      createdAt: (data['created_at'] as Timestamp?)?.toDate() ?? DateTime.now(),
      updatedAt: (data['updated_at'] as Timestamp?)?.toDate(),
    );
  }

  /// Convert Review to Firestore map
  Map<String, dynamic> toFirestore() {
    final firstName = isAnonymous
        ? null
        : extractFirstName(authorDisplayName);
    return {
      'therapist_id': therapistId,
      'user_id': userId,
      'booking_id': bookingId,
      'rating': rating,
      if (comment != null && comment!.trim().isNotEmpty)
        'comment': comment!.trim(),
      'is_anonymous': isAnonymous,
      if (firstName != null) 'author_display_name': firstName,
      'comment_hidden': commentHidden,
      'created_at': FieldValue.serverTimestamp(),
      if (updatedAt != null) 'updated_at': Timestamp.fromDate(updatedAt!),
    };
  }

  /// Create a copy with updated fields
  Review copyWith({
    String? id,
    String? therapistId,
    String? userId,
    String? bookingId,
    double? rating,
    String? comment,
    bool? isAnonymous,
    String? authorDisplayName,
    bool? commentHidden,
    String? hiddenReason,
    String? hiddenBy,
    DateTime? hiddenAt,
    String? therapistReply,
    DateTime? therapistRepliedAt,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Review(
      id: id ?? this.id,
      therapistId: therapistId ?? this.therapistId,
      userId: userId ?? this.userId,
      bookingId: bookingId ?? this.bookingId,
      rating: rating ?? this.rating,
      comment: comment ?? this.comment,
      isAnonymous: isAnonymous ?? this.isAnonymous,
      authorDisplayName: authorDisplayName ?? this.authorDisplayName,
      commentHidden: commentHidden ?? this.commentHidden,
      hiddenReason: hiddenReason ?? this.hiddenReason,
      hiddenBy: hiddenBy ?? this.hiddenBy,
      hiddenAt: hiddenAt ?? this.hiddenAt,
      therapistReply: therapistReply ?? this.therapistReply,
      therapistRepliedAt: therapistRepliedAt ?? this.therapistRepliedAt,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  /// Check if rating is valid (1-5 stars)
  bool get isValidRating => rating >= 1.0 && rating <= 5.0;

  /// Get star count as integer
  int get starCount => rating.round().clamp(1, 5);

  /// Get rating as percentage (0-100)
  double get ratingPercentage => (rating / 5.0) * 100;
}
