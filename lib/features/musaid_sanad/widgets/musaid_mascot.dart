import 'package:flutter/material.dart';

/// Mascot visual states matching the 4 transparent animated WebP assets
/// converted from Mohaned's RGBA WebM package.
enum MusaidMascotState {
  listening,
  searching,
  guidance,
  celebration,
}

/// Renders the transparent animated Musaid Sanad mascot seamlessly blended
/// directly onto the screen surface (no circular frame or harsh card box).
/// Respects system "Reduce Motion" (`disableAnimations`) by showing the
/// static WebP frame fallback.
class MusaidMascot extends StatelessWidget {
  final MusaidMascotState state;
  final double size;

  const MusaidMascot({
    super.key,
    required this.state,
    this.size = 112,
  });

  String _assetPath({required bool staticFallback}) {
    final name = switch (state) {
      MusaidMascotState.listening => 'mascot_listening',
      MusaidMascotState.searching => 'mascot_searching',
      MusaidMascotState.guidance => 'mascot_guidance',
      MusaidMascotState.celebration => 'mascot_celebration',
    };
    return staticFallback
        ? 'assets/mascot/${name}_static.webp'
        : 'assets/mascot/$name.webp';
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final asset = _assetPath(staticFallback: reduceMotion);

    return SizedBox(
      width: size,
      height: size,
      child: Image.asset(
        asset,
        width: size,
        height: size,
        fit: BoxFit.contain,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => Image.asset(
          _assetPath(staticFallback: true),
          width: size,
          height: size,
          fit: BoxFit.contain,
          errorBuilder: (_, _, _) => Icon(
            Icons.spa_rounded,
            size: size * 0.5,
            color: const Color(0xFF0EA5A4),
          ),
        ),
      ),
    );
  }
}
