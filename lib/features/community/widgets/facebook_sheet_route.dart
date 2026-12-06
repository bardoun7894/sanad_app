import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

typedef DragSheetChildBuilder = Widget Function(
  BuildContext context,
  ValueChanged<double> onDragDelta,
  ValueChanged<double> onDragEnd,
);

/// Facebook-style modal sheet [PopupRoute] featuring:
/// - Smooth cubic slide-up / slide-down without inner widget rebuilds
/// - Drag-coupled gradual dim backdrop (fades 1:1 with downward drag)
/// - Spring-like snap-back on small drags and velocity-aware flick dismissal
class FacebookDragSheetRoute extends PopupRoute<void> {
  final DragSheetChildBuilder builder;
  final double heightFraction;

  FacebookDragSheetRoute({
    required this.builder,
    this.heightFraction = 0.88,
  });

  @override
  Color? get barrierColor => null;

  @override
  bool get barrierDismissible => false;

  @override
  String? get barrierLabel => null;

  @override
  Duration get transitionDuration => const Duration(milliseconds: 320);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 240);

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    return _FacebookDragSheetHost(
      routeAnimation: animation,
      heightFraction: heightFraction,
      builder: builder,
    );
  }
}

class _FacebookDragSheetHost extends StatefulWidget {
  final Animation<double> routeAnimation;
  final double heightFraction;
  final DragSheetChildBuilder builder;

  const _FacebookDragSheetHost({
    required this.routeAnimation,
    required this.heightFraction,
    required this.builder,
  });

  @override
  State<_FacebookDragSheetHost> createState() => _FacebookDragSheetHostState();
}

class _FacebookDragSheetHostState extends State<_FacebookDragSheetHost>
    with SingleTickerProviderStateMixin {
  final ValueNotifier<double> _dragOffset = ValueNotifier<double>(0.0);
  late final AnimationController _snapController;
  Animation<double>? _snapAnimation;
  double _releaseDragOffset = 0.0;
  bool _poppingFromDrag = false;
  double _lastSheetHeight = 600.0;

  @override
  void initState() {
    super.initState();
    _snapController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    )..addListener(() {
        final anim = _snapAnimation;
        if (anim != null) {
          _dragOffset.value = anim.value;
        }
      });
  }

  @override
  void dispose() {
    _snapController.dispose();
    _dragOffset.dispose();
    super.dispose();
  }

  void _handleDragDelta(double dy) {
    if (_poppingFromDrag) return;
    if (_snapController.isAnimating) {
      _snapController.stop();
    }
    final next = (_dragOffset.value + dy).clamp(0.0, _lastSheetHeight);
    if (next != _dragOffset.value) {
      _dragOffset.value = next;
    }
  }

  void _handleDragEnd(double velocityY) {
    if (_poppingFromDrag) return;
    final current = _dragOffset.value;
    if (current <= 0.0) return;

    final shouldDismiss =
        current > _lastSheetHeight * 0.22 || velocityY > 420.0;
    if (shouldDismiss) {
      _poppingFromDrag = true;
      _releaseDragOffset = current;
      HapticFeedback.selectionClick();
      Navigator.of(context).pop();
      return;
    }

    _snapAnimation = Tween<double>(begin: current, end: 0.0).animate(
      CurvedAnimation(
        parent: _snapController,
        curve: Curves.easeOutCubic,
      ),
    );
    _snapController
      ..reset()
      ..forward();
  }

  void _dismissViaTap() {
    if (_poppingFromDrag) return;
    FocusScope.of(context).unfocus();
    Navigator.of(context).pop();
  }

  double _routeProgress() {
    final isReversing =
        widget.routeAnimation.status == AnimationStatus.reverse;
    final curve = isReversing ? Curves.easeInCubic : Curves.easeOutCubic;
    return curve.transform(widget.routeAnimation.value.clamp(0.0, 1.0));
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final availableHeight = media.size.height - media.padding.top;
    final sheetHeight = (availableHeight * widget.heightFraction).clamp(
      320.0,
      availableHeight,
    );
    _lastSheetHeight = sheetHeight;

    final sheetChild = SizedBox(
      height: sheetHeight,
      width: double.infinity,
      child: widget.builder(context, _handleDragDelta, _handleDragEnd),
    );

    final listenable = Listenable.merge([widget.routeAnimation, _dragOffset]);

    return Material(
      type: MaterialType.transparency,
      child: Stack(
        children: [
          Positioned.fill(
            child: AnimatedBuilder(
              animation: listenable,
              builder: (context, _) {
                final progress = _routeProgress();
                final dragRatio = _poppingFromDrag
                    ? (_releaseDragOffset / sheetHeight).clamp(0.0, 1.0)
                    : (_dragOffset.value / sheetHeight).clamp(0.0, 1.0);
                final alpha = (0.48 * progress * (1.0 - dragRatio))
                    .clamp(0.0, 0.48);
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _dismissViaTap,
                  child: ColoredBox(
                    color: Colors.black.withValues(alpha: alpha),
                  ),
                );
              },
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: AnimatedBuilder(
              animation: listenable,
              builder: (context, child) {
                final progress = _routeProgress();
                final double translateY;
                if (_poppingFromDrag) {
                  translateY =
                      _releaseDragOffset +
                      (1.0 - progress) * (sheetHeight - _releaseDragOffset);
                } else {
                  translateY = (1.0 - progress) * sheetHeight +
                      _dragOffset.value;
                }
                return Transform.translate(
                  offset: Offset(0, translateY),
                  child: child,
                );
              },
              child: sheetChild,
            ),
          ),
        ],
      ),
    );
  }
}
