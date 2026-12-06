import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/widgets.dart';

enum ReelSourceType {
  storageMp4,
  youtubeShort;

  String get wireValue => switch (this) {
    ReelSourceType.storageMp4 => 'storage_mp4',
    ReelSourceType.youtubeShort => 'youtube_short',
  };

  static ReelSourceType fromWire(String? raw) {
    if ((raw ?? '').toLowerCase() == 'youtube_short') {
      return ReelSourceType.youtubeShort;
    }
    return ReelSourceType.storageMp4;
  }
}

/// Short vertical wellness video (9:16) curated by Sanad admins (Spec 010).
class ReelItem {
  final String id;
  final String title;
  final String titleEn;
  final String caption;
  final String captionEn;
  final String videoUrl;
  final ReelSourceType sourceType;
  final String thumbnailUrl;
  final int durationSeconds;
  final String category;
  final String categoryEn;
  final bool isPublished;
  final int order;
  final int viewsCount;
  final int likesCount;
  final DateTime createdAt;

  const ReelItem({
    required this.id,
    required this.title,
    this.titleEn = '',
    this.caption = '',
    this.captionEn = '',
    required this.videoUrl,
    this.sourceType = ReelSourceType.storageMp4,
    this.thumbnailUrl = '',
    this.durationSeconds = 30,
    this.category = 'العافية النفسية',
    this.categoryEn = 'Mental Wellness',
    this.isPublished = true,
    this.order = 0,
    this.viewsCount = 0,
    this.likesCount = 0,
    required this.createdAt,
  });

  ReelItem copyWith({
    String? id,
    String? title,
    String? titleEn,
    String? caption,
    String? captionEn,
    String? videoUrl,
    ReelSourceType? sourceType,
    String? thumbnailUrl,
    int? durationSeconds,
    String? category,
    String? categoryEn,
    bool? isPublished,
    int? order,
    int? viewsCount,
    int? likesCount,
    DateTime? createdAt,
  }) {
    return ReelItem(
      id: id ?? this.id,
      title: title ?? this.title,
      titleEn: titleEn ?? this.titleEn,
      caption: caption ?? this.caption,
      captionEn: captionEn ?? this.captionEn,
      videoUrl: videoUrl ?? this.videoUrl,
      sourceType: sourceType ?? this.sourceType,
      thumbnailUrl: thumbnailUrl ?? this.thumbnailUrl,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      category: category ?? this.category,
      categoryEn: categoryEn ?? this.categoryEn,
      isPublished: isPublished ?? this.isPublished,
      order: order ?? this.order,
      viewsCount: viewsCount ?? this.viewsCount,
      likesCount: likesCount ?? this.likesCount,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  bool get isYouTubeShort => sourceType == ReelSourceType.youtubeShort;

  String? get youtubeVideoId =>
      isYouTubeShort ? extractYouTubeShortId(videoUrl) : null;

  String get effectiveThumbnailUrl {
    if (thumbnailUrl.trim().isNotEmpty) return thumbnailUrl.trim();
    final ytId = youtubeVideoId;
    if (ytId != null) return defaultYouTubeThumbnail(ytId);
    return '';
  }

  /// Formats [durationSeconds] as `0:45` or `1:12`.
  String get formattedDuration {
    final clamped = durationSeconds < 0 ? 0 : durationSeconds;
    final mins = clamped ~/ 60;
    final secs = clamped % 60;
    return '$mins:${secs.toString().padLeft(2, '0')}';
  }

  String localizedTitle(BuildContext context) {
    final isEn = Localizations.localeOf(context).languageCode == 'en';
    if (isEn && titleEn.trim().isNotEmpty) return titleEn.trim();
    return title;
  }

  String localizedCaption(BuildContext context) {
    final isEn = Localizations.localeOf(context).languageCode == 'en';
    if (isEn && captionEn.trim().isNotEmpty) return captionEn.trim();
    return caption;
  }

  String localizedCategory(BuildContext context) {
    final isEn = Localizations.localeOf(context).languageCode == 'en';
    if (isEn && categoryEn.trim().isNotEmpty) return categoryEn.trim();
    return category;
  }

  factory ReelItem.fromFirestore(DocumentSnapshot doc) {
    final data = (doc.data() as Map<String, dynamic>?) ?? <String, dynamic>{};
    return ReelItem.fromMap(data, id: doc.id);
  }

  factory ReelItem.fromMap(Map<String, dynamic> data, {required String id}) {
    final rawCreated = data['created_at'];
    DateTime createdAt;
    if (rawCreated is Timestamp) {
      createdAt = rawCreated.toDate();
    } else if (rawCreated is int) {
      createdAt = DateTime.fromMillisecondsSinceEpoch(rawCreated);
    } else {
      createdAt = DateTime.now();
    }

    return ReelItem(
      id: id,
      title: (data['title'] as String?) ?? '',
      titleEn: (data['title_en'] as String?) ?? '',
      caption: (data['caption'] as String?) ?? '',
      captionEn: (data['caption_en'] as String?) ?? '',
      videoUrl: (data['video_url'] as String?) ?? '',
      sourceType: ReelSourceType.fromWire(data['source_type'] as String?),
      thumbnailUrl: (data['thumbnail_url'] as String?) ?? '',
      durationSeconds: (data['duration_seconds'] as num?)?.toInt() ?? 30,
      category: (data['category'] as String?) ?? 'العافية النفسية',
      categoryEn: (data['category_en'] as String?) ?? 'Mental Wellness',
      isPublished: (data['is_published'] as bool?) ?? true,
      order: (data['order'] as num?)?.toInt() ?? 0,
      viewsCount: (data['views_count'] as num?)?.toInt() ?? 0,
      likesCount: (data['likes_count'] as num?)?.toInt() ?? 0,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toFirestore({bool isCreate = false}) {
    return {
      'title': title.trim(),
      'title_en': titleEn.trim(),
      'caption': caption.trim(),
      'caption_en': captionEn.trim(),
      'video_url': videoUrl.trim(),
      'source_type': sourceType.wireValue,
      'thumbnail_url': effectiveThumbnailUrl,
      'duration_seconds': durationSeconds,
      'category': category.trim(),
      'category_en': categoryEn.trim(),
      'is_published': isPublished,
      'order': order,
      if (isCreate) 'views_count': viewsCount,
      if (isCreate) 'likes_count': likesCount,
      if (isCreate) 'created_at': FieldValue.serverTimestamp(),
      'updated_at': FieldValue.serverTimestamp(),
    };
  }

  /// Extracts an 11-character YouTube video ID from Shorts, watch, or youtu.be URLs.
  static String? extractYouTubeShortId(String url) {
    final trimmed = url.trim();
    if (trimmed.isEmpty) return null;
    final patterns = [
      RegExp(r'youtube\.com/shorts/([A-Za-z0-9_-]{11})'),
      RegExp(r'youtu\.be/([A-Za-z0-9_-]{11})'),
      RegExp(r'youtube\.com/watch\?.*v=([A-Za-z0-9_-]{11})'),
      RegExp(r'youtube\.com/embed/([A-Za-z0-9_-]{11})'),
      RegExp(r'^([A-Za-z0-9_-]{11})$'),
    ];
    for (final rx in patterns) {
      final match = rx.firstMatch(trimmed);
      if (match != null) return match.group(1);
    }
    return null;
  }

  static String defaultYouTubeThumbnail(String videoId) =>
      'https://img.youtube.com/vi/$videoId/hqdefault.jpg';
}
