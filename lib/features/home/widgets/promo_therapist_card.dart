import 'package:flutter/material.dart';

import '../../../core/l10n/language_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../therapists/models/therapist.dart';
import 'promo_therapist_portrait.dart';

/// Refined editorial therapist spotlight card used inside [PromoCarousel].
class PromoTherapistCard extends StatelessWidget {
  final Therapist therapist;
  final String langCode;
  final S strings;
  final String ctaLabel;
  final String tagLabel;
  final VoidCallback onTap;

  const PromoTherapistCard({
    super.key,
    required this.therapist,
    required this.langCode,
    required this.strings,
    required this.ctaLabel,
    required this.tagLabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final isAr = langCode.toLowerCase().startsWith('ar');
    final experienceLabel = therapist.yearsExperience > 0
        ? (isAr
            ? '${therapist.yearsExperience} سنوات خبرة'
            : '${therapist.yearsExperience}+ yrs exp')
        : '';
    final topSpecialties = therapist.specialties.take(2).toList();
    final sessionTypes = therapist.sessionTypes.take(2).toList();

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Ink(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: AlignmentDirectional.topStart,
              end: AlignmentDirectional.bottomEnd,
              colors: isDark
                  ? const [Color(0xFF172934), Color(0xFF101D26)]
                  : const [Color(0xFFFFFFFF), Color(0xFFF1F9FB)],
            ),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: AppColors.primary.withValues(alpha: isDark ? 0.3 : 0.18),
              width: 1.1,
            ),
            boxShadow: [
              BoxShadow(
                color: isDark
                    ? Colors.black.withValues(alpha: 0.34)
                    : const Color(0xFF0C5A67).withValues(alpha: 0.08),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
              if (!isDark)
                BoxShadow(
                  color: const Color(0xFF0C5A67).withValues(alpha: 0.03),
                  blurRadius: 4,
                  offset: const Offset(0, 1),
                ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(21),
            child: Stack(
              children: [
                PositionedDirectional(
                  top: -36,
                  end: -28,
                  child: IgnorePointer(
                    child: Container(
                      width: 150,
                      height: 150,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            AppColors.primary.withValues(
                              alpha: isDark ? 0.16 : 0.09,
                            ),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final isCompact = constraints.maxWidth < 400;
                    final visibleSpecialties = topSpecialties
                        .take(isCompact ? 1 : 2)
                        .toList();

                    return Padding(
                      padding: EdgeInsets.all(isCompact ? 12 : 14),
                      child: Row(
                        children: [
                          PromoTherapistPortrait(
                            imageUrl: therapist.imageUrl,
                            isDark: isDark,
                            isAvailableToday: therapist.isAvailableToday,
                            width: isCompact ? 86 : 108,
                          ),
                          SizedBox(width: isCompact ? 11 : 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _buildTopRow(isDark, isCompact),
                                const SizedBox(height: 7),
                                Text(
                                  therapist.localizedName(langCode),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.headingSmall.copyWith(
                                    fontSize: isCompact ? 15.5 : 16.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.2,
                                    color: isDark
                                        ? Colors.white
                                        : const Color(0xFF0C222D),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  experienceLabel.isNotEmpty
                                      ? '${therapist.localizedTitle(langCode)} • $experienceLabel'
                                      : therapist.localizedTitle(langCode),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.bodySmall.copyWith(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w500,
                                    color: isDark
                                        ? const Color(0xFFA6BCC8)
                                        : const Color(0xFF4B6472),
                                  ),
                                ),
                                if (visibleSpecialties.isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  _buildSpecialtyRow(
                                    visibleSpecialties,
                                    isDark,
                                  ),
                                ],
                                const Spacer(),
                                _buildBottomRow(
                                  isDark: isDark,
                                  isRtl: isRtl,
                                  isCompact: isCompact,
                                  sessionTypes: sessionTypes,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTopRow(bool isDark, bool isCompact) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
            decoration: BoxDecoration(
              color: isDark
                  ? const Color(0xFF0E7C6B).withValues(alpha: 0.24)
                  : const Color(0xFFE6F6F2),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: const Color(0xFF10937E).withValues(alpha: 0.22),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(
                    color: Color(0xFF10B981),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    tagLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.labelSmall.copyWith(
                      color: isDark
                          ? const Color(0xFF6EE7B7)
                          : const Color(0xFF0C6D5D),
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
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
              const Icon(
                Icons.star_rounded,
                size: 13,
                color: Color(0xFFF59E0B),
              ),
              const SizedBox(width: 3),
              Text(
                therapist.rating.toStringAsFixed(1),
                style: AppTypography.labelSmall.copyWith(
                  fontWeight: FontWeight.w800,
                  fontSize: 11,
                  color: isDark
                      ? const Color(0xFFFDE68A)
                      : const Color(0xFF92400E),
                ),
              ),
              if (!isCompact && therapist.reviewCount > 0) ...[
                const SizedBox(width: 2),
                Text(
                  '(${therapist.reviewCount})',
                  style: AppTypography.labelSmall.copyWith(
                    fontSize: 10,
                    color: isDark
                        ? Colors.white60
                        : const Color(0xFF92400E).withValues(alpha: 0.72),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSpecialtyRow(List<Specialty> specs, bool isDark) {
    return Row(
      children: [
        for (var i = 0; i < specs.length; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.07)
                    : AppColors.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                SpecialtyData.getLabel(specs[i], strings: strings),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: isDark
                      ? const Color(0xFFC2D7E2)
                      : const Color(0xFF145968),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildBottomRow({
    required bool isDark,
    required bool isRtl,
    required bool isCompact,
    required List<SessionType> sessionTypes,
  }) {
    return Row(
      mainAxisAlignment:
          isCompact ? MainAxisAlignment.end : MainAxisAlignment.spaceBetween,
      children: [
        if (!isCompact && sessionTypes.isNotEmpty) ...[
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < sessionTypes.length; i++)
                Padding(
                  padding: EdgeInsetsDirectional.only(
                    end: i == sessionTypes.length - 1 ? 0 : 6,
                  ),
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.08)
                          : Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: AppColors.primary.withValues(
                          alpha: isDark ? 0.25 : 0.18,
                        ),
                      ),
                    ),
                    child: Icon(
                      SessionTypeData.getIcon(sessionTypes[i]),
                      size: 14,
                      color: isDark
                          ? const Color(0xFF7AD7E6)
                          : AppColors.primary,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 8),
        ],
        Flexible(
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: isCompact ? 11 : 13,
              vertical: 7,
            ),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF1594AC), Color(0xFF0E768A)],
              ),
              borderRadius: BorderRadius.circular(999),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF1594AC).withValues(alpha: 0.28),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    ctaLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.labelSmall.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 11.5,
                    ),
                  ),
                ),
                const SizedBox(width: 5),
                Icon(
                  isRtl
                      ? Icons.arrow_back_rounded
                      : Icons.arrow_forward_rounded,
                  size: 14,
                  color: Colors.white,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
