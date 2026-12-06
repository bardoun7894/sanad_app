import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../models/reel_item.dart';

/// Reliable YouTube Shorts WebView surface for Sanad Reels.
/// Uses the official YouTube IFrame Player API with `https://sanadtherapy.com`
/// origin + `strict-origin-when-cross-origin` referrer policy (fixes YouTube
/// Error 153 on mobile WebViews), iOS inline playback, and automatic retry /
/// external YouTube fallback if embedding is blocked.
class YouTubeShortSurface extends StatefulWidget {
  final ReelItem reel;
  final bool isAr;
  final bool isActive;
  final bool isMuted;

  const YouTubeShortSurface({
    super.key,
    required this.reel,
    required this.isAr,
    required this.isActive,
    required this.isMuted,
  });

  @override
  State<YouTubeShortSurface> createState() => YouTubeShortSurfaceState();
}

class YouTubeShortSurfaceState extends State<YouTubeShortSurface> {
  static const String _embedOrigin = 'https://sanadtherapy.com';

  WebViewController? _webController;
  bool _isPaused = false;
  bool _isReady = false;
  bool _hasEmbedError = false;
  int? _embedErrorCode;

  @override
  void initState() {
    super.initState();
    if (widget.isActive) {
      _initWebView();
    }
  }

  @override
  void didUpdateWidget(covariant YouTubeShortSurface oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.reel.id != oldWidget.reel.id) {
      _webController = null;
      _isReady = false;
      _isPaused = false;
      _hasEmbedError = false;
      _embedErrorCode = null;
      if (widget.isActive) {
        _initWebView();
      }
      return;
    }

    if (widget.isActive && !oldWidget.isActive) {
      if (_webController == null) {
        _initWebView();
      } else {
        _isPaused = false;
        _runPlayerJs('window.sanadPlay && window.sanadPlay();');
      }
    } else if (!widget.isActive && oldWidget.isActive) {
      _runPlayerJs('window.sanadPause && window.sanadPause();');
    }

    if (widget.isMuted != oldWidget.isMuted) {
      _runPlayerJs(
        widget.isMuted
            ? 'window.sanadMute && window.sanadMute();'
            : 'window.sanadUnMute && window.sanadUnMute();',
      );
    }
  }

  /// Builds the embed HTML using the YouTube IFrame Player API with valid
  /// origin & referrer headers to avoid Error 153 on mobile WebViews.
  static String buildEmbedHtml({
    required String videoId,
    required bool isMuted,
  }) {
    final muteVal = isMuted ? 1 : 0;
    return '''
<!DOCTYPE html>
<html>
<head>
<meta charset="utf-8">
<meta name="referrer" content="strict-origin-when-cross-origin">
<meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no">
<style>
  html, body { margin:0; padding:0; width:100%; height:100%; background:#071318; overflow:hidden; }
  #player-wrap { position:fixed; inset:0; width:100%; height:100%; }
  #player, iframe { position:absolute; inset:0; width:100%; height:100%; border:0; }
</style>
</head>
<body>
  <div id="player-wrap"><div id="player"></div></div>
  <script>
    var player = null;
    function notify(msg) {
      try {
        if (window.SanadReelBridge) {
          window.SanadReelBridge.postMessage(String(msg));
        }
      } catch (e) {}
    }
    window.sanadPlay = function() { try { if (player && player.playVideo) player.playVideo(); } catch (e) {} };
    window.sanadPause = function() { try { if (player && player.pauseVideo) player.pauseVideo(); } catch (e) {} };
    window.sanadMute = function() { try { if (player && player.mute) player.mute(); } catch (e) {} };
    window.sanadUnMute = function() { try { if (player && player.unMute) player.unMute(); } catch (e) {} };

    function onYouTubeIframeAPIReady() {
      try {
        player = new YT.Player('player', {
          width: '100%',
          height: '100%',
          videoId: '$videoId',
          playerVars: {
            autoplay: 1,
            playsinline: 1,
            mute: $muteVal,
            loop: 1,
            playlist: '$videoId',
            controls: 0,
            modestbranding: 1,
            rel: 0,
            iv_load_policy: 3,
            fs: 0,
            origin: '$_embedOrigin',
            widget_referrer: '$_embedOrigin'
          },
          events: {
            onReady: function(e) {
              if ($muteVal === 1) { e.target.mute(); } else { e.target.unMute(); }
              e.target.playVideo();
              notify('ready');
            },
            onStateChange: function(e) {
              if (e.data === 1) notify('playing');
              else if (e.data === 2) notify('paused');
              else if (e.data === 0) {
                e.target.seekTo(0);
                e.target.playVideo();
              }
            },
            onError: function(e) {
              notify('error:' + e.data);
            }
          }
        });
      } catch (err) {
        notify('error:init');
      }
    }

    var tag = document.createElement('script');
    tag.src = 'https://www.youtube.com/iframe_api';
    tag.onerror = function() { notify('error:script'); };
    document.head.appendChild(tag);
  </script>
</body>
</html>
''';
  }

  void _initWebView() {
    final id = widget.reel.youtubeVideoId;
    if (kIsWeb || id == null || id.isEmpty) {
      if (mounted) {
        setState(() => _hasEmbedError = true);
      }
      return;
    }

    try {
      late final PlatformWebViewControllerCreationParams params;
      if (WebViewPlatform.instance is WebKitWebViewPlatform) {
        params = WebKitWebViewControllerCreationParams(
          allowsInlineMediaPlayback: true,
          mediaTypesRequiringUserAction: const <PlaybackMediaTypes>{},
        );
      } else {
        params = const PlatformWebViewControllerCreationParams();
      }

      final controller = WebViewController.fromPlatformCreationParams(params)
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setBackgroundColor(const Color(0xFF071318))
        ..addJavaScriptChannel(
          'SanadReelBridge',
          onMessageReceived: _handleBridgeMessage,
        )
        ..setNavigationDelegate(
          NavigationDelegate(
            onWebResourceError: (error) {
              if (error.isForMainFrame == true && mounted) {
                setState(() {
                  _hasEmbedError = true;
                  _isReady = false;
                });
              }
            },
            onNavigationRequest: (request) {
              final url = request.url;
              if (url.startsWith(_embedOrigin) ||
                  url.contains('youtube.com') ||
                  url.contains('youtube-nocookie.com') ||
                  url.contains('googlevideo.com') ||
                  url.contains('ytimg.com') ||
                  url.startsWith('about:') ||
                  url.startsWith('data:')) {
                return NavigationDecision.navigate;
              }
              final uri = Uri.tryParse(url);
              if (uri != null) {
                launchUrl(uri, mode: LaunchMode.externalApplication);
              }
              return NavigationDecision.prevent;
            },
          ),
        );

      final platform = controller.platform;
      if (platform is AndroidWebViewController) {
        platform.setMediaPlaybackRequiresUserGesture(false);
      }

      final html = buildEmbedHtml(videoId: id, isMuted: widget.isMuted);
      controller.loadHtmlString(html, baseUrl: _embedOrigin);

      _webController = controller;
      _hasEmbedError = false;
      _embedErrorCode = null;
    } catch (_) {
      _webController = null;
      _hasEmbedError = true;
    }
  }

  void _handleBridgeMessage(JavaScriptMessage msg) {
    if (!mounted) return;
    final payload = msg.message.trim();
    if (payload == 'ready' || payload == 'playing') {
      setState(() {
        _isReady = true;
        _hasEmbedError = false;
        if (payload == 'playing') _isPaused = false;
      });
    } else if (payload == 'paused') {
      setState(() => _isPaused = true);
    } else if (payload.startsWith('error:')) {
      final code = int.tryParse(payload.substring(6));
      setState(() {
        _hasEmbedError = true;
        _isReady = false;
        _embedErrorCode = code;
      });
    }
  }

  void _runPlayerJs(String js) {
    final ctrl = _webController;
    if (ctrl == null) return;
    ctrl.runJavaScript(js).catchError((_) {});
  }

  void togglePlayPause() {
    if (_webController == null || _hasEmbedError) return;
    setState(() => _isPaused = !_isPaused);
    _runPlayerJs(
      _isPaused
          ? 'window.sanadPause && window.sanadPause();'
          : 'window.sanadPlay && window.sanadPlay();',
    );
  }

  void _retryEmbed() {
    setState(() {
      _hasEmbedError = false;
      _isReady = false;
      _isPaused = false;
      _embedErrorCode = null;
      _webController = null;
    });
    _initWebView();
  }

  Future<void> _openInYouTube() async {
    final uri = Uri.tryParse(widget.reel.videoUrl);
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_webController != null && widget.isActive && !_hasEmbedError) {
      return Stack(
        fit: StackFit.expand,
        children: [
          ReelPosterBackdrop(reel: widget.reel),
          // IgnorePointer keeps Flutter's vertical PageView swipes silky smooth.
          IgnorePointer(
            child: AnimatedOpacity(
              opacity: _isReady ? 1.0 : 0.0,
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOut,
              child: WebViewWidget(controller: _webController!),
            ),
          ),
          if (!_isReady)
            const Center(
              child: SizedBox(
                width: 34,
                height: 34,
                child: CircularProgressIndicator(
                  strokeWidth: 2.6,
                  color: Colors.white,
                ),
              ),
            ),
          if (_isReady && _isPaused)
            Center(
              child: Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.46),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.65),
                  ),
                ),
                child: const Icon(
                  Icons.play_arrow_rounded,
                  color: Colors.white,
                  size: 38,
                ),
              ),
            ),
        ],
      );
    }

    final showFallback =
        kIsWeb || _hasEmbedError || (widget.isActive && _webController == null);

    return Stack(
      fit: StackFit.expand,
      children: [
        ReelPosterBackdrop(reel: widget.reel),
        if (showFallback) ...[
          DecoratedBox(
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.42),
            ),
          ),
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_hasEmbedError && !kIsWeb) ...[
                    Text(
                      widget.isAr
                          ? 'تعذر تشغيل المقطع داخل التطبيق الآن'
                          : 'Unable to play inline right now',
                      textAlign: TextAlign.center,
                      style: AppTypography.labelLarge.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (_embedErrorCode != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Code $_embedErrorCode',
                        style: AppTypography.caption.copyWith(
                          color: Colors.white60,
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                  ],
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    alignment: WrapAlignment.center,
                    children: [
                      ElevatedButton.icon(
                        onPressed: _openInYouTube,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 12,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                        icon: const Icon(Icons.play_arrow_rounded),
                        label: Text(
                          widget.isAr ? 'مشاهدة على يوتيوب' : 'Watch on YouTube',
                        ),
                      ),
                      if (!kIsWeb && _hasEmbedError)
                        OutlinedButton.icon(
                          onPressed: _retryEmbed,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            side: BorderSide(
                              color: Colors.white.withValues(alpha: 0.55),
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                          icon: const Icon(Icons.refresh_rounded, size: 18),
                          label: Text(
                            widget.isAr ? 'إعادة المحاولة' : 'Retry',
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class ReelPosterBackdrop extends StatelessWidget {
  final ReelItem reel;

  const ReelPosterBackdrop({super.key, required this.reel});

  @override
  Widget build(BuildContext context) {
    final thumb = reel.effectiveThumbnailUrl;
    if (thumb.isEmpty) {
      return const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF0E3C47), Color(0xFF071318)],
          ),
        ),
      );
    }
    return CachedNetworkImage(
      imageUrl: thumb,
      fit: BoxFit.cover,
      placeholder: (_, _) => const ColoredBox(color: Color(0xFF0A1F26)),
      errorWidget: (_, _, _) => const ColoredBox(color: Color(0xFF0A1F26)),
    );
  }
}
