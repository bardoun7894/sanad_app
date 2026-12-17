import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/widgets.dart';

class DailyQuote {
  final String id;
  final String text;
  final String textEn;
  final String author;
  final String authorEn;
  final DateTime publishDate;

  DailyQuote({
    required this.id,
    required this.text,
    this.textEn = '',
    required this.author,
    this.authorEn = '',
    required this.publishDate,
  });

  factory DailyQuote.fromJson(Map<String, dynamic> json) {
    return DailyQuote(
      id: json['id'] ?? '',
      text: json['text'] ?? '',
      textEn: json['text_en'] ?? '',
      author: json['author'] ?? 'Unknown',
      authorEn: json['author_en'] ?? '',
      publishDate:
          (json['publish_date'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }
}

/// Content types for recommendations
enum ContentType { article, exercise, podcast, video }

class ContentItem {
  final String id;
  final String title;
  final String titleEn;
  final String description;
  final String descriptionEn;
  final String type; // 'article', 'exercise', 'podcast', 'video'
  final String? category;
  final String? categoryEn;
  final List<String> tagsEn;
  final String? contentUrl;
  final String? thumbnailUrl;
  final bool isPremium;
  final bool isPublished;
  final List<String> moodTags;
  final DateTime? createdAt;
  final int? durationMinutes;

  ContentItem({
    required this.id,
    required this.title,
    this.titleEn = '',
    required this.description,
    this.descriptionEn = '',
    required this.type,
    this.category,
    this.categoryEn,
    this.tagsEn = const [],
    this.contentUrl,
    this.thumbnailUrl,
    this.isPremium = false,
    this.isPublished = true,
    this.moodTags = const [],
    this.createdAt,
    this.durationMinutes,
  });

  factory ContentItem.fromJson(Map<String, dynamic> json) {
    final rawTagsEn = json['tags_en'];
    final parsedTagsEn = rawTagsEn is Iterable
        ? rawTagsEn
              .map((e) => e.toString().trim())
              .where((e) => e.isNotEmpty)
              .toList(growable: false)
        : const <String>[];

    return ContentItem(
      id: json['id'] ?? '',
      title: json['title'] ?? '',
      titleEn: json['title_en'] ?? '',
      // Admin writes 'content_text', fallback to 'description'
      description: json['content_text'] ?? json['description'] ?? '',
      descriptionEn: json['content_text_en'] ?? json['description_en'] ?? '',
      type: json['type'] ?? 'article',
      category: json['category'],
      categoryEn: (json['category_en'] as String?)?.trim(),
      tagsEn: parsedTagsEn,
      // Admin writes 'media_url' or 'link_url', fallback to 'content_url'
      contentUrl: json['media_url'] ?? json['link_url'] ?? json['content_url'],
      // Fall back to media_url so images uploaded from the admin CMS show as
      // the article thumbnail without admins having to fill a separate field.
      thumbnailUrl: json['thumbnail_url'] ?? json['media_url'],
      isPremium: json['is_premium'] ?? false,
      isPublished: json['is_published'] ?? true,
      moodTags: List<String>.from(json['mood_tags'] ?? []),
      createdAt: (json['created_at'] as Timestamp?)?.toDate(),
      durationMinutes: (json['duration_minutes'] as num?)?.toInt(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'title_en': titleEn,
      'description': description,
      'description_en': descriptionEn,
      'type': type,
      'category': category,
      'category_en': categoryEn,
      'tags_en': tagsEn,
      'content_url': contentUrl,
      'thumbnail_url': thumbnailUrl,
      'is_premium': isPremium,
      'is_published': isPublished,
      'mood_tags': moodTags,
      if (durationMinutes != null) 'duration_minutes': durationMinutes,
    };
  }

  ContentItem copyWith({
    String? id,
    String? title,
    String? titleEn,
    String? description,
    String? descriptionEn,
    String? type,
    String? category,
    String? categoryEn,
    List<String>? tagsEn,
    String? contentUrl,
    String? thumbnailUrl,
    bool? isPremium,
    bool? isPublished,
    List<String>? moodTags,
    DateTime? createdAt,
    int? durationMinutes,
  }) {
    return ContentItem(
      id: id ?? this.id,
      title: title ?? this.title,
      titleEn: titleEn ?? this.titleEn,
      description: description ?? this.description,
      descriptionEn: descriptionEn ?? this.descriptionEn,
      type: type ?? this.type,
      category: category ?? this.category,
      categoryEn: categoryEn ?? this.categoryEn,
      tagsEn: tagsEn ?? this.tagsEn,
      contentUrl: contentUrl ?? this.contentUrl,
      thumbnailUrl: thumbnailUrl ?? this.thumbnailUrl,
      isPremium: isPremium ?? this.isPremium,
      isPublished: isPublished ?? this.isPublished,
      moodTags: moodTags ?? this.moodTags,
      createdAt: createdAt ?? this.createdAt,
      durationMinutes: durationMinutes ?? this.durationMinutes,
    );
  }

  factory ContentItem.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    data['id'] = doc.id;
    return ContentItem.fromJson(data);
  }

  /// Check if contentUrl is a YouTube video link
  bool get isYouTubeVideo {
    if (contentUrl == null) return false;
    final url = contentUrl!.toLowerCase();
    return url.contains('youtube.com') ||
        url.contains('youtu.be') ||
        url.contains('youtube-nocookie.com');
  }

  /// Extract YouTube video ID from URL
  String? get youTubeVideoId {
    if (contentUrl == null) return null;
    final uri = Uri.tryParse(contentUrl!);
    if (uri == null) return null;

    // youtube.com/watch?v=VIDEO_ID
    if (uri.host.contains('youtube.com')) {
      return uri.queryParameters['v'];
    }
    // youtu.be/VIDEO_ID
    if (uri.host.contains('youtu.be')) {
      return uri.pathSegments.isNotEmpty ? uri.pathSegments.first : null;
    }
    // youtube-nocookie.com/embed/VIDEO_ID
    if (uri.host.contains('youtube-nocookie.com') &&
        uri.pathSegments.length >= 2) {
      return uri.pathSegments[1];
    }
    return null;
  }

  /// Formatted duration string (Arabic default for backward compatibility)
  String get formattedDuration {
    if (durationMinutes == null) return '';
    if (durationMinutes! >= 60) {
      final hours = durationMinutes! ~/ 60;
      final mins = durationMinutes! % 60;
      return mins > 0 ? '$hours ساعة $mins دقيقة' : '$hours ساعة';
    }
    return '$durationMinutes دقيقة';
  }

  /// Locale-aware compact reading/listening duration label.
  String localizedDuration(BuildContext context) {
    if (durationMinutes == null || durationMinutes! <= 0) return '';
    final locale = Localizations.localeOf(context).languageCode.toLowerCase();
    if (locale.startsWith('en')) {
      if (durationMinutes! >= 60) {
        final hours = durationMinutes! ~/ 60;
        final mins = durationMinutes! % 60;
        return mins > 0 ? '${hours}h ${mins}m' : '${hours}h';
      }
      return '$durationMinutes min';
    }
    if (locale.startsWith('fr')) {
      return '$durationMinutes min';
    }
    return formattedDuration;
  }
}

// ---------------------------------------------------------------------------
// Localization helpers
// ---------------------------------------------------------------------------

final RegExp _emojiStripPattern = RegExp(
  r'[\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}\u{FE0E}\u{FE0F}\u{200D}]',
  unicode: true,
);

String _sanitizeTagText(String raw) {
  return raw.replaceAll(_emojiStripPattern, '').replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// Curated fallback dictionary translating legacy Arabic categories into clean
/// English tags when `category_en` has not yet been backfilled in Firestore.
const Map<String, String> _legacyArabicToEnglishCategory = {
  'العلاج المعرفي السلوكي': 'Cognitive Behavioral',
  'الحياة والنمو': 'Life & Growth',
  'العلاقات والتواصل': 'Relationships & Communication',
  'الأسرة والطفولة': 'Family & Parenting',
  'الاضطرابات النفسية': 'Mental Wellbeing',
  'الصحة النفسية': 'Mental Wellbeing',
  'التأمل والاسترخاء': 'Mindfulness & Relaxation',
  'التأمل': 'Mindfulness',
  'الاسترخاء': 'Relaxation',
  'التنفس': 'Breathing',
  'تمارين التنفس': 'Breathing Exercises',
  'النوم': 'Sleep',
  'القلق': 'Anxiety',
  'القلق والتوتر': 'Anxiety & Stress',
  'التوتر': 'Stress',
  'الضغط النفسي': 'Stress Management',
  'الاكتئاب': 'Mood & Resilience',
  'الثقة بالنفس': 'Self-Confidence',
  'النمو الشخصي': 'Personal Growth',
  'تطوير الذات': 'Self-Development',
  'العناية بالذات': 'Self-Care',
  'الامتنان': 'Gratitude',
  'التركيز': 'Focus',
  'العمل والحياة': 'Work-Life Balance',
  'العادات والتفكير': 'Habits & Mindset',
  'المشاعر والعواطف': 'Emotions',
  'عام': 'General',
};

extension ContentItemLocalization on ContentItem {
  String localizedTitle(BuildContext context) {
    final locale = Localizations.localeOf(context).languageCode;
    if (locale.toLowerCase().startsWith('en') && titleEn.trim().isNotEmpty) {
      return titleEn;
    }
    return title;
  }

  String localizedDescription(BuildContext context) {
    final locale = Localizations.localeOf(context).languageCode;
    if (locale.toLowerCase().startsWith('en') &&
        descriptionEn.trim().isNotEmpty) {
      return descriptionEn;
    }
    return description;
  }

  /// Resolves the category/tag label for [localeCode] ('ar', 'en', 'fr').
  /// Strips stray emojis so pills stay clean and dictionary lookups match.
  /// In English mode: prefers explicit `categoryEn`, then curated legacy
  /// dictionary lookup, then sanitized `category`.
  String localizedCategoryForLocale(String localeCode, {String? fallback}) {
    final rawAr = _sanitizeTagText(category ?? '');
    final rawEn = _sanitizeTagText(categoryEn ?? '');
    final isEn = localeCode.toLowerCase().startsWith('en');

    if (isEn) {
      if (rawEn.isNotEmpty) return rawEn;
      if (rawAr.isNotEmpty) {
        return _legacyArabicToEnglishCategory[rawAr] ?? rawAr;
      }
      return fallback ?? '';
    }
    if (rawAr.isNotEmpty) return rawAr;
    if (rawEn.isNotEmpty) return rawEn;
    return fallback ?? '';
  }

  String localizedCategory(BuildContext context, {String? fallback}) {
    final locale = Localizations.localeOf(context).languageCode;
    return localizedCategoryForLocale(locale, fallback: fallback);
  }

  List<String> localizedTagsForLocale(String localeCode) {
    final isEn = localeCode.toLowerCase().startsWith('en');
    if (isEn && tagsEn.isNotEmpty) return tagsEn;
    final cat = localizedCategoryForLocale(localeCode);
    if (cat.isNotEmpty) return [cat];
    return const [];
  }

  List<String> localizedTags(BuildContext context) {
    final locale = Localizations.localeOf(context).languageCode;
    return localizedTagsForLocale(locale);
  }
}

extension DailyQuoteLocalization on DailyQuote {
  String localizedText(BuildContext context) {
    final locale = Localizations.localeOf(context).languageCode;
    if (locale.toLowerCase().startsWith('en') && textEn.trim().isNotEmpty) {
      return textEn;
    }
    return text;
  }

  String localizedAuthor(BuildContext context) {
    final locale = Localizations.localeOf(context).languageCode;
    if (locale.toLowerCase().startsWith('en') && authorEn.trim().isNotEmpty) {
      return authorEn;
    }
    return author;
  }
}
