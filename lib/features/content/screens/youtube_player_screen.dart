import 'dart:async';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/content_share_utils.dart';
import '../models/content_models.dart';
import '../services/content_engagement_service.dart';

class YouTubePlayerScreen extends StatefulWidget {
  final ContentItem content;

  const YouTubePlayerScreen({super.key, required this.content});

  @override
  State<YouTubePlayerScreen> createState() => _YouTubePlayerScreenState();
}

class _YouTubePlayerScreenState extends State<YouTubePlayerScreen> {
  static const String _embedOrigin = 'https://sanadtherapy.com';

  late final WebViewController _controller;
  bool _isLoading = true;
  bool _hasError = false;
  bool _completionRecorded = false;
  Timer? _fallbackWatchTimer;

  @override
  void initState() {
    super.initState();
    unawaited(
      ContentEngagementService.instance.recordView(
        contentId: widget.content.id,
        contentType: 'video',
      ),
    );
    _initController();
    _startFallbackCompletionTimer();
  }

  void _startFallbackCompletionTimer() {
    final mins = widget.content.durationMinutes;
    if (mins != null && mins > 0) {
      final seconds = (mins * 60 * 0.80).round().clamp(15, 3600);
      _fallbackWatchTimer = Timer(Duration(seconds: seconds), () {
        if (mounted && !_hasError) _markVideoCompleted();
      });
    }
  }

  void _markVideoCompleted() {
    if (_completionRecorded) return;
    _completionRecorded = true;
    _fallbackWatchTimer?.cancel();
    unawaited(
      ContentEngagementService.instance.recordComplete(
        contentId: widget.content.id,
        contentType: 'video',
      ),
    );
  }

  @override
  void dispose() {
    _fallbackWatchTimer?.cancel();
    super.dispose();
  }

  void _initController() {
    final videoId = widget.content.youTubeVideoId;
    if (videoId == null) return;

    final embedHtml =
        '''
<!DOCTYPE html>
<html>
<head>
  <meta charset="utf-8">
  <meta name="referrer" content="strict-origin-when-cross-origin">
  <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0">
  <style>
    * { margin: 0; padding: 0; box-sizing: border-box; }
    body { background: #000; width: 100%; height: 100vh; display: flex; align-items: center; justify-content: center; }
    .video-container { position: relative; width: 100%; padding-bottom: 56.25%; height: 0; }
    .video-container iframe { position: absolute; top: 0; left: 0; width: 100%; height: 100%; border: none; }
  </style>
</head>
<body>
  <div class="video-container">
    <iframe
      id="sanad-yt-player"
      src="https://www.youtube-nocookie.com/embed/$videoId?autoplay=1&playsinline=1&rel=0&modestbranding=1&enablejsapi=1&origin=$_embedOrigin&widget_referrer=$_embedOrigin"
      referrerpolicy="strict-origin-when-cross-origin"
      allow="accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture; web-share"
      allowfullscreen>
    </iframe>
  </div>
  <script>
    (function () {
      var reported = false;
      function notifyComplete() {
        if (reported) return;
        reported = true;
        if (window.SanadVideoChannel && window.SanadVideoChannel.postMessage) {
          window.SanadVideoChannel.postMessage('complete');
        }
      }
      window.addEventListener('message', function (event) {
        if (!event || !event.data) return;
        try {
          var data = typeof event.data === 'string' ? JSON.parse(event.data) : event.data;
          if (!data || !data.info) return;
          if (data.info.playerState === 0) {
            notifyComplete();
            return;
          }
          var dur = Number(data.info.duration || 0);
          var cur = Number(data.info.currentTime || 0);
          if (dur > 0 && (cur / dur) >= 0.80) {
            notifyComplete();
          }
        } catch (_) {}
      });
    })();
  </script>
</body>
</html>
''';

    late final PlatformWebViewControllerCreationParams params;
    if (WebViewPlatform.instance is WebKitWebViewPlatform) {
      params = WebKitWebViewControllerCreationParams(
        allowsInlineMediaPlayback: true,
        mediaTypesRequiringUserAction: const <PlaybackMediaTypes>{},
      );
    } else {
      params = const PlatformWebViewControllerCreationParams();
    }

    final controller = WebViewController.fromPlatformCreationParams(params);

    if (controller.platform is AndroidWebViewController) {
      final androidController = controller.platform as AndroidWebViewController;
      androidController.setMediaPlaybackRequiresUserGesture(false);
    }

    _controller = controller
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..addJavaScriptChannel(
        'SanadVideoChannel',
        onMessageReceived: (JavaScriptMessage msg) {
          if (msg.message == 'complete') {
            _markVideoCompleted();
          }
        },
      )
      ..setBackgroundColor(Colors.black)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (_) {
            if (mounted) {
              setState(() {
                _isLoading = true;
                _hasError = false;
              });
            }
          },
          onPageFinished: (_) {
            if (mounted) setState(() => _isLoading = false);
          },
          onWebResourceError: (error) {
            if (error.isForMainFrame == true) {
              if (mounted) {
                setState(() {
                  _isLoading = false;
                  _hasError = true;
                });
              }
            }
          },
          onNavigationRequest: (request) {
            final url = request.url;
            if (url.startsWith(_embedOrigin) ||
                url.contains('youtube-nocookie.com') ||
                url.contains('youtube.com') ||
                url.contains('youtu.be') ||
                url.startsWith('about:')) {
              return NavigationDecision.navigate;
            }
            launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
            return NavigationDecision.prevent;
          },
        ),
      )
      ..loadHtmlString(embedHtml, baseUrl: _embedOrigin);
  }

  void _openExternal() async {
    if (widget.content.contentUrl != null) {
      final uri = Uri.parse(widget.content.contentUrl!);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final videoId = widget.content.youTubeVideoId;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.content.localizedTitle(context),
          style: AppTypography.displayMedium.copyWith(
            color: isDark ? Colors.white : AppColors.textPrimary,
            fontSize: 18,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        centerTitle: true,
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.open_in_new),
            tooltip: 'فتح في يوتيوب',
            onPressed: _openExternal,
          ),
          IconButton(
            icon: const Icon(Icons.share),
            onPressed: () => ContentShareUtils.shareContent(widget.content),
          ),
        ],
      ),
      body: videoId == null
          ? Center(
              child: Text(
                'رابط الفيديو غير صالح',
                style: AppTypography.bodyLarge.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            )
          : Stack(
              children: [
                // Black background while loading
                Container(color: Colors.black),
                WebViewWidget(controller: _controller),
                if (_isLoading)
                  Container(
                    color: Colors.black,
                    child: const Center(
                      child: CircularProgressIndicator(color: Colors.white),
                    ),
                  ),
                if (_hasError && !_isLoading)
                  Container(
                    color: Colors.black,
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.error_outline,
                            color: Colors.white54,
                            size: 48,
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'تعذّر تشغيل الفيديو',
                            style: AppTypography.bodyLarge.copyWith(
                              color: Colors.white70,
                            ),
                          ),
                          const SizedBox(height: 12),
                          ElevatedButton.icon(
                            onPressed: _openExternal,
                            icon: const Icon(Icons.open_in_new),
                            label: const Text('فتح في يوتيوب'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.red,
                              foregroundColor: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}
