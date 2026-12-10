import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/sanad_motion.dart';

/// One-shot entrance for Home cards: fade + upward glide + slight scale.
///
/// The delay is folded into the controller via an [Interval] so no Timer is
/// created (pending timers break widget tests). Honors reduced motion.
class HomeEntrance extends StatefulWidget {
  const HomeEntrance({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.duration = const Duration(milliseconds: 520),
  });

  final Widget child;
  final Duration delay;
  final Duration duration;

  @override
  State<HomeEntrance> createState() => _HomeEntranceState();
}

class _HomeEntranceState extends State<HomeEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _t;

  @override
  void initState() {
    super.initState();
    final total = widget.delay + widget.duration;
    _controller = AnimationController(vsync: this, duration: total);
    final start = total.inMicroseconds == 0
        ? 0.0
        : widget.delay.inMicroseconds / total.inMicroseconds;
    _t = CurvedAnimation(
      parent: _controller,
      curve: Interval(start, 1, curve: SanadMotion.calmOut),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller.isAnimating || _controller.isCompleted) return;
    if (SanadMotion.reduceMotion(context)) {
      _controller.value = 1;
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _t,
      child: widget.child,
      builder: (context, child) {
        final v = _t.value;
        return Opacity(
          opacity: v.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, 16 * (1 - v)),
            child: Transform.scale(scale: 0.98 + 0.02 * v, child: child),
          ),
        );
      },
    );
  }
}

/// Tactile press feedback: scales the card to 0.97 while a pointer is down.
///
/// Uses a [Listener] so it never competes with the child's own tap handler
/// in the gesture arena.
class HomePressScale extends StatefulWidget {
  const HomePressScale({super.key, required this.child, this.scale = 0.97});

  final Widget child;
  final double scale;

  @override
  State<HomePressScale> createState() => _HomePressScaleState();
}

class _HomePressScaleState extends State<HomePressScale> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final reduce = SanadMotion.reduceMotion(context);
    return Listener(
      onPointerDown: (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: AnimatedScale(
        scale: _down && !reduce ? widget.scale : 1,
        duration: SanadMotion.micro,
        curve: _down ? Curves.easeOut : SanadMotion.calmSpring,
        child: widget.child,
      ),
    );
  }
}

/// Progress bar that fills once from the reading-start edge (RTL aware).
class HomeAnimatedBar extends StatelessWidget {
  const HomeAnimatedBar({
    super.key,
    required this.value,
    required this.color,
    required this.trackColor,
    this.height = 6,
  });

  final double value;
  final Color color;
  final Color trackColor;
  final double height;

  @override
  Widget build(BuildContext context) {
    final reduce = SanadMotion.reduceMotion(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: Container(
        height: height,
        color: trackColor,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: value.clamp(0.0, 1.0)),
          duration: reduce ? Duration.zero : const Duration(milliseconds: 900),
          curve: SanadMotion.calmOut,
          builder: (context, v, _) => Align(
            alignment: AlignmentDirectional.centerStart,
            child: FractionallySizedBox(
              widthFactor: v,
              heightFactor: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(height),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One-shot "Ken Burns" settle: the image eases from 1.08x to 1.0x once.
class KenBurnsImage extends StatelessWidget {
  const KenBurnsImage({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (SanadMotion.reduceMotion(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 1.08, end: 1),
      duration: const Duration(milliseconds: 1400),
      curve: SanadMotion.calmOut,
      child: child,
      builder: (context, s, child) => Transform.scale(scale: s, child: child),
    );
  }
}

/// Directional CTA arrow that nudges forward once after the card lands.
class HomeArrowNudge extends StatelessWidget {
  const HomeArrowNudge({super.key, required this.color, this.size = 17});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final icon = Icon(Icons.arrow_forward_rounded, size: size, color: color);
    if (SanadMotion.reduceMotion(context)) return icon;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 1500),
      curve: const Interval(0.55, 1, curve: Curves.easeInOut),
      child: icon,
      builder: (context, t, child) {
        final dx = math.sin(t * math.pi) * 4 * (rtl ? -1 : 1);
        return Transform.translate(offset: Offset(dx, 0), child: child);
      },
    );
  }
}
