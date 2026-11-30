import 'dart:ui';
import 'package:flutter/material.dart';
import 'soft_glass_tokens.dart';

/// Shared Calm Motion curves and durations (Spec 012 / SOUND-AND-MOTION.md).
class SanadMotion {
  SanadMotion._();

  /// Smooth deceleration without mechanical abruptness.
  static const Curve calmOut = Cubic(0.22, 1.0, 0.36, 1.0);

  /// Gentle overshoot spring for pill glides, badge pop-ins, and checkmarks.
  static const Curve calmSpring = Cubic(0.34, 1.32, 0.64, 1.0);

  /// Tactile micro-press duration.
  static const Duration micro = Duration(milliseconds: 140);

  /// Standard glass transition (pill glide, chip toggle, tab swap).
  static const Duration standard = Duration(milliseconds: 280);

  /// Expressive transition (card entrance, celebration modal, badge ring).
  static const Duration expressive = Duration(milliseconds: 460);

  /// Slow breathing ambient aura cycle.
  static const Duration ambientCycle = Duration(seconds: 12);

  /// True when the OS prefers reduced motion.
  static bool reduceMotion(BuildContext context) {
    final mq = MediaQuery.maybeOf(context);
    return (mq?.disableAnimations ?? false) ||
        (mq?.accessibleNavigation ?? false);
  }
}

/// M2: Calm staggered entrance (12px upward glide + opacity fade).
/// Honors `MediaQuery.disableAnimations`.
class SanadStaggeredEntrance extends StatefulWidget {
  const SanadStaggeredEntrance({
    super.key,
    required this.child,
    this.index = 0,
    this.stepDelay = const Duration(milliseconds: 55),
    this.duration = SanadMotion.expressive,
  });

  final Widget child;
  final int index;
  final Duration stepDelay;
  final Duration duration;

  @override
  State<SanadStaggeredEntrance> createState() => _SanadStaggeredEntranceState();
}

class _SanadStaggeredEntranceState extends State<SanadStaggeredEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<Offset> _slide;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
    _opacity = CurvedAnimation(parent: _controller, curve: SanadMotion.calmOut);
    _slide = Tween<Offset>(
      begin: const Offset(0, 0.06),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: SanadMotion.calmOut));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (SanadMotion.reduceMotion(context)) {
      _controller.value = 1.0;
      return;
    }
    final clampedIndex = widget.index.clamp(0, 8);
    final delay = widget.stepDelay * clampedIndex;
    if (delay == Duration.zero) {
      _controller.forward();
    } else {
      Future<void>.delayed(delay, () {
        if (mounted) _controller.forward();
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (SanadMotion.reduceMotion(context)) return widget.child;
    return FadeTransition(
      opacity: _opacity,
      child: SlideTransition(position: _slide, child: widget.child),
    );
  }
}

/// M6: Subtle diagonal specular glass sheen sweep for metallic badges & active cards.
/// Automatically static when reduced motion is enabled.
class SanadSpecularSheen extends StatefulWidget {
  const SanadSpecularSheen({
    super.key,
    required this.child,
    this.enabled = true,
    this.period = const Duration(seconds: 5),
    this.borderRadius = BorderRadius.zero,
  });

  final Widget child;
  final bool enabled;
  final Duration period;
  final BorderRadius borderRadius;

  @override
  State<SanadSpecularSheen> createState() => _SanadSpecularSheenState();
}

class _SanadSpecularSheenState extends State<SanadSpecularSheen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.period);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncLoop();
  }

  @override
  void didUpdateWidget(covariant SanadSpecularSheen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.enabled != widget.enabled) _syncLoop();
  }

  void _syncLoop() {
    final shouldAnimate = widget.enabled && !SanadMotion.reduceMotion(context);
    if (shouldAnimate && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!shouldAnimate && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled || SanadMotion.reduceMotion(context)) {
      return widget.child;
    }
    return ClipRRect(
      borderRadius: widget.borderRadius,
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          widget.child,
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _controller,
                builder: (_, __) {
                  // Sweep only during first 24% of cycle, calm stillness otherwise.
                  final t = _controller.value;
                  if (t > 0.24) return const SizedBox.shrink();
                  final progress = (t / 0.24) * 2.4 - 1.2;
                  return DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment(progress - 0.5, -1.0),
                        end: Alignment(progress + 0.5, 1.0),
                        colors: const [
                          Color(0x00FFFFFF),
                          Color(0x40FFFFFF),
                          Color(0x00FFFFFF),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// M8: Calm spring-drawn vector checkmark for challenge completions.
class SanadAnimatedCheckmark extends StatelessWidget {
  const SanadAnimatedCheckmark({
    super.key,
    required this.completed,
    this.size = 24,
    this.color = const Color(0xFF1594AC),
  });

  final bool completed;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final reduce = SanadMotion.reduceMotion(context);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: completed ? 1.0 : 0.0),
      duration: reduce ? Duration.zero : SanadMotion.expressive,
      curve: SanadMotion.calmSpring,
      builder: (_, value, __) {
        return Transform.scale(
          scale: 0.75 + 0.25 * value,
          child: CustomPaint(
            size: Size.square(size),
            painter: _CheckmarkPainter(progress: value, color: color),
          ),
        );
      },
    );
  }
}

class _CheckmarkPainter extends CustomPainter {
  _CheckmarkPainter({required this.progress, required this.color});

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = progress.clamp(0.0, 1.0);
    final circlePaint = Paint()
      ..color = color.withValues(alpha: 0.14 + 0.86 * p)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(
      Offset(size.width / 2, size.height / 2),
      size.width / 2,
      circlePaint,
    );

    if (p <= 0.05) return;
    final path = Path()
      ..moveTo(size.width * 0.28, size.height * 0.52)
      ..lineTo(size.width * 0.44, size.height * 0.68)
      ..lineTo(size.width * 0.74, size.height * 0.35);

    final metric = path.computeMetrics().first;
    final extract = metric.extractPath(0, metric.length * p);
    final stroke = Paint()
      ..color = Colors.white
      ..strokeWidth = size.width * 0.11
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    canvas.drawPath(extract, stroke);
  }

  @override
  bool shouldRepaint(covariant _CheckmarkPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}

/// M10: Soft-Glass frosted modal route helper (used for celebrations & badge details).
Future<T?> showSanadGlassModal<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
}) {
  final tokens = SoftGlassTokens.of(context);
  final reduce = SanadMotion.reduceMotion(context);
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: const Color(0x520C1E26),
    transitionDuration: reduce ? Duration.zero : SanadMotion.expressive,
    pageBuilder: (ctx, _, __) => SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(28),
            child: BackdropFilter(
              filter: ImageFilter.blur(
                sigmaX: tokens.blurSigmaModal,
                sigmaY: tokens.blurSigmaModal,
              ),
              child: Material(
                color: tokens.glassSurfaceElevated,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(28),
                  side: BorderSide(color: tokens.glassBorder, width: 1.2),
                ),
                child: builder(ctx),
              ),
            ),
          ),
        ),
      ),
    ),
    transitionBuilder: (ctx, animation, _, child) {
      if (reduce) return child;
      final curved = CurvedAnimation(
        parent: animation,
        curve: SanadMotion.calmSpring,
        reverseCurve: Curves.easeOut,
      );
      return FadeTransition(
        opacity: animation,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.92, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
  );
}
