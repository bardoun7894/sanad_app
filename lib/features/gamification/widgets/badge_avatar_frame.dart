import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../../core/theme/sanad_motion.dart';
import '../models/monthly_gamification_models.dart';

/// Soft-Glass metallic avatar ring with optional specular sheen and bespoke
/// vector badge clasp (zero emojis).
class BadgeAvatarFrame extends StatelessWidget {
  final Widget child;
  final MonthlyBadgeTier tier;
  final double size;
  final bool showClasp;
  final bool enableSheen;

  const BadgeAvatarFrame({
    super.key,
    required this.child,
    required this.tier,
    this.size = 64,
    this.showClasp = true,
    this.enableSheen = true,
  });

  @override
  Widget build(BuildContext context) {
    if (tier == MonthlyBadgeTier.none) {
      return SizedBox(width: size, height: size, child: child);
    }

    final ringThickness = size >= 60 ? 3.5 : 2.5;
    final outerSize = size + (ringThickness * 2) + 4;
    final claspSize = (size * 0.36).clamp(18.0, 28.0);
    final colors = tier.ringGradient;

    Widget framed = Container(
      width: outerSize,
      height: outerSize,
      padding: EdgeInsets.all(ringThickness),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: SweepGradient(
          colors: [...colors, colors.first],
        ),
        boxShadow: [
          BoxShadow(
            color: tier.accentColor.withValues(alpha: 0.34),
            blurRadius: size >= 60 ? 14 : 8,
            spreadRadius: 1,
          ),
        ],
      ),
      child: Container(
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Theme.of(context).brightness == Brightness.dark
              ? const Color(0xFF102029)
              : Colors.white.withValues(alpha: 0.92),
        ),
        child: ClipOval(
          child: SizedBox(width: size, height: size, child: child),
        ),
      ),
    );

    if (enableSheen && tier == MonthlyBadgeTier.gold) {
      framed = SanadSpecularSheen(
        enabled: true,
        period: const Duration(milliseconds: 4500),
        borderRadius: BorderRadius.circular(outerSize / 2),
        child: framed,
      );
    }

    if (!showClasp) return framed;

    return SizedBox(
      width: outerSize,
      height: outerSize,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          framed,
          PositionedDirectional(
            bottom: -2,
            end: -2,
            child: Container(
              width: claspSize,
              height: claspSize,
              padding: const EdgeInsets.all(2.5),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Theme.of(context).brightness == Brightness.dark
                    ? const Color(0xFF14242D)
                    : Colors.white,
                border: Border.all(
                  color: tier.accentColor.withValues(alpha: 0.65),
                  width: 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: tier.accentColor.withValues(alpha: 0.25),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: SvgPicture.asset(
                tier.assetPath,
                fit: BoxFit.contain,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
