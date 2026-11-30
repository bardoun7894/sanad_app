import 'dart:ui';
import 'package:flutter/material.dart';
import '../theme/sanad_motion.dart';
import '../theme/soft_glass_tokens.dart';

/// M3: Frosted Soft-Glass segmented pill switcher with smooth spring glide
/// and RTL directionality awareness (Spec 009 Community & Spec 012).
class SanadSegmentedPill extends StatelessWidget {
  const SanadSegmentedPill({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onChanged,
    this.leadingIcons,
    this.height = 46,
    this.enableBlur = true,
  }) : assert(labels.length >= 2);

  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onChanged;
  final List<IconData>? leadingIcons;
  final double height;
  final bool enableBlur;

  @override
  Widget build(BuildContext context) {
    final tokens = SoftGlassTokens.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final reduce = SanadMotion.reduceMotion(context);
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final count = labels.length;
    final clampedIndex = selectedIndex.clamp(0, count - 1);

    // Alignment from -1.0 (start) to +1.0 (end), flipped properly for RTL.
    final step = count > 1 ? 2.0 / (count - 1) : 0.0;
    final logicalX = -1.0 + clampedIndex * step;
    final alignX = isRtl ? -logicalX : logicalX;

    Widget pill = Container(
      height: height,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: tokens.glassSurface,
        borderRadius: BorderRadius.circular(tokens.pillRadius),
        border: Border.all(color: tokens.glassBorder, width: 1.1),
        boxShadow: [
          BoxShadow(
            color: tokens.glassShadow,
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final thumbWidth = constraints.maxWidth / count;
          return Stack(
            children: [
              AnimatedAlign(
                alignment: Alignment(alignX, 0),
                duration: reduce ? Duration.zero : SanadMotion.standard,
                curve: SanadMotion.calmSpring,
                child: Container(
                  width: thumbWidth,
                  height: double.infinity,
                  decoration: BoxDecoration(
                    gradient: tokens.tealHeroGradient,
                    borderRadius: BorderRadius.circular(tokens.pillRadius),
                    boxShadow: [
                      BoxShadow(
                        color: tokens.tealPrimary.withValues(alpha: 0.28),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                ),
              ),
              Row(
                children: List.generate(count, (i) {
                  final active = i == clampedIndex;
                  final textColor = active
                      ? Colors.white
                      : (isDark ? Colors.white70 : const Color(0xFF33505B));
                  return Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        if (i != clampedIndex) onChanged(i);
                      },
                      child: Center(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (leadingIcons != null &&
                                i < leadingIcons!.length) ...[
                              Icon(
                                leadingIcons![i],
                                size: 16,
                                color: textColor,
                              ),
                              const SizedBox(width: 6),
                            ],
                            Flexible(
                              child: Text(
                                labels[i],
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: active
                                      ? FontWeight.w700
                                      : FontWeight.w600,
                                  color: textColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ],
          );
        },
      ),
    );

    if (enableBlur) {
      pill = ClipRRect(
        borderRadius: BorderRadius.circular(tokens.pillRadius),
        child: BackdropFilter(
          filter: ImageFilter.blur(
            sigmaX: tokens.blurSigmaChrome,
            sigmaY: tokens.blurSigmaChrome,
          ),
          child: pill,
        ),
      );
    }

    return pill;
  }
}
