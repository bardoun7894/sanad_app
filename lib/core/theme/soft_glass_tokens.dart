import 'dart:ui';
import 'package:flutter/material.dart';

/// "Sanad Soft Glass" visual token extension for Light & Dark themes
/// (Spec 012 / DESIGN-SOFT-GLASS.md).
///
/// Preserves Sanad's clinical Teal identity (`#1594AC` / `#0C5A67`) while
/// pairing frosted translucent surfaces with warm atmospheric mesh gradients.
@immutable
class SoftGlassTokens extends ThemeExtension<SoftGlassTokens> {
  const SoftGlassTokens({
    required this.canvasBase,
    required this.auraTeal,
    required this.auraBlush,
    required this.auraSky,
    required this.glassSurface,
    required this.glassSurfaceElevated,
    required this.glassBorder,
    required this.glassHighlight,
    required this.glassShadow,
    required this.tealPrimary,
    required this.tealDeep,
    required this.terracottaAccent,
    required this.goldStart,
    required this.goldMid,
    required this.goldEnd,
    required this.silverStart,
    required this.silverMid,
    required this.silverEnd,
    required this.bronzeStart,
    required this.bronzeMid,
    required this.bronzeEnd,
    required this.blurSigmaChrome,
    required this.blurSigmaModal,
    required this.cardRadius,
    required this.pillRadius,
  });

  final Color canvasBase;
  final Color auraTeal;
  final Color auraBlush;
  final Color auraSky;

  final Color glassSurface;
  final Color glassSurfaceElevated;
  final Color glassBorder;
  final Color glassHighlight;
  final Color glassShadow;

  final Color tealPrimary;
  final Color tealDeep;
  final Color terracottaAccent;

  final Color goldStart;
  final Color goldMid;
  final Color goldEnd;

  final Color silverStart;
  final Color silverMid;
  final Color silverEnd;

  final Color bronzeStart;
  final Color bronzeMid;
  final Color bronzeEnd;

  final double blurSigmaChrome;
  final double blurSigmaModal;
  final double cardRadius;
  final double pillRadius;

  static const SoftGlassTokens light = SoftGlassTokens(
    canvasBase: Color(0xFFF3F8FA),
    auraTeal: Color(0x4777CFD8),
    auraBlush: Color(0x3DF3C5B8),
    auraSky: Color(0x42B5E1EE),
    glassSurface: Color(0xB8FFFFFF), // ~72% white
    glassSurfaceElevated: Color(0xD9FFFFFF), // ~85% white
    glassBorder: Color(0xCCFFFFFF),
    glassHighlight: Color(0xE6FFFFFF),
    glassShadow: Color(0x140C5A67),
    tealPrimary: Color(0xFF1594AC),
    tealDeep: Color(0xFF0C5A67),
    terracottaAccent: Color(0xFFD97A66),
    goldStart: Color(0xFFFCE38A),
    goldMid: Color(0xFFE8B949),
    goldEnd: Color(0xFFA67418),
    silverStart: Color(0xFFE8F3FA),
    silverMid: Color(0xFF9EB7CE),
    silverEnd: Color(0xFF5B7894),
    bronzeStart: Color(0xFFF2C6A5),
    bronzeMid: Color(0xFFC88255),
    bronzeEnd: Color(0xFF8A4F2B),
    blurSigmaChrome: 18.0,
    blurSigmaModal: 24.0,
    cardRadius: 24.0,
    pillRadius: 999.0,
  );

  static const SoftGlassTokens dark = SoftGlassTokens(
    canvasBase: Color(0xFF0C151B),
    auraTeal: Color(0x3D1594AC),
    auraBlush: Color(0x28B86B5E),
    auraSky: Color(0x301B4D62),
    glassSurface: Color(0xA614222B), // ~65% deep slate-teal
    glassSurfaceElevated: Color(0xCC1A2D39),
    glassBorder: Color(0x2EFFFFFF),
    glassHighlight: Color(0x26FFFFFF),
    glassShadow: Color(0x4D000000),
    tealPrimary: Color(0xFF28B1C9),
    tealDeep: Color(0xFF0E6C7C),
    terracottaAccent: Color(0xFFE48F7B),
    goldStart: Color(0xFFFCE38A),
    goldMid: Color(0xFFE8B949),
    goldEnd: Color(0xFFB7831B),
    silverStart: Color(0xFFE8F3FA),
    silverMid: Color(0xFFA5BFD6),
    silverEnd: Color(0xFF6B89A6),
    bronzeStart: Color(0xFFF2C6A5),
    bronzeMid: Color(0xFFD49065),
    bronzeEnd: Color(0xFF9A5B36),
    blurSigmaChrome: 18.0,
    blurSigmaModal: 24.0,
    cardRadius: 24.0,
    pillRadius: 999.0,
  );

  LinearGradient get goldGradient => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [goldStart, goldMid, goldEnd],
      );

  LinearGradient get silverGradient => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [silverStart, silverMid, silverEnd],
      );

  LinearGradient get bronzeGradient => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [bronzeStart, bronzeMid, bronzeEnd],
      );

  LinearGradient get tealHeroGradient => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [tealPrimary, tealDeep],
      );

  /// Convenience accessor with safe fallback if extension is not mounted.
  static SoftGlassTokens of(BuildContext context) {
    final ext = Theme.of(context).extension<SoftGlassTokens>();
    if (ext != null) return ext;
    return Theme.of(context).brightness == Brightness.dark ? dark : light;
  }

  @override
  SoftGlassTokens copyWith({
    Color? canvasBase,
    Color? auraTeal,
    Color? auraBlush,
    Color? auraSky,
    Color? glassSurface,
    Color? glassSurfaceElevated,
    Color? glassBorder,
    Color? glassHighlight,
    Color? glassShadow,
    Color? tealPrimary,
    Color? tealDeep,
    Color? terracottaAccent,
    Color? goldStart,
    Color? goldMid,
    Color? goldEnd,
    Color? silverStart,
    Color? silverMid,
    Color? silverEnd,
    Color? bronzeStart,
    Color? bronzeMid,
    Color? bronzeEnd,
    double? blurSigmaChrome,
    double? blurSigmaModal,
    double? cardRadius,
    double? pillRadius,
  }) {
    return SoftGlassTokens(
      canvasBase: canvasBase ?? this.canvasBase,
      auraTeal: auraTeal ?? this.auraTeal,
      auraBlush: auraBlush ?? this.auraBlush,
      auraSky: auraSky ?? this.auraSky,
      glassSurface: glassSurface ?? this.glassSurface,
      glassSurfaceElevated: glassSurfaceElevated ?? this.glassSurfaceElevated,
      glassBorder: glassBorder ?? this.glassBorder,
      glassHighlight: glassHighlight ?? this.glassHighlight,
      glassShadow: glassShadow ?? this.glassShadow,
      tealPrimary: tealPrimary ?? this.tealPrimary,
      tealDeep: tealDeep ?? this.tealDeep,
      terracottaAccent: terracottaAccent ?? this.terracottaAccent,
      goldStart: goldStart ?? this.goldStart,
      goldMid: goldMid ?? this.goldMid,
      goldEnd: goldEnd ?? this.goldEnd,
      silverStart: silverStart ?? this.silverStart,
      silverMid: silverMid ?? this.silverMid,
      silverEnd: silverEnd ?? this.silverEnd,
      bronzeStart: bronzeStart ?? this.bronzeStart,
      bronzeMid: bronzeMid ?? this.bronzeMid,
      bronzeEnd: bronzeEnd ?? this.bronzeEnd,
      blurSigmaChrome: blurSigmaChrome ?? this.blurSigmaChrome,
      blurSigmaModal: blurSigmaModal ?? this.blurSigmaModal,
      cardRadius: cardRadius ?? this.cardRadius,
      pillRadius: pillRadius ?? this.pillRadius,
    );
  }

  @override
  SoftGlassTokens lerp(ThemeExtension<SoftGlassTokens>? other, double t) {
    if (other is! SoftGlassTokens) return this;
    return SoftGlassTokens(
      canvasBase: Color.lerp(canvasBase, other.canvasBase, t)!,
      auraTeal: Color.lerp(auraTeal, other.auraTeal, t)!,
      auraBlush: Color.lerp(auraBlush, other.auraBlush, t)!,
      auraSky: Color.lerp(auraSky, other.auraSky, t)!,
      glassSurface: Color.lerp(glassSurface, other.glassSurface, t)!,
      glassSurfaceElevated:
          Color.lerp(glassSurfaceElevated, other.glassSurfaceElevated, t)!,
      glassBorder: Color.lerp(glassBorder, other.glassBorder, t)!,
      glassHighlight: Color.lerp(glassHighlight, other.glassHighlight, t)!,
      glassShadow: Color.lerp(glassShadow, other.glassShadow, t)!,
      tealPrimary: Color.lerp(tealPrimary, other.tealPrimary, t)!,
      tealDeep: Color.lerp(tealDeep, other.tealDeep, t)!,
      terracottaAccent:
          Color.lerp(terracottaAccent, other.terracottaAccent, t)!,
      goldStart: Color.lerp(goldStart, other.goldStart, t)!,
      goldMid: Color.lerp(goldMid, other.goldMid, t)!,
      goldEnd: Color.lerp(goldEnd, other.goldEnd, t)!,
      silverStart: Color.lerp(silverStart, other.silverStart, t)!,
      silverMid: Color.lerp(silverMid, other.silverMid, t)!,
      silverEnd: Color.lerp(silverEnd, other.silverEnd, t)!,
      bronzeStart: Color.lerp(bronzeStart, other.bronzeStart, t)!,
      bronzeMid: Color.lerp(bronzeMid, other.bronzeMid, t)!,
      bronzeEnd: Color.lerp(bronzeEnd, other.bronzeEnd, t)!,
      blurSigmaChrome: lerpDouble(blurSigmaChrome, other.blurSigmaChrome, t)!,
      blurSigmaModal: lerpDouble(blurSigmaModal, other.blurSigmaModal, t)!,
      cardRadius: lerpDouble(cardRadius, other.cardRadius, t)!,
      pillRadius: lerpDouble(pillRadius, other.pillRadius, t)!,
    );
  }
}
