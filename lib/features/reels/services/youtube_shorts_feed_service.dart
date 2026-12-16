import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../../../core/services/app_config.dart';
import '../models/reel_item.dart';

/// Fetches published YouTube Shorts from Sanad Therapy's official channel
/// (`UCWS5K6VFx3YrGBqhoVmMRSQ`) with a resilient 3-tier fallback chain:
/// 1. YouTube Data API v3 (`playlistItems` on `UUSH...`, up to 50 Shorts)
/// 2. Public YouTube Atom XML feed (`videos.xml?playlist_id=UUSH...`)
/// 3. Public Channel `/shorts` HTML (`ytInitialData`)
///
/// The fallback chain prevents Reels from vanishing whenever YouTube's
/// public RSS Feeds server returns HTTP 503 or rate-limits requests.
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

  static Uri shortsDataApiUri({
    String channelId = defaultChannelId,
    required String apiKey,
    int maxResults = 50,
  }) {
    final playlistId = shortsPlaylistIdForChannel(channelId);
    return Uri.https('www.googleapis.com', '/youtube/v3/playlistItems', {
      'part': 'snippet',
      'playlistId': playlistId,
      'maxResults': '${maxResults.clamp(1, 50)}',
      'key': apiKey,
    });
  }

  static Uri channelShortsPageUri({String channelId = defaultChannelId}) {
    return Uri.https('www.youtube.com', '/channel/${channelId.trim()}/shorts');
  }

  final http.Client _client;
  final String channelId;
  final Duration cacheTtl;
  final String Function() _apiKeyProvider;

  List<ReelItem>? _cached;
  DateTime? _cachedAt;

  YouTubeShortsFeedService({
    http.Client? client,
    this.channelId = defaultChannelId,
    this.cacheTtl = const Duration(minutes: 10),
    String? apiKey,
    String Function()? apiKeyProvider,
  }) : _client = client ?? http.Client(),
       _apiKeyProvider = apiKeyProvider ??
           (apiKey != null ? () => apiKey : _defaultApiKeyProvider);

  static String _defaultApiKeyProvider() {
    try {
      return AppConfig.youtubeApiKey.trim();
    } catch (_) {
      return '';
    }
  }

  Future<List<ReelItem>> fetchShorts({bool forceRefresh = false}) async {
    final now = DateTime.now();
    if (!forceRefresh &&
        _cached != null &&
        _cached!.isNotEmpty &&
        _cachedAt != null &&
        now.difference(_cachedAt!) < cacheTtl) {
      return _cached!;
    }

    // 1. Primary: YouTube Data API v3 (most reliable, full descriptions & dates)
    final apiKey = _apiKeyProvider().trim();
    if (apiKey.isNotEmpty) {
      final apiItems = await _fetchViaDataApi(apiKey);
      if (apiItems.isNotEmpty) {
        _cached = apiItems;
        _cachedAt = now;
        return apiItems;
      }
    }

    // 2. Fallback 1: Public Atom XML feed (no API key required)
    final atomItems = await _fetchViaAtomFeed();
    if (atomItems.isNotEmpty) {
      _cached = atomItems;
      _cachedAt = now;
      return atomItems;
    }

    // 3. Fallback 2: Channel /shorts page ytInitialData (resilient when RSS 503s)
    final htmlItems = await _fetchViaChannelShortsHtml(referenceTime: now);
    if (htmlItems.isNotEmpty) {
      _cached = htmlItems;
      _cachedAt = now;
      return htmlItems;
    }

    return _cached ?? const [];
  }

  Future<List<ReelItem>> _fetchViaDataApi(String apiKey) async {
    try {
      final uri = shortsDataApiUri(channelId: channelId, apiKey: apiKey);
      final response = await _client
          .get(uri, headers: const {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 8));
      if (response.statusCode != 200 || response.body.isEmpty) {
        debugPrint(
          'YouTubeShortsFeedService Data API HTTP ${response.statusCode}',
        );
        return const [];
      }
      return parseYouTubeDataApiJson(response.body);
    } catch (e) {
      debugPrint('YouTubeShortsFeedService Data API error: $e');
      return const [];
    }
  }

  Future<List<ReelItem>> _fetchViaAtomFeed() async {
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
        debugPrint(
          'YouTubeShortsFeedService Atom feed HTTP ${response.statusCode}',
        );
        return const [];
      }
      return parseYouTubeShortsAtomXml(response.body);
    } catch (e) {
      debugPrint('YouTubeShortsFeedService Atom feed error: $e');
      return const [];
    }
  }

  Future<List<ReelItem>> _fetchViaChannelShortsHtml({
    DateTime? referenceTime,
  }) async {
    try {
      final uri = channelShortsPageUri(channelId: channelId);
      final response = await _client
          .get(
            uri,
            headers: const {
              'Accept': 'text/html,application/xhtml+xml',
              'Accept-Language': 'ar,en;q=0.9',
              'User-Agent':
                  'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36',
            },
          )
          .timeout(const Duration(seconds: 10));
      if (response.statusCode != 200 || response.body.isEmpty) {
        debugPrint(
          'YouTubeShortsFeedService HTML fallback HTTP ${response.statusCode}',
        );
        return const [];
      }
      return parseChannelShortsHtml(
        response.body,
        referenceTime: referenceTime,
      );
    } catch (e) {
      debugPrint('YouTubeShortsFeedService HTML fallback error: $e');
      return const [];
    }
  }

  /// Pure parser for YouTube Data API v3 `playlistItems` JSON responses.
  static List<ReelItem> parseYouTubeDataApiJson(String jsonBody) {
    if (jsonBody.trim().isEmpty) return const [];
    try {
      final decoded = jsonDecode(jsonBody);
      if (decoded is! Map<String, dynamic>) return const [];
      final rawItems = decoded['items'];
      if (rawItems is! List) return const [];

      final items = <ReelItem>[];
      final seenIds = <String>{};
      var order = 1000;

      for (final raw in rawItems) {
        if (raw is! Map) continue;
        final snippet = raw['snippet'];
        if (snippet is! Map) continue;

        final resourceId = snippet['resourceId'];
        final videoId =
            (resourceId is Map ? resourceId['videoId'] as String? : null)
                ?.trim() ??
            '';
        if (videoId.isEmpty || !seenIds.add(videoId)) continue;

        final title = ((snippet['title'] as String?) ?? '').trim();
        if (title == 'Private video' || title == 'Deleted video') continue;

        final desc = ((snippet['description'] as String?) ?? '').trim();
        final thumbnails = snippet['thumbnails'];
        String? thumbUrl;
        if (thumbnails is Map) {
          final picked =
              thumbnails['high'] ??
              thumbnails['medium'] ??
              thumbnails['default'];
          if (picked is Map && picked['url'] is String) {
            thumbUrl = (picked['url'] as String).trim();
          }
        }
        final publishedRaw = (snippet['publishedAt'] as String?)?.trim();
        final publishedAt =
            DateTime.tryParse(publishedRaw ?? '') ?? DateTime.now();

        items.add(
          ReelItem(
            id: 'yt_$videoId',
            title: title.isNotEmpty ? title : 'سند ريلز',
            titleEn: title,
            caption: desc,
            captionEn: desc,
            videoUrl: 'https://www.youtube.com/shorts/$videoId',
            sourceType: ReelSourceType.youtubeShort,
            thumbnailUrl: (thumbUrl != null && thumbUrl.isNotEmpty)
                ? thumbUrl
                : ReelItem.defaultYouTubeThumbnail(videoId),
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
    } catch (e) {
      debugPrint('YouTubeShortsFeedService JSON parse error: $e');
      return const [];
    }
  }

  /// Pure parser for YouTube's public `/channel/<id>/shorts` HTML page
  /// (`ytInitialData`), used only when both Data API v3 and Atom XML fail.
  static List<ReelItem> parseChannelShortsHtml(
    String html, {
    DateTime? referenceTime,
  }) {
    if (html.trim().isEmpty) return const [];
    final jsonText = _extractYtInitialDataJson(html);
    if (jsonText == null || jsonText.isEmpty) return const [];

    try {
      final decoded = jsonDecode(jsonText);
      final found = <({String videoId, String title, String? thumb})>[];
      final seenIds = <String>{};

      void walk(Object? node) {
        if (node is Map) {
          final lockup = node['shortsLockupViewModel'];
          if (lockup is Map) {
            final onTap = lockup['onTap'];
            final cmd = onTap is Map ? onTap['innertubeCommand'] : null;
            final endpoint = cmd is Map ? cmd['reelWatchEndpoint'] : null;
            final videoId =
                (endpoint is Map ? endpoint['videoId'] as String? : null)
                    ?.trim() ??
                '';
            if (videoId.length == 11 && seenIds.add(videoId)) {
              final meta = lockup['overlayMetadata'];
              final primary = meta is Map ? meta['primaryText'] : null;
              final title =
                  (primary is Map ? primary['content'] as String? : null)
                      ?.trim() ??
                  '';
              String? thumb;
              final thumbObj = lockup['thumbnail'];
              final sources = thumbObj is Map ? thumbObj['sources'] : null;
              if (sources is List && sources.isNotEmpty && sources.first is Map) {
                thumb = (sources.first['url'] as String?)?.trim();
              }
              found.add((videoId: videoId, title: title, thumb: thumb));
            }
          }

          final reelRenderer = node['reelItemRenderer'];
          if (reelRenderer is Map) {
            final videoId = ((reelRenderer['videoId'] as String?) ?? '').trim();
            if (videoId.length == 11 && seenIds.add(videoId)) {
              final headline = reelRenderer['headline'];
              final title =
                  (headline is Map ? headline['simpleText'] as String? : null)
                      ?.trim() ??
                  '';
              found.add((videoId: videoId, title: title, thumb: null));
            }
          }

          for (final value in node.values) {
            walk(value);
          }
        } else if (node is List) {
          for (final value in node) {
            walk(value);
          }
        }
      }

      walk(decoded);
      if (found.isEmpty) return const [];

      final baseTime = referenceTime ?? DateTime.now();
      final items = <ReelItem>[];
      for (var i = 0; i < found.length; i++) {
        final entry = found[i];
        items.add(
          ReelItem(
            id: 'yt_${entry.videoId}',
            title: entry.title.isNotEmpty ? entry.title : 'سند ريلز',
            titleEn: entry.title,
            caption: '',
            captionEn: '',
            videoUrl: 'https://www.youtube.com/shorts/${entry.videoId}',
            sourceType: ReelSourceType.youtubeShort,
            thumbnailUrl: (entry.thumb != null && entry.thumb!.isNotEmpty)
                ? entry.thumb!
                : ReelItem.defaultYouTubeThumbnail(entry.videoId),
            durationSeconds: 45,
            category: 'سند ريلز',
            categoryEn: 'Sanad Reels',
            isPublished: true,
            order: 1000 + i,
            // Preserve the newest-first ordering returned by YouTube's Shorts tab.
            createdAt: baseTime.subtract(Duration(minutes: i)),
          ),
        );
      }
      return items;
    } catch (e) {
      debugPrint('YouTubeShortsFeedService HTML parse error: $e');
      return const [];
    }
  }

  static String? _extractYtInitialDataJson(String html) {
    final markers = ['var ytInitialData = ', 'window["ytInitialData"] = '];
    for (final marker in markers) {
      final startIdx = html.indexOf(marker);
      if (startIdx == -1) continue;
      final jsonStart = html.indexOf('{', startIdx + marker.length);
      if (jsonStart == -1) continue;
      final endIdx = html.indexOf(';</script>', jsonStart);
      if (endIdx != -1) {
        return html.substring(jsonStart, endIdx);
      }
    }
    return null;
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
