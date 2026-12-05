import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../../core/theme/sanad_motion.dart';

const String _kGoldCoinSvg = 'assets/icons/soft_glass/sanad_gold_coin.svg';

/// Incremented each time a flying gold coin lands inside the header wallet icon,
/// triggering the wallet's bounce, golden shockwave ring, and floating "+1".
final walletCoinLandSignalProvider = StateProvider<int>((ref) => 0);

/// Launches a burst of spinning 3D Sanad Gold Coins flying along a graceful arc
/// from [sourceKey] (e.g., DailyChallengeCard) into [targetKey] (header Wallet).
///
/// Resolves when the last coin lands inside the wallet icon. Gracefully no-ops
/// (calling [onLand] immediately) when either widget is off-screen or reduced
/// motion is enabled.
Future<void> launchFlyingGoldCoin({
  required BuildContext context,
  required GlobalKey? sourceKey,
  required GlobalKey? targetKey,
  int coinCount = 3,
  VoidCallback? onLand,
}) async {
  if (!context.mounted) return;

  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null || SanadMotion.reduceMotion(context)) {
    onLand?.call();
    return;
  }

  final targetCenter = _centerOf(targetKey);
  if (targetCenter == null) {
    onLand?.call();
    return;
  }

  final screenSize = MediaQuery.sizeOf(context);
  final sourceCenter =
      _centerOf(sourceKey) ??
      Offset(screenSize.width * 0.5, screenSize.height * 0.56);

  final completer = Completer<void>();
  late OverlayEntry entry;

  entry = OverlayEntry(
    builder: (overlayContext) => _FlyingCoinBurstLayer(
      start: sourceCenter,
      end: targetCenter,
      coinCount: coinCount.clamp(1, 5),
      onFirstImpact: () {
        HapticFeedback.mediumImpact();
        onLand?.call();
      },
      onFinished: () {
        if (entry.mounted) {
          entry.remove();
        }
        if (!completer.isCompleted) {
          completer.complete();
        }
      },
    ),
  );

  overlay.insert(entry);
  await completer.future;
}

Offset? _centerOf(GlobalKey? key) {
  final renderObject = key?.currentContext?.findRenderObject();
  if (renderObject is! RenderBox || !renderObject.hasSize) return null;
  final topLeft = renderObject.localToGlobal(Offset.zero);
  if (topLeft.dx.isNaN || topLeft.dy.isNaN) return null;
  final center = topLeft + renderObject.size.center(Offset.zero);
  if (center.dy < -40) return null;
  return center;
}

class _FlyingCoinBurstLayer extends StatefulWidget {
  final Offset start;
  final Offset end;
  final int coinCount;
  final VoidCallback onFirstImpact;
  final VoidCallback onFinished;

  const _FlyingCoinBurstLayer({
    required this.start,
    required this.end,
    required this.coinCount,
    required this.onFirstImpact,
    required this.onFinished,
  });

  @override
  State<_FlyingCoinBurstLayer> createState() => _FlyingCoinBurstLayerState();
}

class _FlyingCoinBurstLayerState extends State<_FlyingCoinBurstLayer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _impactFired = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1050),
    );
    _controller.addListener(_checkImpact);
    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        widget.onFinished();
      }
    });
    _controller.forward();
  }

  void _checkImpact() {
    // First (hero) coin lands at t = 0.78
    if (!_impactFired && _controller.value >= 0.76) {
      _impactFired = true;
      widget.onFirstImpact();
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_checkImpact);
    _controller.dispose();
    super.dispose();
  }

  Offset _quadraticBezier(Offset p0, Offset p1, Offset p2, double t) {
    final inv = 1.0 - t;
    return Offset(
      inv * inv * p0.dx + 2 * inv * t * p1.dx + t * t * p2.dx,
      inv * inv * p0.dy + 2 * inv * t * p1.dy + t * t * p2.dy,
    );
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final master = _controller.value;
          final dx = widget.end.dx - widget.start.dx;
          final midX = (widget.start.dx + widget.end.dx) * 0.5;
          final apexY = math.min(widget.start.dy, widget.end.dy) - 90.0;

          final children = <Widget>[];

          // Impact starburst ring at target wallet when coin lands
          if (master >= 0.74) {
            final burstT = ((master - 0.74) / 0.26).clamp(0.0, 1.0);
            final ringSize = 26.0 + Curves.easeOutCubic.transform(burstT) * 52.0;
            final ringOpacity = (1.0 - burstT).clamp(0.0, 1.0);
            children.add(
              Positioned(
                left: widget.end.dx - ringSize / 2,
                top: widget.end.dy - ringSize / 2,
                child: Opacity(
                  opacity: ringOpacity * 0.85,
                  child: Container(
                    width: ringSize,
                    height: ringSize,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: const Color(0xFFFACC15),
                        width: 2.6 * (1.0 - burstT * 0.6),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFFF59E0B).withValues(alpha: 0.45),
                          blurRadius: 14,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }

          // Render coins from back (trailing) to front (hero coin)
          for (var i = widget.coinCount - 1; i >= 0; i--) {
            final delay = i * 0.085;
            final duration = 0.76;
            final rawT = ((master - delay) / duration).clamp(0.0, 1.0);
            if (rawT <= 0.0 || rawT >= 1.0) continue;

            final curvedT = Curves.easeInOutCubic.transform(rawT);
            // Slightly fan the control point so coins arc gracefully like a ribbon
            final fanOffset = (i - (widget.coinCount - 1) / 2) * 34.0;
            final control = Offset(
              midX + (dx >= 0 ? -36.0 : 36.0) + fanOffset,
              apexY - i * 14.0,
            );
            final pos = _quadraticBezier(
              widget.start,
              control,
              widget.end,
              curvedT,
            );

            // Trailing golden stardust dots behind each coin
            for (var s = 1; s <= 3; s++) {
              final trailT = (curvedT - s * 0.055).clamp(0.0, 1.0);
              final trailPos = _quadraticBezier(
                widget.start,
                control,
                widget.end,
                trailT,
              );
              final dotSize = (7.5 - s * 1.6).clamp(2.5, 8.0);
              final dotAlpha = ((1.0 - s * 0.28) * math.sin(rawT * math.pi))
                  .clamp(0.0, 0.8);
              children.add(
                Positioned(
                  left: trailPos.dx - dotSize / 2,
                  top: trailPos.dy - dotSize / 2,
                  child: Opacity(
                    opacity: dotAlpha,
                    child: Container(
                      width: dotSize,
                      height: dotSize,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: s == 1
                            ? const Color(0xFFFFF7B2)
                            : const Color(0xFFFBBF24),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(
                              0xFFF59E0B,
                            ).withValues(alpha: 0.55),
                            blurRadius: 6,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }

            // Coin scale: pops up at launch, swells mid-arc, shrinks into wallet slot
            final baseSize = i == 0 ? 40.0 : 30.0;
            final scale = rawT < 0.2
                ? 0.5 + 0.75 * Curves.easeOutBack.transform(rawT / 0.2)
                : rawT < 0.78
                ? 1.25 - 0.20 * ((rawT - 0.2) / 0.58)
                : 1.05 - 0.65 * ((rawT - 0.78) / 0.22);

            final opacity = rawT > 0.90
                ? ((1.0 - rawT) / 0.10).clamp(0.0, 1.0)
                : 1.0;

            // 3D Y-axis metallic coin spin
            final spinAngle = rawT * math.pi * 5.0 + i * 0.9;
            final transform = Matrix4.identity()
              ..setEntry(3, 2, 0.002)
              ..rotateY(spinAngle);

            children.add(
              Positioned(
                left: pos.dx - baseSize / 2,
                top: pos.dy - baseSize / 2,
                child: Opacity(
                  opacity: opacity,
                  child: Transform.scale(
                    scale: scale,
                    child: Transform(
                      alignment: Alignment.center,
                      transform: transform,
                      child: Container(
                        width: baseSize,
                        height: baseSize,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: const Color(
                                0xFFF59E0B,
                              ).withValues(alpha: 0.45),
                              blurRadius: 12,
                              spreadRadius: 1,
                            ),
                          ],
                        ),
                        child: SvgPicture.asset(
                          _kGoldCoinSvg,
                          width: baseSize,
                          height: baseSize,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          }

          return Stack(clipBehavior: Clip.none, children: children);
        },
      ),
    );
  }
}
