import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/booking_pricing.dart';
import '../../../core/config/store_profile.dart';
import '../../../core/l10n/language_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../models/therapist.dart';

/// Shared studio-framed therapist portrait with clinical backdrop and availability indicator.
class TherapistPortraitFrame extends StatelessWidget {
  final Therapist therapist;
  final bool isDark;
  final double width;
  final double height;
  final bool circular;

  const TherapistPortraitFrame({
    super.key,
    required this.therapist,
    required this.isDark,
    this.width = 74,
    this.height = 86,
    this.circular = false,
  });

  @override
  Widget build(BuildContext context) {
    final gradient = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: isDark
          ? const [Color(0xFF203B4A), Color(0xFF132631)]
          : const [Color(0xFFE3F3F6), Color(0xFFCDE9EE)],
    );

    final hasImage =
        therapist.imageUrl != null && therapist.imageUrl!.isNotEmpty;
    final image = hasImage
        ? Image.network(
            therapist.imageUrl!,
            fit: BoxFit.cover,
            alignment: Alignment.topCenter,
            errorBuilder: (_, __, ___) => _initials(circular),
          )
        : _initials(circular);

    if (circular) {
      return Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          gradient: gradient,
          shape: BoxShape.circle,
          border: Border.all(
            color: AppColors.primary.withValues(alpha: 0.22),
          ),
        ),
        child: ClipOval(child: image),
      );
    }

    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.primary.withValues(alpha: isDark ? 0.28 : 0.2),
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(15),
        child: Stack(
          fit: StackFit.expand,
          children: [
            image,
            if (therapist.isAvailableToday)
              PositionedDirectional(
                bottom: 6,
                end: 6,
                child: Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: const Color(0xFF10B981),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 1.8),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _initials(bool small) {
    final initials = therapist.name
        .trim()
        .split(RegExp(r'\s+'))
        .where((e) => e.isNotEmpty)
        .map((e) => e[0])
        .take(2)
        .join()
        .toUpperCase();
    return Center(
      child: Text(
        initials.isNotEmpty ? initials : 'T',
        style: (small ? AppTypography.labelLarge : AppTypography.headingMedium)
            .copyWith(
          color: AppColors.primary,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

/// Shared rating pill obeying Spec 014 5-review minimum rule:
/// - When `reviewCount >= 5`: shows ★ 4.9 (28)
/// - When `reviewCount < 5`: hides numeric average and shows «جديد في سند ثيرابي» / «New on Sanad»
///   (or «جديد في سند» on iOS coaching build).
class TherapistRatingPill extends ConsumerWidget {
  final Therapist therapist;
  final bool isDark;

  const TherapistRatingPill({
    super.key,
    required this.therapist,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAr = ref.watch(languageProvider).language == AppLanguage.arabic;

    if (!therapist.hasEnoughReviewsForRating) {
      final newLabel = isAr
          ? (isAppleCoachingBuild ? 'جديد في سند' : 'جديد في سند ثيرابي')
          : 'New on Sanad';
      return Container(
        key: const ValueKey('therapist_new_badge'),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
        decoration: BoxDecoration(
          color: isDark
              ? const Color(0xFF0EA5A4).withValues(alpha: 0.18)
              : const Color(0xFFE6F7F6),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: const Color(0xFF0EA5A4).withValues(alpha: 0.35),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.auto_awesome_rounded,
              size: 11.5,
              color: Color(0xFF0EA5A4),
            ),
            const SizedBox(width: 3),
            Text(
              newLabel,
              style: AppTypography.labelSmall.copyWith(
                fontWeight: FontWeight.w700,
                fontSize: 10.5,
                color: isDark
                    ? const Color(0xFF5EEAD4)
                    : const Color(0xFF0F766E),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      key: const ValueKey('therapist_numeric_rating_pill'),
      padding: const EdgeInsets.symmetric(horizontal: 7.5, vertical: 3),
      decoration: BoxDecoration(
        color: isDark
            ? const Color(0xFFF59E0B).withValues(alpha: 0.16)
            : const Color(0xFFFEF7E6),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: const Color(0xFFF59E0B).withValues(alpha: 0.28),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.star_rounded, size: 13, color: Color(0xFFF59E0B)),
          const SizedBox(width: 2.5),
          Text(
            therapist.rating.toStringAsFixed(1),
            style: AppTypography.labelSmall.copyWith(
              fontWeight: FontWeight.w800,
              fontSize: 11,
              color: isDark ? const Color(0xFFFDE68A) : const Color(0xFF92400E),
            ),
          ),
          const SizedBox(width: 2.5),
          Text(
            '(${therapist.reviewCount})',
            style: AppTypography.labelSmall.copyWith(
              fontSize: 10,
              color: isDark
                  ? Colors.white60
                  : const Color(0xFF92400E).withValues(alpha: 0.78),
            ),
          ),
        ],
      ),
    );
  }
}

/// Compact studio-framed version for horizontal therapist carousels.
class TherapistCardCompact extends ConsumerWidget {
  final Therapist therapist;
  final VoidCallback onTap;

  const TherapistCardCompact({
    super.key,
    required this.therapist,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final langCode = ref.watch(languageProvider).language.code;
    final isAr = langCode.startsWith('ar');

    return SizedBox(
      width: 164,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Ink(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: isDark
                    ? const [Color(0xFF172934), Color(0xFF101D26)]
                    : const [Color(0xFFFFFFFF), Color(0xFFF2FAFC)],
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: AppColors.primary.withValues(alpha: isDark ? 0.28 : 0.16),
              ),
              boxShadow: [
                BoxShadow(
                  color: isDark
                      ? Colors.black.withValues(alpha: 0.3)
                      : const Color(0xFF0C5A67).withValues(alpha: 0.07),
                  blurRadius: 14,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: TherapistPortraitFrame(
                    therapist: therapist,
                    isDark: isDark,
                    width: 60,
                    height: 60,
                    circular: true,
                  ),
                ),
                const SizedBox(height: 11),
                Text(
                  therapist.localizedName(langCode),
                  style: AppTypography.labelLarge.copyWith(
                    fontWeight: FontWeight.w800,
                    color: isDark ? Colors.white : const Color(0xFF0C222D),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                if (!isAppleCoachingBuild)
                  Text(
                    therapist.localizedTitle(langCode),
                    style: AppTypography.caption.copyWith(
                      color: isDark
                          ? const Color(0xFFA6BCC8)
                          : const Color(0xFF5D7685),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                const SizedBox(height: 9),
                Row(
                  children: [
                    if (therapist.hasEnoughReviewsForRating) ...[
                      const Icon(
                        Icons.star_rounded,
                        size: 14,
                        color: Color(0xFFF59E0B),
                      ),
                      const SizedBox(width: 3),
                      Text(
                        therapist.rating.toStringAsFixed(1),
                        style: AppTypography.caption.copyWith(
                          color: isDark
                              ? Colors.white
                              : const Color(0xFF0C222D),
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ] else
                      Text(
                        isAr ? 'جديد' : 'New',
                        style: AppTypography.caption.copyWith(
                          color: const Color(0xFF0EA5A4),
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    const Spacer(),
                    Text(
                      kBookingFlatPriceDisplay,
                      style: AppTypography.caption.copyWith(
                        color: isDark
                            ? const Color(0xFF7AD7E6)
                            : const Color(0xFF0E768A),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
