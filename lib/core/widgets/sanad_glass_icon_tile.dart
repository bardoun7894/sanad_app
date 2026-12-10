import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../theme/sanad_motion.dart';
import '../theme/soft_glass_tokens.dart';

/// Soft-Glass pastel icon squircle + bespoke zero-emoji duotone SVG tile
/// used across More Services, More Content, and Therapist Selection (Spec 012).
class SanadGlassIconTile extends StatefulWidget {
  const SanadGlassIconTile({
    super.key,
    required this.svgAsset,
    required this.label,
    required this.onTap,
    this.subtitle,
    this.tintColor,
    this.iconSize = 28,
    this.squircleSize = 52,
    this.horizontal = false,
    this.selected = false,
    this.trailing,
  });

  final String svgAsset;
  final String label;
  final String? subtitle;
  final VoidCallback onTap;
  final Color? tintColor;
  final double iconSize;
  final double squircleSize;
  final bool horizontal;
  final bool selected;
  final Widget? trailing;

  @override
  State<SanadGlassIconTile> createState() => _SanadGlassIconTileState();
}

class _SanadGlassIconTileState extends State<SanadGlassIconTile> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final tokens = SoftGlassTokens.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tint = widget.tintColor ?? tokens.tealPrimary;
    final reduce = SanadMotion.reduceMotion(context);

    final squircle = Container(
      width: widget.squircleSize,
      height: widget.squircleSize,
      decoration: BoxDecoration(
        color: tint.withValues(alpha: isDark ? 0.22 : 0.12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: tint.withValues(alpha: isDark ? 0.35 : 0.22),
          width: 1,
        ),
      ),
      alignment: Alignment.center,
      child: SvgPicture.asset(
        widget.svgAsset,
        width: widget.iconSize,
        height: widget.iconSize,
      ),
    );

    final textColor = isDark ? Colors.white : const Color(0xFF0E2A33);
    final subColor = isDark ? Colors.white70 : const Color(0xFF536E77);

    final inner = widget.horizontal
        ? Row(
            children: [
              squircle,
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      widget.label,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: textColor,
                        height: 1.25,
                      ),
                    ),
                    if (widget.subtitle != null &&
                        widget.subtitle!.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        widget.subtitle!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: subColor,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (widget.trailing != null) ...[
                const SizedBox(width: 8),
                widget.trailing!,
              ],
            ],
          )
        : Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              squircle,
              const SizedBox(height: 10),
              Text(
                widget.label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: textColor,
                  height: 1.25,
                ),
              ),
            ],
          );

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapCancel: () => setState(() => _pressed = false),
      onTapUp: (_) {
        setState(() => _pressed = false);
        widget.onTap();
      },
      child: AnimatedScale(
        scale: (_pressed && !reduce) ? 0.97 : 1.0,
        duration: reduce ? Duration.zero : SanadMotion.micro,
        curve: SanadMotion.calmOut,
        child: AnimatedContainer(
          duration: reduce ? Duration.zero : SanadMotion.standard,
          curve: SanadMotion.calmOut,
          padding: EdgeInsets.symmetric(
            horizontal: widget.horizontal ? 16 : 10,
            vertical: widget.horizontal ? 14 : 14,
          ),
          decoration: BoxDecoration(
            color: widget.selected
                ? tokens.tealPrimary.withValues(alpha: isDark ? 0.22 : 0.11)
                : tokens.glassSurface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: widget.selected ? tokens.tealPrimary : tokens.glassBorder,
              width: widget.selected ? 2.0 : 1.1,
            ),
            boxShadow: [
              BoxShadow(
                color: tokens.glassShadow,
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: inner,
        ),
      ),
    );
  }
}
