import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/l10n/language_provider.dart';
import '../../gamification/models/monthly_gamification_models.dart';

enum PostCategory {
  general,
  anxiety,
  depression,
  relationships,
  selfCare,
  motivation,
}

enum PostSource {
  people,
  sanadOfficial;

  static PostSource fromWire(String? value) {
    switch ((value ?? '').toLowerCase()) {
      case 'sanad_official':
      case 'official':
        return PostSource.sanadOfficial;
      default:
        return PostSource.people;
    }
  }

  String get wireValue =>
      this == PostSource.sanadOfficial ? 'sanad_official' : 'people';
}

class PostCategoryData {
  static String getLabel(PostCategory category, {S? strings}) {
    final s = strings;
    return switch (category) {
      PostCategory.general => s?.categoryGeneral ?? 'General',
      PostCategory.anxiety => s?.categoryAnxiety ?? 'Anxiety',
      PostCategory.depression => s?.categoryDepression ?? 'Depression',
      PostCategory.relationships => s?.categoryRelationships ?? 'Relationships',
      PostCategory.selfCare => s?.categorySelfCare ?? 'Self Care',
      PostCategory.motivation => s?.categoryMotivation ?? 'Motivation',
    };
  }

  static IconData getIcon(PostCategory category) {
    return switch (category) {
      PostCategory.general => Icons.chat_bubble_outline_rounded,
      PostCategory.anxiety => Icons.psychology_outlined,
      PostCategory.depression => Icons.cloud_outlined,
      PostCategory.relationships => Icons.favorite_outline_rounded,
      PostCategory.selfCare => Icons.spa_outlined,
      PostCategory.motivation => Icons.lightbulb_outline_rounded,
    };
  }

  static Color getColor(PostCategory category) {
    return switch (category) {
      PostCategory.general => AppColors.primary,
      PostCategory.anxiety => AppColors.moodAnxious,
      PostCategory.depression => AppColors.moodSad,
      PostCategory.relationships => const Color(0xFFEC4899),
      PostCategory.selfCare => AppColors.moodCalm,
      PostCategory.motivation => AppColors.moodHappy,
    };
  }

  static Color getIconColor(PostCategory category) {
    return switch (category) {
      PostCategory.general => AppColors.primary,
      PostCategory.anxiety => AppColors.moodAnxiousIcon,
      PostCategory.depression => AppColors.moodSadIcon,
      PostCategory.relationships => const Color(0xFFEC4899),
      PostCategory.selfCare => AppColors.moodCalmIcon,
      PostCategory.motivation => AppColors.moodHappyIcon,
    };
  }
}

/// Six Facebook-style therapeutic reactions rendered via bespoke zero-emoji SVGs.
/// Preserves legacy Firestore enum keys (`heart`, `support`, `hug`, `strength`, `relate`)
/// and adds `like` as the primary Facebook-style reaction.
enum ReactionType {
  like,
  heart,
  support,
  hug,
  strength,
  relate;

  static ReactionType? fromWire(String? value) {
    switch ((value ?? '').toLowerCase()) {
      case 'like':
        return ReactionType.like;
      case 'heart':
      case 'love':
        return ReactionType.heart;
      case 'support':
        return ReactionType.support;
      case 'hug':
      case 'care':
      case 'empathy':
        return ReactionType.hug;
      case 'strength':
      case 'grateful':
        return ReactionType.strength;
      case 'relate':
      case 'laugh':
      case 'haha':
        return ReactionType.relate;
      default:
        return null;
    }
  }
}

class ReactionData {
  /// Bespoke zero-emoji flat-vector SVG asset path under `assets/icons/soft_glass/`.
  static String getAssetPath(ReactionType type) {
    return switch (type) {
      ReactionType.like => 'assets/icons/soft_glass/react_like.svg',
      ReactionType.heart => 'assets/icons/soft_glass/react_love.svg',
      ReactionType.support => 'assets/icons/soft_glass/react_support.svg',
      ReactionType.hug => 'assets/icons/soft_glass/react_empathy.svg',
      ReactionType.strength => 'assets/icons/soft_glass/react_grateful.svg',
      ReactionType.relate => 'assets/icons/soft_glass/react_laugh.svg',
    };
  }

  static Color getColor(ReactionType type) {
    return switch (type) {
      ReactionType.like => const Color(0xFF1594AC),
      ReactionType.heart => const Color(0xFFE05A6D),
      ReactionType.support => const Color(0xFF2B8A78),
      ReactionType.hug => const Color(0xFFD97A66),
      ReactionType.strength => const Color(0xFFD99B26),
      ReactionType.relate => const Color(0xFF6366F1),
    };
  }

  static String getLabel(ReactionType type, {S? strings, bool? isArabic}) {
    final ar = isArabic ?? (strings?.language == AppLanguage.arabic);
    if (ar) {
      return switch (type) {
        ReactionType.like => 'أعجبني',
        ReactionType.heart => 'أحببته',
        ReactionType.support => 'أدعمك',
        ReactionType.hug => 'أشعر بك',
        ReactionType.strength => 'قوة',
        ReactionType.relate => 'ابتسامة',
      };
    }
    final s = strings;
    return switch (type) {
      ReactionType.like => 'Like',
      ReactionType.heart => s?.reactionLove ?? 'Love',
      ReactionType.support => s?.reactionSupport ?? 'Support',
      ReactionType.hug => s?.reactionHug ?? 'Care',
      ReactionType.strength => s?.reactionStrength ?? 'Strength',
      ReactionType.relate => s?.reactionRelate ?? 'Smile',
    };
  }
}

class Author {
  final String id;
  final String name;
  final String? avatarUrl;
  final bool isAnonymous;
  final MonthlyBadgeTier badgeTier;

  const Author({
    required this.id,
    required this.name,
    this.avatarUrl,
    this.isAnonymous = false,
    this.badgeTier = MonthlyBadgeTier.none,
  });

  String get displayName => isAnonymous ? 'Anonymous' : name;

  factory Author.fromMap(Map<String, dynamic> map) {
    return Author(
      id: map['id'] ?? map['author_id'] ?? '',
      name: map['name'] ?? map['author_name'] ?? '',
      avatarUrl: map['avatar_url'] ?? map['author_avatar'],
      isAnonymous: map['is_anonymous'] ?? false,
      badgeTier: MonthlyBadgeTier.fromWire(
        map['author_badge_tier'] as String? ?? map['badge_tier'] as String?,
      ),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'avatar_url': avatarUrl,
      'is_anonymous': isAnonymous,
      'badge_tier': badgeTier.wireValue,
    };
  }
}

DateTime _parseTimestampEstimate(dynamic rawTimestamp, dynamic clientMs) {
  if (rawTimestamp is Timestamp) return rawTimestamp.toDate();
  if (rawTimestamp is DateTime) return rawTimestamp;
  if (clientMs is num) {
    return DateTime.fromMillisecondsSinceEpoch(clientMs.toInt());
  }
  return DateTime.now();
}

class Comment {
  final String id;
  final Author author;
  final String content;
  final DateTime createdAt;
  final bool isOfficialReply;
  final String? clientTempId;
  final bool isPending;
  final bool failed;

  const Comment({
    required this.id,
    required this.author,
    required this.content,
    required this.createdAt,
    this.isOfficialReply = false,
    this.clientTempId,
    this.isPending = false,
    this.failed = false,
  });

  factory Comment.fromMap(Map<String, dynamic> map) {
    return Comment(
      id: map['id'] ?? '',
      author: map['author'] is Map<String, dynamic>
          ? Author.fromMap(map['author'] as Map<String, dynamic>)
          : Author(
              id: map['author_id'] ?? '',
              name: map['author_name'] ?? '',
              avatarUrl: map['author_avatar'],
              badgeTier: MonthlyBadgeTier.fromWire(
                map['author_badge_tier'] as String?,
              ),
            ),
      content: map['content'] ?? '',
      createdAt: _parseTimestampEstimate(
        map['created_at'],
        map['created_at_client_ms'],
      ),
      isOfficialReply: map['is_official_reply'] == true,
      clientTempId: map['client_temp_id'] as String?,
    );
  }

  factory Comment.fromFirestore(DocumentSnapshot doc) {
    final data =
        (doc.data() as Map<String, dynamic>?) ?? <String, dynamic>{};
    return Comment.fromMap({...data, 'id': doc.id});
  }

  Comment copyWith({
    String? id,
    Author? author,
    String? content,
    DateTime? createdAt,
    bool? isOfficialReply,
    String? clientTempId,
    bool? isPending,
    bool? failed,
  }) {
    return Comment(
      id: id ?? this.id,
      author: author ?? this.author,
      content: content ?? this.content,
      createdAt: createdAt ?? this.createdAt,
      isOfficialReply: isOfficialReply ?? this.isOfficialReply,
      clientTempId: clientTempId ?? this.clientTempId,
      isPending: isPending ?? this.isPending,
      failed: failed ?? this.failed,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'author': author.toMap(),
      'content': content,
      'created_at': Timestamp.fromDate(createdAt),
      'is_official_reply': isOfficialReply,
      if (clientTempId != null) 'client_temp_id': clientTempId,
    };
  }
}

class Post {
  final String id;
  final Author author;
  final String content;
  final PostCategory category;
  final PostSource postSource;
  final String? imageUrl;
  final DateTime createdAt;
  final Map<ReactionType, int> reactions;
  final Set<ReactionType> userReactions;
  final List<Comment> comments;
  final int commentsCount;
  final bool isBookmarked;
  final int reportCount;
  final bool isPublished;

  const Post({
    required this.id,
    required this.author,
    required this.content,
    required this.category,
    this.postSource = PostSource.people,
    this.imageUrl,
    required this.createdAt,
    this.reactions = const {},
    this.userReactions = const {},
    this.comments = const [],
    this.commentsCount = 0,
    this.isBookmarked = false,
    this.reportCount = 0,
    this.isPublished = true,
  });

  bool get isOfficial => postSource == PostSource.sanadOfficial;
  bool get hasImage =>
      isOfficial && imageUrl != null && imageUrl!.trim().isNotEmpty;

  int get totalReactions =>
      reactions.values.fold(0, (sum, count) => sum + count);
  int get commentCount => commentsCount > 0 ? commentsCount : comments.length;

  factory Post.fromFirestore(DocumentSnapshot doc) {
    final data =
        (doc.data() as Map<String, dynamic>?) ?? <String, dynamic>{};

    final reactionsData = data['reactions'] as Map<String, dynamic>? ?? {};
    final reactions = <ReactionType, int>{};
    reactionsData.forEach((rawName, value) {
      if (value is num && value > 0) {
        final type = ReactionType.fromWire(rawName);
        if (type != null) {
          reactions[type] = (reactions[type] ?? 0) + value.toInt();
        }
      }
    });

    final source = PostSource.fromWire(data['post_source'] as String?);
    final rawImage = (data['image_url'] as String?)?.trim();

    return Post(
      id: doc.id,
      author: Author(
        id: data['author_id'] ?? 'unknown',
        name: data['author_name'] ?? 'Unknown',
        isAnonymous: source == PostSource.sanadOfficial
            ? false
            : (data['is_anonymous'] ?? false),
        avatarUrl: data['author_avatar'],
        badgeTier: MonthlyBadgeTier.fromWire(
          data['author_badge_tier'] as String?,
        ),
      ),
      content: data['content'] ?? '',
      category: PostCategory.values.firstWhere(
        (e) =>
            e.name.toLowerCase() ==
            (data['category'] as String? ?? '').toLowerCase(),
        orElse: () => PostCategory.general,
      ),
      postSource: source,
      // Strict enforcement: only official posts ever display an imageUrl.
      imageUrl: source == PostSource.sanadOfficial &&
              rawImage != null &&
              rawImage.isNotEmpty
          ? rawImage
          : null,
      createdAt: _parseTimestampEstimate(
        data['created_at'],
        data['created_at_client_ms'],
      ),
      reportCount: (data['report_count'] as num?)?.toInt() ?? 0,
      reactions: reactions,
      commentsCount: (data['comments_count'] as num?)?.toInt() ?? 0,
      userReactions: const {},
      comments: const [],
      isBookmarked: false,
      isPublished: data['is_published'] != false,
    );
  }

  factory Post.fromSeedData(Map<String, dynamic> data, String id) {
    final source = PostSource.fromWire(data['post_source'] as String?);
    return Post(
      id: id,
      author: Author(
        id: data['author_id'] ?? 'unknown',
        name: data['author_name'] ?? 'Unknown',
        isAnonymous: data['is_anonymous'] ?? false,
      ),
      content: data['content'] ?? '',
      category: PostCategory.values.firstWhere(
        (e) =>
            e.name.toLowerCase() ==
            (data['category'] as String? ?? '').toLowerCase(),
        orElse: () => PostCategory.general,
      ),
      postSource: source,
      imageUrl: source == PostSource.sanadOfficial
          ? data['image_url'] as String?
          : null,
      createdAt: _parseTimestampEstimate(
        data['created_at'],
        data['created_at_client_ms'],
      ),
      reportCount: data['report_count'] ?? 0,
      commentsCount: data['comments_count'] ?? 0,
      isPublished: data['is_published'] != false,
    );
  }

  Post copyWith({
    String? id,
    Author? author,
    String? content,
    PostCategory? category,
    PostSource? postSource,
    String? imageUrl,
    DateTime? createdAt,
    Map<ReactionType, int>? reactions,
    Set<ReactionType>? userReactions,
    List<Comment>? comments,
    int? commentsCount,
    bool? isBookmarked,
    int? reportCount,
    bool? isPublished,
  }) {
    return Post(
      id: id ?? this.id,
      author: author ?? this.author,
      content: content ?? this.content,
      category: category ?? this.category,
      postSource: postSource ?? this.postSource,
      imageUrl: imageUrl ?? this.imageUrl,
      createdAt: createdAt ?? this.createdAt,
      reactions: reactions ?? this.reactions,
      userReactions: userReactions ?? this.userReactions,
      comments: comments ?? this.comments,
      commentsCount: commentsCount ?? this.commentsCount,
      isBookmarked: isBookmarked ?? this.isBookmarked,
      reportCount: reportCount ?? this.reportCount,
      isPublished: isPublished ?? this.isPublished,
    );
  }
}
