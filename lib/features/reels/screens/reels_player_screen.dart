import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import '../../../core/l10n/language_provider.dart';
import '../../../core/services/sanad_sound_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/soft_glass_tokens.dart';
import '../../../core/widgets/glass_card.dart';
import '../../../core/widgets/sanad_glass_background.dart';
import '../../../routes/app_routes.dart';
import '../controllers/reel_player_pool.dart';
import '../models/reel_item.dart';
import '../providers/reels_provider.dart';
import '../repositories/reels_repository.dart';

/// Full-screen vertical 9:16 Sanad Reels player with a 3-controller sliding
/// memory window, YouTube Shorts fallback, lifecycle/call pause, and a calm
/// anti-doomscroll end-of-playlist reflection card (Spec 010).
class ReelsPlayerScreen extends ConsumerStatefulWidget {
  final String? initialReelId;
  final List<ReelItem>? reelsOverride;

  const ReelsPlayerScreen({
    super.key,
    this.initialReelId,
    this.reelsOverride,
  });

  @override
  ConsumerState<ReelsPlayerScreen> createState() => _ReelsPlayerScreenState();
}

class _ReelsPlayerScreenState extends ConsumerState<ReelsPlayerScreen>
    with WidgetsBindingObserver {
  PageController? _pageController;
  ReelPlayerPool? _pool;
  String _poolSignature = '';
  int _currentPage = 0;
  final Set<String> _countedViews = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pool?.dispose();
    _pageController?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      _pool?.pauseAll();
    } else if (state == AppLifecycleState.resumed) {
      _pool?.resumeCurrentIfAllowed();
    }
  }

  void _syncPool(List<ReelItem> reels) {
    final sig = reels.map((r) => r.id).join(',');
    if (sig == _poolSignature) return;
    _poolSignature = sig;

    _pool?.dispose();
    _pageController?.dispose();

    int startIdx = 0;
    if (widget.initialReelId != null) {
      final found = reels.indexWhere((r) => r.id == widget.initialReelId);
      if (found >= 0) startIdx = found;
    }

    _currentPage = startIdx;
    _pageController = PageController(initialPage: startIdx);
    _pool = ReelPlayerPool(reels: reels);
    if (reels.isNotEmpty) {
      _pool!.focusIndex(startIdx);
      _trackViewAndLike(reels[startIdx]);
    }
  }

  void _trackViewAndLike(ReelItem reel) {
    ref.read(likedReelsProvider.notifier).ensureLoaded(reel.id);
    if (_countedViews.add(reel.id) &&
        widget.reelsOverride == null &&
        !reel.id.startsWith('yt_')) {
      ref.read(reelsRepositoryProvider).incrementViews(reel.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.reelsOverride != null) {
      return _buildScaffold(context, widget.reelsOverride!);
    }

    final reelsAsync = ref.watch(publishedReelsProvider);
    final isAr = ref.watch(languageProvider).language == AppLanguage.arabic;

    return reelsAsync.when(
      loading: () => const Scaffold(
        backgroundColor: Color(0xFF0A161B),
        body: Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
      ),
      error: (err, _) => Scaffold(
        backgroundColor: const Color(0xFF0A161B),
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          foregroundColor: Colors.white,
        ),
        body: Center(
          child: Text(
            isAr ? 'تعذر تحميل المقاطع' : 'Unable to load reels',
            style: const TextStyle(color: Colors.white70),
          ),
        ),
      ),
      data: (reels) => _buildScaffold(context, reels),
    );
  }

  Widget _buildScaffold(BuildContext context, List<ReelItem> reels) {
    final isAr = ref.watch(languageProvider).language == AppLanguage.arabic;
    if (reels.isEmpty) {
      return Scaffold(
        body: SanadGlassBackground(
          child: SafeArea(
            child: Column(
              children: [
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: IconButton(
                    icon: const Icon(Icons.arrow_back_ios_rounded),
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                ),
                Expanded(
                  child: ReelsEndCard(
                    isAr: isAr,
                    isEmptyCatalog: true,
                    onGoExercises: () => context.push(AppRoutes.exercises),
                    onOpenJournal: () => context.push(AppRoutes.journal),
                    onClose: () => Navigator.of(context).maybePop(),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    _syncPool(reels);

    return Scaffold(
      backgroundColor: const Color(0xFF071318),
      body: Stack(
        children: [
          PageView.builder(
            controller: _pageController,
            scrollDirection: Axis.vertical,
            itemCount: reels.length + 1, // +1 calm anti-doomscroll end card
            onPageChanged: (index) {
              setState(() => _currentPage = index);
              if (index < reels.length) {
                _pool?.focusIndex(index);
                _trackViewAndLike(reels[index]);
              } else {
                _pool?.pauseAll();
              }
            },
            itemBuilder: (context, index) {
              if (index == reels.length) {
                return ReelsEndCard(
                  isAr: isAr,
                  isEmptyCatalog: false,
                  onGoExercises: () => context.push(AppRoutes.exercises),
                  onOpenJournal: () => context.push(AppRoutes.journal),
                  onClose: () => Navigator.of(context).maybePop(),
                );
              }
              return _ReelPage(
                reel: reels[index],
                index: index,
                isActive: index == _currentPage,
                pool: _pool!,
                isAr: isAr,
              );
            },
          ),

          // Top frosted overlay bar
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  _GlassCircleIcon(
                    icon: Icons.arrow_back_ios_new_rounded,
                    onTap: () => Navigator.of(context).maybePop(),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    isAr ? 'سند ريلز' : 'Sanad Reels',
                    style: AppTypography.labelLarge.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const Spacer(),
                  if (_currentPage < reels.length && _pool != null)
                    ListenableBuilder(
                      listenable: _pool!,
                      builder: (_, _) => _GlassCircleIcon(
                        icon: _pool!.isMuted
                            ? Icons.volume_off_rounded
                            : Icons.volume_up_rounded,
                        onTap: () {
                          ref
                              .read(sanadSoundServiceProvider)
                              .play(SanadSoundCue.tap);
                          _pool!.toggleMute();
                        },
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

class _ReelPage extends ConsumerStatefulWidget {
  final ReelItem reel;
  final int index;
  final bool isActive;
  final ReelPlayerPool pool;
  final bool isAr;

  const _ReelPage({
    required this.reel,
    required this.index,
    required this.isActive,
    required this.pool,
    required this.isAr,
  });

  @override
  ConsumerState<_ReelPage> createState() => _ReelPageState();
}

class _ReelPageState extends ConsumerState<_ReelPage> {
  bool _captionExpanded = false;
  final GlobalKey<_YouTubeShortSurfaceState> _ytKey =
      GlobalKey<_YouTubeShortSurfaceState>();

  @override
  Widget build(BuildContext context) {
    final likedIds = ref.watch(likedReelsProvider);
    final isLiked = likedIds.contains(widget.reel.id);
    final caption = widget.reel.localizedCaption(context);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        if (widget.reel.isYouTubeShort) {
          _ytKey.currentState?.togglePlayPause();
        } else {
          widget.pool.togglePlayPause();
        }
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Media surface
          if (widget.reel.isYouTubeShort)
            ListenableBuilder(
              listenable: widget.pool,
              builder: (_, _) => _YouTubeShortSurface(
                key: _ytKey,
                reel: widget.reel,
                isAr: widget.isAr,
                isActive: widget.isActive,
                isMuted: widget.pool.isMuted,
              ),
            )
          else
            ListenableBuilder(
              listenable: widget.pool,
              builder: (_, _) {
                final controller = widget.pool.controllerAt(widget.index);
                final ready =
                    controller != null && widget.pool.isInitialized(widget.index);
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    if (ready)
                      FittedBox(
                        fit: BoxFit.cover,
                        child: SizedBox(
                          width: controller.value.size.width > 0
                              ? controller.value.size.width
                              : 1080,
                          height: controller.value.size.height > 0
                              ? controller.value.size.height
                              : 1920,
                          child: VideoPlayer(controller),
                        ),
                      )
                    else
                      _PosterBackdrop(reel: widget.reel),

                    if (ready && !controller.value.isPlaying)
                      Center(
                        child: Container(
                          width: 68,
                          height: 68,
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.42),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.6),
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
              },
            ),

          // Bottom gradient scrim
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0.0, 0.25, 0.65, 1.0],
                    colors: [
                      Colors.black.withValues(alpha: 0.45),
                      Colors.transparent,
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.82),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // Action rail (end side)
          PositionedDirectional(
            end: 14,
            bottom: 36,
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _ReelActionPill(
                    svgAsset: 'assets/icons/soft_glass/react_love.svg',
                    label: '${widget.reel.likesCount + (isLiked ? 1 : 0)}',
                    highlighted: isLiked,
                    onTap: () {
                      ref
                          .read(sanadSoundServiceProvider)
                          .play(SanadSoundCue.reaction);
                      ref
                          .read(likedReelsProvider.notifier)
                          .toggleLike(widget.reel.id);
                    },
                  ),
                  const SizedBox(height: 14),
                  _ReelActionPill(
                    icon: Icons.share_rounded,
                    label: widget.isAr ? 'مشاركة' : 'Share',
                    onTap: () {
                      ref
                          .read(sanadSoundServiceProvider)
                          .play(SanadSoundCue.tap);
                      SharePlus.instance.share(
                        ShareParams(
                          text:
                              '${widget.reel.localizedTitle(context)}\n${widget.reel.videoUrl}',
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),

          // Metadata & caption (start side)
          PositionedDirectional(
            start: 16,
            end: 82,
            bottom: 32,
            child: SafeArea(
              top: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      widget.reel.localizedCategory(context),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    widget.reel.localizedTitle(context),
                    style: AppTypography.headingSmall.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (caption.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    GestureDetector(
                      onTap: () =>
                          setState(() => _captionExpanded = !_captionExpanded),
                      child: Text(
                        caption,
                        maxLines: _captionExpanded ? 6 : 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.bodySmall.copyWith(
                          color: Colors.white.withValues(alpha: 0.9),
                          height: 1.45,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _YouTubeShortSurface extends StatefulWidget {
  final ReelItem reel;
  final bool isAr;
  final bool isActive;
  final bool isMuted;

  const _YouTubeShortSurface({
    super.key,
    required this.reel,
    required this.isAr,
    required this.isActive,
    required this.isMuted,
  });

  @override
  State<_YouTubeShortSurface> createState() => _YouTubeShortSurfaceState();
}

class _YouTubeShortSurfaceState extends State<_YouTubeShortSurface> {
  WebViewController? _webController;
  bool _isPaused = false;
  bool _isLoaded = false;

  @override
  void initState() {
    super.initState();
    if (widget.isActive) {
      _initWebView();
    }
  }

  @override
  void didUpdateWidget(covariant _YouTubeShortSurface oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !oldWidget.isActive) {
      if (_webController == null) {
        _initWebView();
      } else {
        _isPaused = false;
        _sendPlayerCommand('playVideo');
      }
    } else if (!widget.isActive && oldWidget.isActive) {
      _sendPlayerCommand('pauseVideo');
    }

    if (widget.isMuted != oldWidget.isMuted) {
      _sendPlayerCommand(widget.isMuted ? 'mute' : 'unMute');
    }
  }

  void _initWebView() {
    final id = widget.reel.youtubeVideoId;
    if (kIsWeb || id == null) return;
    try {
      final controller = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setBackgroundColor(const Color(0xFF071318))
        ..setNavigationDelegate(
          NavigationDelegate(
            onPageFinished: (_) {
              if (!mounted) return;
              setState(() => _isLoaded = true);
              if (widget.isMuted) {
                _sendPlayerCommand('mute');
              }
            },
          ),
        );

      final platform = controller.platform;
      if (platform is AndroidWebViewController) {
        platform.setMediaPlaybackRequiresUserGesture(false);
      }

      final muteParam = widget.isMuted ? 1 : 0;
      final html = '''
<!DOCTYPE html>
<html>
<head>
<meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no">
<style>
  html, body { margin:0; padding:0; width:100%; height:100%; background:#071318; overflow:hidden; }
  iframe { position:fixed; inset:0; width:100%; height:100%; border:0; }
</style>
</head>
<body>
  <iframe id="ytplayer"
    src="https://www.youtube.com/embed/$id?autoplay=1&playsinline=1&mute=$muteParam&loop=1&playlist=$id&controls=0&modestbranding=1&rel=0&iv_load_policy=3&enablejsapi=1"
    allow="autoplay; encrypted-media; picture-in-picture"
    allowfullscreen>
  </iframe>
</body>
</html>
''';
      controller.loadHtmlString(html, baseUrl: 'https://www.youtube.com');
      _webController = controller;
    } catch (_) {
      _webController = null;
    }
  }

  void _sendPlayerCommand(String func) {
    final ctrl = _webController;
    if (ctrl == null) return;
    ctrl
        .runJavaScript(
          'document.getElementById("ytplayer")?.contentWindow?.postMessage('
          '\'{"event":"command","func":"$func","args":""}\', "*");',
        )
        .catchError((_) {});
  }

  void togglePlayPause() {
    if (_webController == null) return;
    setState(() => _isPaused = !_isPaused);
    _sendPlayerCommand(_isPaused ? 'pauseVideo' : 'playVideo');
  }

  @override
  Widget build(BuildContext context) {
    if (_webController != null && widget.isActive) {
      return Stack(
        fit: StackFit.expand,
        children: [
          _PosterBackdrop(reel: widget.reel),
          // IgnorePointer lets Flutter's vertical PageView handle smooth
          // TikTok-style swipes without the WebView eating drag gestures.
          IgnorePointer(
            child: AnimatedOpacity(
              opacity: _isLoaded ? 1.0 : 0.0,
              duration: const Duration(milliseconds: 220),
              child: WebViewWidget(controller: _webController!),
            ),
          ),
          if (_isPaused)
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

    return Stack(
      fit: StackFit.expand,
      children: [
        _PosterBackdrop(reel: widget.reel),
        if (kIsWeb || _webController == null)
          Center(
            child: ElevatedButton.icon(
              onPressed: () {
                final uri = Uri.tryParse(widget.reel.videoUrl);
                if (uri != null) {
                  launchUrl(uri, mode: LaunchMode.externalApplication);
                }
              },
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
              label: Text(widget.isAr ? 'تشغيل المقطع' : 'Play Clip'),
            ),
          ),
      ],
    );
  }
}

class _PosterBackdrop extends StatelessWidget {
  final ReelItem reel;

  const _PosterBackdrop({required this.reel});

  @override
  Widget build(BuildContext context) {
    final thumb = reel.effectiveThumbnailUrl;
    if (thumb.isEmpty) {
      return const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF0C5A67), Color(0xFF071318)],
          ),
        ),
      );
    }
    return CachedNetworkImage(
      imageUrl: thumb,
      fit: BoxFit.cover,
      errorWidget: (_, _, _) => const ColoredBox(color: Color(0xFF071318)),
    );
  }
}

class _GlassCircleIcon extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _GlassCircleIcon({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.36),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
        ),
        child: Icon(icon, color: Colors.white, size: 20),
      ),
    );
  }
}

class _ReelActionPill extends StatelessWidget {
  final String? svgAsset;
  final IconData? icon;
  final String label;
  final bool highlighted;
  final VoidCallback onTap;

  const _ReelActionPill({
    this.svgAsset,
    this.icon,
    required this.label,
    this.highlighted = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: highlighted
                  ? const Color(0xFFE05D72).withValues(alpha: 0.28)
                  : Colors.black.withValues(alpha: 0.38),
              shape: BoxShape.circle,
              border: Border.all(
                color: highlighted
                    ? const Color(0xFFE05D72)
                    : Colors.white.withValues(alpha: 0.28),
              ),
            ),
            child: Center(
              child: svgAsset != null
                  ? SvgPicture.asset(svgAsset!, width: 24, height: 24)
                  : Icon(icon, color: Colors.white, size: 22),
            ),
          ),
          const SizedBox(height: 5),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// Calm anti-doomscroll reflection card shown after the final curated reel.
class ReelsEndCard extends StatelessWidget {
  final bool isAr;
  final bool isEmptyCatalog;
  final VoidCallback onGoExercises;
  final VoidCallback? onOpenJournal;
  final VoidCallback onClose;

  const ReelsEndCard({
    super.key,
    required this.isAr,
    required this.isEmptyCatalog,
    required this.onGoExercises,
    this.onOpenJournal,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = SoftGlassTokens.of(context);
    return SanadGlassBackground(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: GlassCard(
            padding: const EdgeInsets.all(24),
            borderRadius: 28,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    gradient: tokens.tealHeroGradient,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  padding: const EdgeInsets.all(14),
                  child: SvgPicture.asset(
                    'assets/icons/soft_glass/exercises.svg',
                    colorFilter: const ColorFilter.mode(
                      Colors.white,
                      BlendMode.srcIn,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  isEmptyCatalog
                      ? (isAr ? 'مقاطع سند قريباً' : 'Sanad Reels Coming Soon')
                      : (isAr
                            ? 'أنهيت مقاطع اليوم بهدوء'
                            : 'You watched today’s curated clips'),
                  textAlign: TextAlign.center,
                  style: AppTypography.headingMedium.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  isAr
                      ? 'خذ نفساً عميقاً وامنح ذهنك لحظة سكون، أو جرّب تمرين تنفس قصير.'
                      : 'Take a mindful breath and pause, or try a short guided breathing exercise.',
                  textAlign: TextAlign.center,
                  style: AppTypography.bodyMedium.copyWith(
                    color: AppColors.textMuted,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 22),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton.icon(
                    onPressed: onGoExercises,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    icon: const Icon(Icons.self_improvement_rounded),
                    label: Text(
                      isAr ? 'الانتقال إلى تمارين الاسترخاء' : 'Go to Exercises',
                    ),
                  ),
                ),
                if (onOpenJournal != null) ...[
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: OutlinedButton.icon(
                      onPressed: onOpenJournal,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: tokens.tealPrimary,
                        side: BorderSide(
                          color: tokens.tealPrimary.withValues(alpha: 0.45),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                      icon: const Icon(Icons.edit_note_rounded),
                      label: Text(
                        isAr ? 'تدوين فكرة في مذكرتي' : 'Reflect in My Journal',
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                TextButton(
                  onPressed: onClose,
                  child: Text(isAr ? 'العودة للرئيسية' : 'Back to Home'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
