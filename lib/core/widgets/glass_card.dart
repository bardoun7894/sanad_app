import 'dart:ui';
import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/soft_glass_tokens.dart';

/// Soft-Glass translucent surface card (Spec 012).
///
/// GPU budget rule: [enableBlur] defaults to `false` so scrolling list items
/// stay locked at 60fps via translucent tint + hairline specular border +
/// gentle ambient shadow. Set `enableBlur: true` ONLY on persistent chrome
/// (floating bottom dock, modals, top pill headers).
class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.width,
    this.height,
    this.padding,
    this.margin,
    this.onTap,
    this.hasGlow = false,
    this.gradient,
    this.useBorder = true,
    this.color,
    this.borderRadius,
    this.borderColor,
    this.borderWidth = 1.1,
    this.enableBlur = false,
    this.blurSigma,
  });

  final Widget child;
  final double? width;
  final double? height;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final VoidCallback? onTap;
  final bool hasGlow;
  final Gradient? gradient;
  final bool useBorder;
  final Color? color;
  final double? borderRadius;
  final Color? borderColor;
  final double borderWidth;
  final bool enableBlur;
  final double? blurSigma;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tokens = SoftGlassTokens.of(context);
    final radius = borderRadius ?? tokens.cardRadius;
    final effectiveSurface = color ?? tokens.glassSurface;
    final effectiveBorder = borderColor ?? tokens.glassBorder;

    Widget cardBody = Container(
      width: width,
      height: height,
      padding: padding ?? const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: gradient == null ? effectiveSurface : null,
        gradient: gradient,
        borderRadius: BorderRadius.circular(radius),
        border: useBorder
            ? Border.all(color: effectiveBorder, width: borderWidth)
            : null,
        boxShadow: [
          BoxShadow(
            color: tokens.glassShadow,
            blurRadius: isDark ? 18 : 20,
            offset: const Offset(0, 8),
          ),
          if (hasGlow)
            BoxShadow(
              color: AppColors.primary.withValues(alpha: isDark ? 0.24 : 0.16),
              blurRadius: 24,
              spreadRadius: -6,
              offset: const Offset(0, 6),
            ),
        ],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: child,
      ),
    );

    if (enableBlur) {
      final sigma = blurSigma ?? tokens.blurSigmaChrome;
      cardBody = ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
          child: cardBody,
        ),
      );
    }

    if (margin != null) {
      cardBody = Padding(padding: margin!, child: cardBody);
    }

    if (onTap != null) {
      return MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: cardBody,
        ),
      );
    }

    return cardBody;
  }
}
