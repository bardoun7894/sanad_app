import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../models/reel_item.dart';

/// Fetches published YouTube Shorts from Sanad Therapy's official channel
/// (`UCWS5K6VFx3YrGBqhoVmMRSQ`) using YouTube's public Atom Shorts playlist
/// feed (`UUSH` + channel suffix) — no API key required.
class YouTubeShortsFeedService {
  static const String defaultChannelId = 'UCWS5K6VFx3YrGBqhoVmMRSQ';

  /// Converts a `UC...` channel ID to YouTube's auto-generated Shorts playlist
  /// ID (`UUSH...`).
  static String shortsPlaylistIdForChannel(String channelId) {
    final trimmed = channelId.trim();
    if (trimmed.startsWith('UC') && trimmed.length > 2) {
      return 'UUSH${trimmed.substring(2)}';
    }
    return trimmed;
  }

  static Uri shortsFeedUri({String channelId = defaultChannelId}) {
    final playlistId = shortsPlaylistIdForChannel(channelId);
    return Uri.https('www.youtube.com', '/feeds/videos.xml', {
      'playlist_id': playlistId,
    });
  }

  final http.Client _client;
  final String channelId;
  final Duration cacheTtl;

  List<ReelItem>? _cached;
  DateTime? _cachedAt;

  YouTubeShortsFeedService({
    http.Client? client,
    this.channelId = defaultChannelId,
    this.cacheTtl = const Duration(minutes: 10),
  }) : _client = client ?? http.Client();

  Future<List<ReelItem>> fetchShorts({bool forceRefresh = false}) async {
    final now = DateTime.now();
    if (!forceRefresh &&
        _cached != null &&
        _cachedAt != null &&
        now.difference(_cachedAt!) < cacheTtl) {
      return _cached!;
    }

    try {
      final uri = shortsFeedUri(channelId: channelId);
      final response = await _client
          .get(
            uri,
            headers: const {
              'Accept': 'application/atom+xml, application/xml, text/xml',
            },
          )
          .timeout(const Duration(seconds: 8));
      if (response.statusCode != 200 || response.body.isEmpty) {
        return _cached ?? const [];
      }
      final parsed = parseYouTubeShortsAtomXml(response.body);
      _cached = parsed;
      _cachedAt = now;
      return parsed;
    } catch (e) {
      debugPrint('YouTubeShortsFeedService error: $e');
      return _cached ?? const [];
    }
  }

  /// Pure parser for YouTube Atom XML feeds (`videos.xml?playlist_id=UUSH...`).
  static List<ReelItem> parseYouTubeShortsAtomXml(String xml) {
    if (xml.trim().isEmpty) return const [];

    final entryRegex = RegExp(
      r'<entry\b[^>]*>([\s\S]*?)</entry>',
      multiLine: true,
    );
    final videoIdRegex = RegExp(r'<yt:videoId>([^<]+)</yt:videoId>');
    final titleRegex = RegExp(r'<title>([\s\S]*?)</title>');
    final publishedRegex = RegExp(r'<published>([^<]+)</published>');
    final descRegex = RegExp(
      r'<media:description>([\s\S]*?)</media:description>',
    );
    final thumbRegex = RegExp(r'<media:thumbnail[^>]*url="([^"]+)"');

    final items = <ReelItem>[];
    final seenIds = <String>{};

    var order = 1000;
    for (final match in entryRegex.allMatches(xml)) {
      final block = match.group(1) ?? '';
      final videoId = videoIdRegex.firstMatch(block)?.group(1)?.trim() ?? '';
      if (videoId.isEmpty || !seenIds.add(videoId)) continue;

      final rawTitle = titleRegex.firstMatch(block)?.group(1) ?? '';
      final title = _unescapeXml(rawTitle).trim();
      final rawDesc = descRegex.firstMatch(block)?.group(1) ?? '';
      final desc = _unescapeXml(rawDesc).trim();
      final thumb =
          thumbRegex.firstMatch(block)?.group(1)?.trim() ??
          ReelItem.defaultYouTubeThumbnail(videoId);
      final rawPublished = publishedRegex.firstMatch(block)?.group(1)?.trim();
      final publishedAt =
          DateTime.tryParse(rawPublished ?? '') ?? DateTime.now();

      items.add(
        ReelItem(
          id: 'yt_$videoId',
          title: title.isNotEmpty ? title : 'سند ريلز',
          titleEn: title,
          caption: desc,
          captionEn: desc,
          videoUrl: 'https://www.youtube.com/shorts/$videoId',
          sourceType: ReelSourceType.youtubeShort,
          thumbnailUrl: thumb,
          durationSeconds: 45,
          category: 'سند ريلز',
          categoryEn: 'Sanad Reels',
          isPublished: true,
          order: order++,
          createdAt: publishedAt,
        ),
      );
    }

    return items;
  }

  /// Merges Admin-curated Firestore reels with live YouTube Shorts from the
  /// Sanad channel, deduplicating by YouTube video ID so CMS metadata takes
  /// precedence while preserving YouTube descriptions/upload timestamps, and
  /// sorting newest-first so the latest uploaded Short always appears first.
  static List<ReelItem> mergeReels({
    required List<ReelItem> firestoreReels,
    required List<ReelItem> youtubeShorts,
  }) {
    final ytById = <String, ReelItem>{};
    for (final yt in youtubeShorts) {
      final ytId = yt.youtubeVideoId;
      if (ytId != null && ytId.isNotEmpty) {
        ytById.putIfAbsent(ytId, () => yt);
      }
    }

    final seenYtIds = <String>{};
    final merged = <ReelItem>[];

    for (final r in firestoreReels) {
      final ytId = r.youtubeVideoId;
      if (ytId != null && ytId.isNotEmpty) {
        seenYtIds.add(ytId);
        final ytMatch = ytById[ytId];
        if (ytMatch != null) {
          merged.add(
            r.copyWith(
              caption: r.caption.trim().isNotEmpty ? r.caption : ytMatch.caption,
              captionEn: r.captionEn.trim().isNotEmpty
                  ? r.captionEn
                  : ytMatch.captionEn,
              thumbnailUrl: r.thumbnailUrl.trim().isNotEmpty
                  ? r.thumbnailUrl
                  : ytMatch.thumbnailUrl,
              createdAt: ytMatch.createdAt,
            ),
          );
          continue;
        }
      }
      merged.add(r);
    }

    for (final yt in youtubeShorts) {
      final ytId = yt.youtubeVideoId;
      if (ytId != null && seenYtIds.contains(ytId)) continue;
      if (ytId != null) seenYtIds.add(ytId);
      merged.add(yt);
    }

    merged.sort((a, b) {
      final byDate = b.createdAt.compareTo(a.createdAt);
      if (byDate != 0) return byDate;
      return a.order.compareTo(b.order);
    });

    return merged;
  }

  static String _unescapeXml(String input) {
    return input
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&apos;', "'");
  }
}
