import '../../core/config/store_profile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/config/booking_pricing.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_shadows.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/sanad_button.dart';
import '../../core/widgets/login_prompt.dart';
import '../../core/l10n/language_provider.dart';
import '../auth/providers/auth_provider.dart';
import '../reviews/models/review.dart';
import '../reviews/providers/review_provider.dart';
import '../reviews/widgets/review_card.dart';
import 'models/therapist.dart' hide Review;
import 'providers/therapist_provider.dart';
import 'widgets/booking_sheet.dart';
import 'widgets/therapist_card_compact.dart';

class TherapistProfileScreen extends ConsumerWidget {
  const TherapistProfileScreen({super.key});

  Future<void> _showBookingSheet(
    BuildContext context,
    WidgetRef ref,
    Therapist therapist,
  ) async {
    final authState = ref.read(authProvider);
    final s = ref.read(stringsProvider);

    // Auth gate only — booking a session is open to all users regardless of
    // subscription tier. Payment is collected per-session at the session price.
    if (!authState.isAuthenticated) {
      final shouldLogin = await showLoginPrompt(
        context,
        feature: s.bookSession,
        description: s.loginToBook,
      );
      if (shouldLogin != true) return;
      final newAuthState = ref.read(authProvider);
      if (!newAuthState.isAuthenticated) return;
    }

    if (context.mounted) {
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (context) => BookingSheet(therapist: therapist),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final therapist = ref.watch(selectedTherapistProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final s = ref.watch(stringsProvider);
    final langCode = ref.watch(languageProvider).language.code;

    if (therapist == null) {
      return Scaffold(
        backgroundColor: isDark
            ? AppColors.backgroundDark
            : AppColors.backgroundLight,
        body: Center(child: Text(s.therapistNotFound)),
      );
    }

    return Scaffold(
      backgroundColor: isDark
          ? AppColors.backgroundDark
          : AppColors.backgroundLight,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          // Card B — Prominent Profile Header
          SliverAppBar(
            expandedHeight: 248,
            pinned: true,
            backgroundColor: isDark ? AppColors.surfaceDark : Colors.white,
            leading: IconButton(
              onPressed: () => Navigator.of(context).pop(),
              icon: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: isDark
                      ? AppColors.backgroundDark.withValues(alpha: 0.8)
                      : Colors.white.withValues(alpha: 0.85),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.arrow_back_ios_rounded,
                  size: 18,
                  color: isDark ? Colors.white : AppColors.textPrimary,
                ),
              ),
            ),
            flexibleSpace: FlexibleSpaceBar(
              background: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      AppColors.primary,
                      AppColors.primary.withValues(alpha: 0.82),
                    ],
                  ),
                ),
                child: SafeArea(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const SizedBox(height: 14),
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            width: 86,
                            height: 86,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white,
                                width: 3,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.18),
                                  blurRadius: 14,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Center(
                              child:
                                  therapist.imageUrl != null &&
                                      therapist.imageUrl!.isNotEmpty
                                  ? ClipRRect(
                                      borderRadius: BorderRadius.circular(43),
                                      child: Image.network(
                                        therapist.imageUrl!,
                                        width: 86,
                                        height: 86,
                                        fit: BoxFit.cover,
                                        errorBuilder:
                                            (context, error, stackTrace) =>
                                                _buildInitials(therapist),
                                      ),
                                    )
                                  : _buildInitials(therapist),
                            ),
                          ),
                          PositionedDirectional(
                            bottom: 0,
                            end: -2,
                            child: Container(
                              padding: const EdgeInsets.all(3),
                              decoration: const BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.verified_rounded,
                                size: 18,
                                color: Color(0xFF0EA5A4),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        therapist.localizedName(langCode),
                        style: AppTypography.headingMedium.copyWith(
                          color: Colors.white,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      if (!isAppleCoachingBuild)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            therapist.localizedTitle(langCode),
                            style: AppTypography.bodySmall.copyWith(
                              color: Colors.white.withValues(alpha: 0.86),
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        alignment: WrapAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 3.5,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.28),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.verified_user_rounded,
                                  size: 12,
                                  color: Colors.white,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  langCode.startsWith('ar')
                                      ? (isAppleCoachingBuild
                                            ? 'مرشد معتمد'
                                            : 'مرخّص ومعتمد')
                                      : 'Verified Licensed',
                                  style: AppTypography.labelSmall.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 10.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          TherapistRatingPill(
                            therapist: therapist,
                            isDark: false,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // Content
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(AppTheme.spacingXl),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Quick stats
                  _QuickStats(therapist: therapist, isDark: isDark, strings: s),
                  const SizedBox(height: 24),

                  // About section
                  _SectionTitle(title: s.about, isDark: isDark),
                  const SizedBox(height: 12),
                  Text(
                    therapist.localizedBio(langCode),
                    style: AppTypography.bodyMedium.copyWith(
                      color: isDark
                          ? AppColors.textMuted
                          : AppColors.textSecondary,
                      height: 1.6,
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Specialties (clinical; hidden on the Apple coaching build)
                  if (!isAppleCoachingBuild) ...[
                    _SectionTitle(title: s.specialties, isDark: isDark),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: therapist.specialties.map((specialty) {
                        final bgColor = SpecialtyData.getColor(specialty);
                        final iconColor = SpecialtyData.getIconColor(specialty);
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: isDark
                                ? bgColor.withValues(alpha: 0.2)
                                : bgColor.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(
                              AppTheme.radius2xl,
                            ),
                            border: Border.all(
                              color: bgColor.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                SpecialtyData.getIcon(specialty),
                                size: 16,
                                color: iconColor,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                SpecialtyData.getLabel(specialty, strings: s),
                                style: AppTypography.labelSmall.copyWith(
                                  color: iconColor,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 24),
                  ],

                  // Session types
                  _SectionTitle(title: s.sessionTypes, isDark: isDark),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: therapist.sessionTypes.map((type) {
                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: isDark
                              ? AppColors.surfaceDark
                              : AppColors.surfaceLight,
                          borderRadius: BorderRadius.circular(
                            AppTheme.radiusMd,
                          ),
                          border: Border.all(
                            color: isDark
                                ? AppColors.borderDark
                                : AppColors.borderLight,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              SessionTypeData.getIcon(type),
                              size: 18,
                              color: AppColors.primary,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              SessionTypeData.getLabel(type, strings: s),
                              style: AppTypography.labelMedium.copyWith(
                                color: isDark
                                    ? Colors.white
                                    : AppColors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 24),

                  // Languages
                  _SectionTitle(title: s.languages, isDark: isDark),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: therapist.languages.map((lang) {
                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: isDark
                              ? AppColors.backgroundDark
                              : AppColors.backgroundLight,
                          borderRadius: BorderRadius.circular(
                            AppTheme.radiusSm,
                          ),
                        ),
                        child: Text(
                          lang,
                          style: AppTypography.labelSmall.copyWith(
                            color: isDark
                                ? AppColors.textMuted
                                : AppColors.textPrimary,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 24),

                  // Qualifications
                  _SectionTitle(title: s.qualifications, isDark: isDark),
                  const SizedBox(height: 12),
                  ...therapist.qualifications.map((qual) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.verified_outlined,
                            size: 18,
                            color: AppColors.success,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              qual,
                              style: AppTypography.bodySmall.copyWith(
                                color: isDark
                                    ? AppColors.textDark
                                    : AppColors.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                  const SizedBox(height: 24),

                  // Verified Ratings & Reviews (Spec 014)
                  _TherapistReviewsSection(
                    therapist: therapist,
                    isDark: isDark,
                    isAr: langCode.startsWith('ar'),
                    strings: s,
                  ),

                  const SizedBox(height: 100),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: _BookingBar(
        therapist: therapist,
        isDark: isDark,
        onBook: () => _showBookingSheet(context, ref, therapist),
        strings: s,
      ),
    );
  }

  Widget _buildInitials(Therapist therapist) {
    final initials = therapist.name
        .trim()
        .split(RegExp(r'\s+'))
        .where((e) => e.isNotEmpty)
        .map((e) => e[0])
        .take(2)
        .join()
        .toUpperCase();
    return Text(
      initials.isNotEmpty ? initials : 'T',
      style: AppTypography.headingLarge.copyWith(color: AppColors.primary),
    );
  }
}

class _QuickStats extends ConsumerWidget {
  final Therapist therapist;
  final bool isDark;
  final S strings;

  const _QuickStats({
    required this.therapist,
    required this.isDark,
    required this.strings,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAr = ref.watch(languageProvider).language == AppLanguage.arabic;
    final hasEnough = therapist.hasEnoughReviewsForRating;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.surfaceDark : AppColors.surfaceLight,
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        boxShadow: AppShadows.soft,
        border: Border.all(
          color: isDark ? AppColors.borderDark : AppColors.borderLight,
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _StatItem(
            icon: hasEnough
                ? Icons.star_rounded
                : Icons.auto_awesome_rounded,
            iconColor: hasEnough
                ? const Color(0xFFF59E0B)
                : const Color(0xFF0EA5A4),
            value: hasEnough
                ? therapist.rating.toStringAsFixed(1)
                : (isAr ? 'جديد' : 'New'),
            label: hasEnough
                ? '${therapist.reviewCount} ${strings.reviews}'
                : (isAr
                      ? (isAppleCoachingBuild
                            ? 'جديد في سند'
                            : 'جديد في سند ثيرابي')
                      : 'New on Sanad'),
            isDark: isDark,
          ),
          _StatDivider(isDark: isDark),
          _StatItem(
            icon: Icons.work_outline_rounded,
            iconColor: AppColors.primary,
            value: '${therapist.yearsExperience}',
            label: strings.yearsExp,
            isDark: isDark,
          ),
          _StatDivider(isDark: isDark),
          _StatItem(
            icon: Icons.verified_user_outlined,
            iconColor: AppColors.moodCalm,
            value: therapist.reviewCount > 0
                ? '${therapist.reviewCount}'
                : '100%',
            label: therapist.reviewCount > 0
                ? (isAr ? 'جلسة موثّقة' : 'Verified')
                : (isAr ? 'معتمد' : 'Verified'),
            isDark: isDark,
          ),
        ],
      ),
    );
  }
}

class _StatItem extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String value;
  final String label;
  final bool isDark;

  const _StatItem({
    required this.icon,
    required this.iconColor,
    required this.value,
    required this.label,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, color: iconColor, size: 24),
        const SizedBox(height: 8),
        Text(
          value,
          style: AppTypography.headingSmall.copyWith(
            color: isDark ? Colors.white : AppColors.textPrimary,
          ),
        ),
        Text(
          label,
          style: AppTypography.caption.copyWith(color: AppColors.textMuted),
        ),
      ],
    );
  }
}

class _StatDivider extends StatelessWidget {
  final bool isDark;

  const _StatDivider({required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 50,
      color: isDark ? AppColors.borderDark : AppColors.borderLight,
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;
  final bool isDark;

  const _SectionTitle({required this.title, required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: AppTypography.headingSmall.copyWith(
        color: isDark ? Colors.white : AppColors.textPrimary,
      ),
    );
  }
}

/// Live verified reviews section obeying Spec 014:
/// - 5-review minimum rule before displaying numeric average & breakdown bars.
/// - 5-star breakdown bars (5★ down to 1★) when reviewCount >= 5.
/// - Streams verified reviews from Firestore `reviews` collection via `ReviewCard`.
class _TherapistReviewsSection extends ConsumerStatefulWidget {
  final Therapist therapist;
  final bool isDark;
  final bool isAr;
  final S strings;

  const _TherapistReviewsSection({
    required this.therapist,
    required this.isDark,
    required this.isAr,
    required this.strings,
  });

  @override
  ConsumerState<_TherapistReviewsSection> createState() =>
      _TherapistReviewsSectionState();
}

class _TherapistReviewsSectionState
    extends ConsumerState<_TherapistReviewsSection> {
  bool _showAll = false;

  Map<int, int> _computeDistribution(List<Review> liveReviews) {
    final fromDoc = widget.therapist.ratingDistribution;
    final docSum = fromDoc.values.fold<int>(0, (a, b) => a + b);
    if (docSum >= liveReviews.length && docSum > 0) {
      return fromDoc;
    }
    final dist = <int, int>{1: 0, 2: 0, 3: 0, 4: 0, 5: 0};
    for (final r in liveReviews) {
      final bucket = r.rating.round().clamp(1, 5);
      dist[bucket] = (dist[bucket] ?? 0) + 1;
    }
    return dist;
  }

  @override
  Widget build(BuildContext context) {
    final reviewsAsync = ref.watch(
      therapistReviewsProvider(widget.therapist.id),
    );
    final isDark = widget.isDark;
    final isAr = widget.isAr;

    return reviewsAsync.when(
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      ),
      error: (_, __) => const SizedBox.shrink(),
      data: (reviews) {
        final totalCount = reviews.length > widget.therapist.reviewCount
            ? reviews.length
            : widget.therapist.reviewCount;
        final hasEnough = totalCount >= kMinReviewsForPublicRating;
        final avgRating = reviews.isNotEmpty
            ? reviews.fold<double>(0, (s, r) => s + r.rating) / reviews.length
            : widget.therapist.rating;
        final dist = _computeDistribution(reviews);
        final distTotal = dist.values.fold<int>(0, (a, b) => a + b);
        final visibleReviews = _showAll ? reviews : reviews.take(3).toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _SectionTitle(
                  title: isAr ? 'التقييمات الموثّقة' : widget.strings.reviews,
                  isDark: isDark,
                ),
                const Spacer(),
                if (reviews.length > 3)
                  TextButton(
                    onPressed: () => setState(() => _showAll = !_showAll),
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(
                      _showAll
                          ? (isAr ? 'عرض أقل' : 'Show less')
                          : '${widget.strings.seeAllReviews} (${reviews.length})',
                      style: AppTypography.labelSmall.copyWith(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),

            // Card B Rating Summary Box (5-star breakdown when >= 5 reviews,
            // or warm "New on Sanad" badge when < 5 reviews)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isDark ? AppColors.surfaceDark : Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: isDark
                      ? AppColors.borderDark
                      : const Color(0xFFE2E8F0),
                ),
              ),
              child: hasEnough
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Column(
                          children: [
                            Text(
                              avgRating.toStringAsFixed(1),
                              style: AppTypography.headingLarge.copyWith(
                                fontSize: 34,
                                fontWeight: FontWeight.w800,
                                color: isDark
                                    ? Colors.white
                                    : const Color(0xFF0F172A),
                              ),
                            ),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: List.generate(5, (i) {
                                return Icon(
                                  i < avgRating.round()
                                      ? Icons.star_rounded
                                      : Icons.star_outline_rounded,
                                  size: 15,
                                  color: const Color(0xFFF59E0B),
                                );
                              }),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              isAr
                                  ? '$totalCount تقييم موثّق'
                                  : '$totalCount verified',
                              style: AppTypography.caption.copyWith(
                                color: AppColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(width: 18),
                        Expanded(
                          child: Column(
                            children: [5, 4, 3, 2, 1].map((star) {
                              final count = dist[star] ?? 0;
                              final frac = distTotal > 0
                                  ? count / distTotal
                                  : 0.0;
                              return Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 2.5,
                                ),
                                child: Row(
                                  children: [
                                    SizedBox(
                                      width: 14,
                                      child: Text(
                                        '$star',
                                        style: AppTypography.caption.copyWith(
                                          fontWeight: FontWeight.w700,
                                          color: isDark
                                              ? Colors.white70
                                              : const Color(0xFF475569),
                                        ),
                                      ),
                                    ),
                                    const Icon(
                                      Icons.star_rounded,
                                      size: 12,
                                      color: Color(0xFFF59E0B),
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                        child: LinearProgressIndicator(
                                          value: frac,
                                          minHeight: 7,
                                          backgroundColor: isDark
                                              ? Colors.white12
                                              : const Color(0xFFE2E8F0),
                                          valueColor:
                                              const AlwaysStoppedAnimation(
                                                Color(0xFFF59E0B),
                                              ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    SizedBox(
                                      width: 24,
                                      child: Text(
                                        '$count',
                                        textAlign: TextAlign.end,
                                        style: AppTypography.caption.copyWith(
                                          color: AppColors.textMuted,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ],
                    )
                  : Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: const Color(
                              0xFF0EA5A4,
                            ).withValues(alpha: 0.14),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.auto_awesome_rounded,
                            color: Color(0xFF0EA5A4),
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isAr
                                    ? (isAppleCoachingBuild
                                          ? 'جديد في سند'
                                          : 'جديد في سند ثيرابي')
                                    : 'New on Sanad',
                                style: AppTypography.labelLarge.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: isDark
                                      ? Colors.white
                                      : const Color(0xFF0F172A),
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                isAr
                                    ? 'يظهر متوسط النجوم تلقائياً بعد اكتمال 5 تقييمات من جلسات حقيقية موثّقة لضمان العدالة والشفافية.'
                                    : 'The star average appears automatically once 5 verified completed sessions are rated.',
                                style: AppTypography.caption.copyWith(
                                  color: isDark
                                      ? Colors.white70
                                      : const Color(0xFF64748B),
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
            ),

            if (visibleReviews.isNotEmpty) ...[
              const SizedBox(height: 12),
              ...visibleReviews.map((review) => ReviewCard(review: review)),
            ],
          ],
        );
      },
    );
  }
}

class _BookingBar extends StatelessWidget {
  final Therapist therapist;
  final bool isDark;
  final VoidCallback onBook;
  final S strings;

  const _BookingBar({
    required this.therapist,
    required this.isDark,
    required this.onBook,
    required this.strings,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.surfaceDark : Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            offset: const Offset(0, -4),
            blurRadius: 16,
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  kBookingFlatPriceDisplay,
                  style: AppTypography.headingMedium.copyWith(
                    color: AppColors.primary,
                  ),
                ),
                Text(
                  strings.perSession,
                  style: AppTypography.caption.copyWith(
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
            const SizedBox(width: 12),
            Expanded(
              child: SanadButton(
                text: strings.bookSession,
                icon: Icons.calendar_today_rounded,
                onPressed: onBook,
                size: SanadButtonSize.medium,
                isFullWidth: true,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
