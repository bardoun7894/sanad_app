import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/sanad_motion.dart';
import '../theme/soft_glass_tokens.dart';

/// M1: Atmospheric Soft-Glass mesh backdrop with subtle breathing motion.
///
/// Renders zero `BackdropFilter`s (pure radial gradients in a `RepaintBoundary`)
/// so scrolling screens above it stay locked at 60fps. Automatically static when
/// `MediaQuery.disableAnimations` is true.
class SanadGlassBackground extends StatefulWidget {
  const SanadGlassBackground({
    super.key,
    required this.child,
    this.animate = true,
  });

  final Widget child;
  final bool animate;

  @override
  State<SanadGlassBackground> createState() => _SanadGlassBackgroundState();
}

class _SanadGlassBackgroundState extends State<SanadGlassBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: SanadMotion.ambientCycle,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant SanadGlassBackground oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animate != widget.animate) _syncAnimation();
  }

  void _syncAnimation() {
    final shouldRun = widget.animate && !SanadMotion.reduceMotion(context);
    if (shouldRun && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!shouldRun && _controller.isAnimating) {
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
    final tokens = SoftGlassTokens.of(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: AnimatedBuilder(
            animation: _controller,
            builder: (_, __) {
              final angle = _controller.value * 2 * math.pi;
              final driftX = math.sin(angle) * 0.08;
              final driftY = math.cos(angle) * 0.06;
              return DecoratedBox(
                decoration: BoxDecoration(color: tokens.canvasBase),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    _AuraOrb(
                      alignment: Alignment(-0.75 + driftX, -0.85 + driftY),
                      color: tokens.auraSky,
                      radius: 1.05,
                    ),
                    _AuraOrb(
                      alignment: Alignment(0.85 - driftX, -0.25 - driftY),
                      color: tokens.auraTeal,
                      radius: 0.95,
                    ),
                    _AuraOrb(
                      alignment: Alignment(-0.55 - driftY, 0.55 + driftX),
                      color: tokens.auraBlush,
                      radius: 0.9,
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        widget.child,
      ],
    );
  }
}

class _AuraOrb extends StatelessWidget {
  const _AuraOrb({
    required this.alignment,
    required this.color,
    required this.radius,
  });

  final Alignment alignment;
  final Color color;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: alignment,
          radius: radius,
          colors: [color, color.withValues(alpha: 0.0)],
          stops: const [0.0, 1.0],
        ),
      ),
    );
  }
}
