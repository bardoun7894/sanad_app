import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/booking_pricing.dart';
import '../../../core/config/store_profile.dart';
import '../../../core/l10n/language_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../models/therapist.dart';
import 'therapist_card_compact.dart';

export 'therapist_card_compact.dart';

class TherapistCard extends ConsumerWidget {
  final Therapist therapist;
  final VoidCallback onTap;
  final VoidCallback? onBookNow;

  const TherapistCard({
    super.key,
    required this.therapist,
    required this.onTap,
    this.onBookNow,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final s = ref.watch(stringsProvider);
    final langCode = ref.watch(languageProvider).language.code;

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Material(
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
                    : const [Color(0xFFFFFFFF), Color(0xFFF2FAFC)],
              ),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: AppColors.primary.withValues(alpha: isDark ? 0.28 : 0.17),
                width: 1.1,
              ),
              boxShadow: [
                BoxShadow(
                  color: isDark
                      ? Colors.black.withValues(alpha: 0.34)
                      : const Color(0xFF0C5A67).withValues(alpha: 0.08),
                  blurRadius: 18,
                  offset: const Offset(0, 7),
                ),
                if (!isDark)
                  BoxShadow(
                    color: const Color(0xFF0C5A67).withValues(alpha: 0.03),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  ),
              ],
            ),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TherapistPortraitFrame(
                        therapist: therapist,
                        isDark: isDark,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Expanded(
                                  child: Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          therapist.localizedName(langCode),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppTypography.headingSmall
                                              .copyWith(
                                                fontSize: 16,
                                                fontWeight: FontWeight.w800,
                                                color: isDark
                                                    ? Colors.white
                                                    : const Color(0xFF0C222D),
                                              ),
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      Tooltip(
                                        message: langCode.startsWith('ar')
                                            ? (isAppleCoachingBuild
                                                  ? 'مرشد معتمد'
                                                  : 'معالج مرخّص')
                                            : (isAppleCoachingBuild
                                                  ? 'Certified coach'
                                                  : 'Licensed specialist'),
                                        child: const Icon(
                                          Icons.verified_rounded,
                                          size: 15,
                                          color: Color(0xFF0EA5A4),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                TherapistRatingPill(
                                  therapist: therapist,
                                  isDark: isDark,
                                ),
                              ],
                            ),
                            if (!isAppleCoachingBuild) ...[
                              const SizedBox(height: 3),
                              Text(
                                therapist.localizedTitle(langCode),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.bodySmall.copyWith(
                                  color: isDark
                                      ? const Color(0xFFA6BCC8)
                                      : const Color(0xFF4B6472),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Icon(
                                  Icons.work_outline_rounded,
                                  size: 14,
                                  color: isDark
                                      ? const Color(0xFF7AD7E6)
                                      : const Color(0xFF0E768A),
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    '${therapist.yearsExperience} ${s.years}${therapist.languages.isNotEmpty ? ' · ${therapist.languages.take(2).join(' / ')}' : ''}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.caption.copyWith(
                                      color: isDark
                                          ? const Color(0xFFC2D7E2)
                                          : const Color(0xFF334E5C),
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                if (therapist.sessionTypes.isNotEmpty) ...[
                                  const SizedBox(width: 10),
                                  for (final type
                                      in therapist.sessionTypes.take(3))
                                    Padding(
                                      padding: const EdgeInsetsDirectional.only(
                                        end: 5,
                                      ),
                                      child: Container(
                                        width: 24,
                                        height: 24,
                                        decoration: BoxDecoration(
                                          color: isDark
                                              ? Colors.white
                                                  .withValues(alpha: 0.08)
                                              : Colors.white,
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: AppColors.primary.withValues(
                                              alpha: isDark ? 0.25 : 0.18,
                                            ),
                                          ),
                                        ),
                                        child: Icon(
                                          SessionTypeData.getIcon(type),
                                          size: 12,
                                          color: isDark
                                              ? const Color(0xFF7AD7E6)
                                              : AppColors.primary,
                                        ),
                                      ),
                                    ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (!isAppleCoachingBuild && therapist.specialties.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                    child: SizedBox(
                      height: 26,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: therapist.specialties.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 7),
                        itemBuilder: (context, index) {
                          final specialty = therapist.specialties[index];
                          final bgColor = SpecialtyData.getColor(specialty);
                          final iconColor =
                              SpecialtyData.getIconColor(specialty);

                          return Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? bgColor.withValues(alpha: 0.2)
                                  : bgColor.withValues(alpha: 0.11),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              SpecialtyData.getLabel(specialty, strings: s),
                              style: AppTypography.caption.copyWith(
                                color: iconColor,
                                fontWeight: FontWeight.w700,
                                fontSize: 10.5,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                Container(
                  height: 1,
                  color: AppColors.primary.withValues(
                    alpha: isDark ? 0.18 : 0.1,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  child: Row(
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            kBookingFlatPriceDisplay,
                            style: AppTypography.headingSmall.copyWith(
                              color: isDark
                                  ? const Color(0xFF7AD7E6)
                                  : const Color(0xFF0C5A67),
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            s.perSession,
                            style: AppTypography.caption.copyWith(
                              color: isDark
                                  ? const Color(0xFFA6BCC8)
                                  : const Color(0xFF5D7685),
                              fontSize: 10.5,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: 10),
                      if (therapist.nextAvailable != null)
                        Expanded(
                          child: Align(
                            alignment: AlignmentDirectional.centerEnd,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: therapist.isAvailableToday
                                    ? const Color(0xFF10B981).withValues(
                                        alpha: isDark ? 0.18 : 0.1,
                                      )
                                    : (isDark
                                        ? Colors.white.withValues(alpha: 0.06)
                                        : const Color(0xFFEFF5F7)),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.schedule_rounded,
                                    size: 13,
                                    color: therapist.isAvailableToday
                                        ? const Color(0xFF059669)
                                        : AppColors.textMuted,
                                  ),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      therapist.nextAvailable!,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTypography.caption.copyWith(
                                        color: therapist.isAvailableToday
                                            ? (isDark
                                                ? const Color(0xFF6EE7B7)
                                                : const Color(0xFF047857))
                                            : AppColors.textMuted,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 10.5,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        )
                      else
                        const Spacer(),
                      const SizedBox(width: 10),
                      Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: onBookNow ?? onTap,
                          borderRadius: BorderRadius.circular(999),
                          child: Ink(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 15,
                              vertical: 9,
                            ),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFF1594AC), Color(0xFF0E768A)],
                              ),
                              borderRadius: BorderRadius.circular(999),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFF1594AC)
                                      .withValues(alpha: 0.28),
                                  blurRadius: 10,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  s.bookNow,
                                  style: AppTypography.labelMedium.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12.5,
                                  ),
                                ),
                                const SizedBox(width: 4),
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
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
