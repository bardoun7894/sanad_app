import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

/// Studio-framed portrait used inside [PromoTherapistCard].
///
/// Wraps therapist photos in a soft clinical teal backdrop gradient with an
/// emerald live-availability indicator so studio-white cutouts blend smoothly
/// into the card surface.
class PromoTherapistPortrait extends StatelessWidget {
  final String? imageUrl;
  final bool isDark;
  final bool isAvailableToday;
  final double width;

  const PromoTherapistPortrait({
    super.key,
    required this.imageUrl,
    required this.isDark,
    required this.isAvailableToday,
    this.width = 104,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isDark
              ? const [Color(0xFF203B4A), Color(0xFF132631)]
              : const [Color(0xFFE3F3F6), Color(0xFFCDE9EE)],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.primary.withValues(alpha: isDark ? 0.28 : 0.2),
          width: 1,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(15),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (imageUrl != null && imageUrl!.isNotEmpty)
              Image.network(
                imageUrl!,
                fit: BoxFit.cover,
                alignment: Alignment.topCenter,
                errorBuilder: (_, __, ___) => _avatarFallback(),
              )
            else
              _avatarFallback(),
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              height: 28,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      const Color(0xFF0C5A67).withValues(alpha: 0.16),
                    ],
                  ),
                ),
              ),
            ),
            if (isAvailableToday)
              PositionedDirectional(
                bottom: 8,
                end: 8,
                child: Container(
                  width: 11,
                  height: 11,
                  decoration: BoxDecoration(
                    color: const Color(0xFF10B981),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _avatarFallback() => Center(
        child: Icon(
          Icons.person_rounded,
          size: 40,
          color: AppColors.primary.withValues(alpha: 0.7),
        ),
      );
}
