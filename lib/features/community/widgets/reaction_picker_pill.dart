import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/sanad_motion.dart';
import '../../../core/theme/soft_glass_tokens.dart';
import '../models/post.dart';

/// Renders a bespoke zero-emoji SVG reaction icon.
class ReactionSvgIcon extends StatelessWidget {
  final ReactionType type;
  final double size;

  const ReactionSvgIcon({
    super.key,
    required this.type,
    this.size = 20,
  });

  @override
  Widget build(BuildContext context) {
    return SvgPicture.asset(
      ReactionData.getAssetPath(type),
      width: size,
      height: size,
    );
  }
}

/// Facebook-style stacked top-3 bespoke SVG reaction summary bar.
class ReactionSummaryBar extends StatelessWidget {
  final Map<ReactionType, int> reactions;
  final int totalCount;

  const ReactionSummaryBar({
    super.key,
    required this.reactions,
    required this.totalCount,
  });

  @override
  Widget build(BuildContext context) {
    if (totalCount <= 0) return const SizedBox.shrink();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final sorted = reactions.entries.where((e) => e.value > 0).toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final topThree = sorted.take(3).map((e) => e.key).toList();
    if (topThree.isEmpty) return const SizedBox.shrink();

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 22.0 + (topThree.length - 1) * 14.0,
          height: 22,
          child: Stack(
            children: [
              for (int i = 0; i < topThree.length; i++)
                PositionedDirectional(
                  start: i * 14.0,
                  child: Container(
                    width: 22,
                    height: 22,
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isDark ? const Color(0xFF14242D) : Colors.white,
                      border: Border.all(
                        color: isDark ? const Color(0xFF1E3340) : Colors.white,
                        width: 1.4,
                      ),
                    ),
                    child: ReactionSvgIcon(type: topThree[i], size: 16),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 6),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 160),
          transitionBuilder: (child, animation) =>
              FadeTransition(opacity: animation, child: child),
          child: Text(
            '$totalCount',
            key: ValueKey<int>(totalCount),
            style: AppTypography.caption.copyWith(
              color: isDark ? Colors.white70 : const Color(0xFF4F6B75),
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

/// Floating frosted pill displaying all 6 zero-emoji reactions with calm spring pop-in.
class ReactionPickerPill extends StatefulWidget {
  final Set<ReactionType> userReactions;
  final ValueChanged<ReactionType> onSelect;
  final bool isArabic;

  const ReactionPickerPill({
    super.key,
    required this.userReactions,
    required this.onSelect,
    required this.isArabic,
  });

  @override
  State<ReactionPickerPill> createState() => _ReactionPickerPillState();
}

class _ReactionPickerPillState extends State<ReactionPickerPill>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: SanadMotion.standard,
    )..forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = SoftGlassTokens.of(context);
    final reduce = SanadMotion.reduceMotion(context);

    final pill = ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: BackdropFilter(
        filter: ImageFilter.blur(
          sigmaX: tokens.blurSigmaChrome,
          sigmaY: tokens.blurSigmaChrome,
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: tokens.glassSurfaceElevated,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: tokens.glassBorder, width: 1.2),
            boxShadow: [
              BoxShadow(
                color: tokens.glassShadow,
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: ReactionType.values.asMap().entries.map((entry) {
              final idx = entry.key;
              final type = entry.value;
              final isSelected = widget.userReactions.contains(type);
              final label = ReactionData.getLabel(
                type,
                isArabic: widget.isArabic,
              );

              final button = Tooltip(
                message: label,
                child: InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: () => widget.onSelect(type),
                  child: AnimatedContainer(
                    duration: SanadMotion.micro,
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isSelected
                          ? ReactionData.getColor(type).withValues(alpha: 0.16)
                          : Colors.transparent,
                    ),
                    child: ReactionSvgIcon(
                      type: type,
                      size: isSelected ? 28 : 25,
                    ),
                  ),
                ),
              );

              if (reduce) return button;
              final start = (idx * 0.08).clamp(0.0, 0.5);
              final anim = CurvedAnimation(
                parent: _controller,
                curve: Interval(start, 1.0, curve: SanadMotion.calmSpring),
              );
              return ScaleTransition(scale: anim, child: button);
            }).toList(),
          ),
        ),
      ),
    );

    if (reduce) return pill;
    return FadeTransition(opacity: _controller, child: pill);
  }
}
