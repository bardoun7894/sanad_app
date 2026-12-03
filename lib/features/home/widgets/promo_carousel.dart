import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/language_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../routes/app_routes.dart';
import '../../therapists/models/therapist.dart';
import '../../therapists/providers/therapist_provider.dart';
import 'promo_premium_card.dart';
import 'promo_therapist_card.dart';

/// A single slide in the promo carousel — either a therapist ad or a
/// "go premium" upsell.
sealed class _PromoSlide {
  const _PromoSlide();
}

class _TherapistSlide extends _PromoSlide {
  final Therapist therapist;
  const _TherapistSlide(this.therapist);
}

class _PremiumSlide extends _PromoSlide {
  const _PremiumSlide();
}

/// Auto-playing promo/ads carousel shown near the bottom of the home feed.
///
/// Blends therapist ads with a premium upsell in a shuffled ("random") order,
/// auto-advances every few seconds, and lets the user tap through to book a
/// therapist or open the subscription screen. Renders nothing while therapists
/// are still loading or unavailable, so it never leaves an empty gap.
class PromoCarousel extends ConsumerStatefulWidget {
  const PromoCarousel({super.key});

  @override
  ConsumerState<PromoCarousel> createState() => _PromoCarouselState();
}

class _PromoCarouselState extends ConsumerState<PromoCarousel> {
  static const _slideInterval = Duration(seconds: 5);
  static const _maxTherapistSlides = 6;

  final PageController _controller = PageController();
  Timer? _autoPlayTimer;
  int _currentPage = 0;

  // Built once per screen mount so the shuffle order stays stable while the
  // user scrolls, instead of re-randomising on every rebuild.
  List<_PromoSlide>? _slides;

  @override
  void dispose() {
    _autoPlayTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  List<_PromoSlide> _buildSlides(List<Therapist> therapists) {
    final shuffled = List<Therapist>.from(therapists)..shuffle(Random());
    final slides = <_PromoSlide>[
      for (final t in shuffled.take(_maxTherapistSlides)) _TherapistSlide(t),
    ];
    // Drop the premium upsell roughly in the middle so it never feels like the
    // whole section is just a paywall.
    final insertAt = slides.isEmpty ? 0 : (slides.length / 2).floor();
    slides.insert(insertAt, const _PremiumSlide());
    return slides;
  }

  void _startAutoPlay(int slideCount) {
    _autoPlayTimer?.cancel();
    if (slideCount <= 1) return;
    _autoPlayTimer = Timer.periodic(_slideInterval, (_) {
      if (!mounted || !_controller.hasClients) return;
      final next = (_currentPage + 1) % slideCount;
      _controller.animateToPage(
        next,
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeInOut,
      );
    });
  }

  void _openTherapist(Therapist therapist) {
    ref.read(selectedTherapistProvider.notifier).state = therapist;
    context.push(AppRoutes.therapistProfile);
  }

  void _openPremium() => context.push(AppRoutes.subscription);

  @override
  Widget build(BuildContext context) {
    final therapists = ref.watch(therapistProvider).therapists;
    if (therapists.isEmpty) return const SizedBox.shrink();

    final s = ref.watch(stringsProvider);
    final langCode = ref.watch(languageProvider).language.code;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final slides = _slides ??= _buildSlides(therapists);
    if (slides.isEmpty) return const SizedBox.shrink();

    // Kick off auto-play after the first frame so PageController is attached.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_autoPlayTimer == null) _startAutoPlay(slides.length);
    });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppTheme.spacingXl,
          ),
          child: Text(
            s.featuredForYou,
            style: AppTypography.headingSmall.copyWith(
              color: isDark ? AppColors.textLight : AppColors.textDark,
            ),
          ),
        ),
        const SizedBox(height: AppTheme.spacingMd),
        SizedBox(
          height: 192,
          child: PageView.builder(
            controller: _controller,
            itemCount: slides.length,
            onPageChanged: (i) => setState(() => _currentPage = i),
            itemBuilder: (context, index) {
              final slide = slides[index];
              return Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppTheme.spacingXl,
                  vertical: 2,
                ),
                child: switch (slide) {
                  _TherapistSlide(:final therapist) => PromoTherapistCard(
                      therapist: therapist,
                      langCode: langCode,
                      strings: s,
                      ctaLabel: s.promoBookCta,
                      tagLabel: s.promoTherapistTag,
                      onTap: () => _openTherapist(therapist),
                    ),
                  _PremiumSlide() => PromoPremiumCard(
                      title: s.promoPremiumTitle,
                      subtitle: s.promoPremiumSubtitle,
                      ctaLabel: s.upgradeToPremium,
                      onTap: _openPremium,
                    ),
                },
              );
            },
          ),
        ),
        const SizedBox(height: AppTheme.spacingMd),
        _DotsIndicator(count: slides.length, current: _currentPage),
      ],
    );
  }
}

class _DotsIndicator extends StatelessWidget {
  final int count;
  final int current;

  const _DotsIndicator({required this.count, required this.current});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < count; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            margin: const EdgeInsets.symmetric(horizontal: 3),
            width: i == current ? 22 : 7,
            height: 7,
            decoration: BoxDecoration(
              color: i == current
                  ? AppColors.primary
                  : AppColors.primary.withValues(alpha: 0.24),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
      ],
    );
  }
}
