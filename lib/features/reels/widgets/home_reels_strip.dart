import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import '../../../core/l10n/language_provider.dart';
import '../../../core/services/sanad_sound_service.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/soft_glass_tokens.dart';
import '../../../core/widgets/glass_card.dart';
import '../../../routes/app_routes.dart';
import '../models/reel_item.dart';
import '../providers/reels_provider.dart';

/// Full-width Soft-Glass Sanad Reels showcase card placed in the Home screen's
/// media discovery section (above Blog / Podcast / Sanad Tube). Always renders
/// a single storefront card highlighting the latest uploaded Reel and its
/// description; tapping opens the full-screen vertical-swipe Reels player.
class HomeReelsStrip extends ConsumerWidget {
  final List<ReelItem>? reelsOverride;
  final void Function(ReelItem reel)? onOpenReel;
  final VoidCallback? onSeeAll;

  const HomeReelsStrip({
    super.key,
    this.reelsOverride,
    this.onOpenReel,
    this.onSeeAll,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (reelsOverride != null) {
      return _buildSection(context, ref, reelsOverride!);
    }

    final reelsAsync = ref.watch(publishedReelsProvider);
    return reelsAsync.when(
      loading: () => const SizedBox.shrink(),
      error: (_, _) => const SizedBox.shrink(),
      data: (reels) => _buildSection(context, ref, reels),
    );
  }

  void _handleOpenReel(BuildContext context, WidgetRef ref, ReelItem reel) {
    ref.read(sanadSoundServiceProvider).play(SanadSoundCue.tap);
    if (onOpenReel != null) {
      onOpenReel!(reel);
    } else {
      context.push('${AppRoutes.reels}?id=${reel.id}');
    }
  }

  Widget _buildSection(
    BuildContext context,
    WidgetRef ref,
    List<ReelItem> reels,
  ) {
    if (reels.isEmpty) return const SizedBox.shrink();

    final latestReel = reels.first;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tokens = SoftGlassTokens.of(context);
    final isAr = ref.watch(languageProvider).language == AppLanguage.arabic;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: tokens.tealPrimary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(11),
                ),
                padding: const EdgeInsets.all(7),
                child: SvgPicture.asset(
                  'assets/icons/soft_glass/reels.svg',
                  width: 20,
                  height: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isAr ? 'سند ريلز' : 'Sanad Reels',
                      style: AppTypography.headingSmall.copyWith(
                        color: isDark ? Colors.white : const Color(0xFF0F2933),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      isAr
                          ? 'مقاطع قصيرة هادئة للعافية اليومية'
                          : 'Short calm wellness clips',
                      style: AppTypography.caption.copyWith(
                        color: isDark
                            ? Colors.white70
                            : const Color(0xFF4F6B75),
                      ),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: () {
                  ref.read(sanadSoundServiceProvider).play(SanadSoundCue.tap);
                  if (onSeeAll != null) {
                    onSeeAll!();
                  } else {
                    context.push(AppRoutes.reels);
                  }
                },
                child: Text(
                  isAr ? 'عرض الكل' : 'See all',
                  style: AppTypography.labelMedium.copyWith(
                    color: tokens.tealPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: _FeaturedReelCard(
            reel: latestReel,
            isAr: isAr,
            isDark: isDark,
            onTap: () => _handleOpenReel(context, ref, latestReel),
          ),
        ),
      ],
    );
  }
}

class _FeaturedReelCard extends StatelessWidget {
  final ReelItem reel;
  final bool isAr;
  final bool isDark;
  final VoidCallback onTap;

  const _FeaturedReelCard({
    required this.reel,
    required this.isAr,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = SoftGlassTokens.of(context);
    final thumbUrl = reel.effectiveThumbnailUrl;
    final caption = reel
        .localizedCaption(context)
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    final primaryText = isDark ? Colors.white : const Color(0xFF0F2933);
    final secondaryText = isDark ? Colors.white70 : const Color(0xFF4F6B75);

    return GlassCard(
      padding: const EdgeInsets.all(12),
      borderRadius: 24,
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // 9:16 vertical preview thumbnail framed cleanly inside the card
          SizedBox(
            width: 94,
            height: 132,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (thumbUrl.isNotEmpty)
                    CachedNetworkImage(
                      imageUrl: thumbUrl,
                      fit: BoxFit.cover,
                      placeholder: (_, _) => DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: tokens.tealHeroGradient,
                        ),
                      ),
                      errorWidget: (_, _, _) => DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: tokens.tealHeroGradient,
                        ),
                      ),
                    )
                  else
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: tokens.tealHeroGradient,
                      ),
                    ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black.withValues(alpha: 0.10),
                          Colors.transparent,
                          Colors.black.withValues(alpha: 0.55),
                        ],
                      ),
                    ),
                  ),
                  Center(
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.30),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.72),
                          width: 1.2,
                        ),
                      ),
                      child: const Icon(
                        Icons.play_arrow_rounded,
                        color: Colors.white,
                        size: 22,
                      ),
                    ),
                  ),
                  PositionedDirectional(
                    bottom: 6,
                    end: 6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.56),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        reel.formattedDuration,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 14),
          // Editorial details & watch CTA
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: tokens.tealPrimary.withValues(alpha: 0.13),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.play_circle_outline_rounded,
                        size: 13,
                        color: tokens.tealPrimary,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          reel.localizedCategory(context),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.caption.copyWith(
                            color: tokens.tealPrimary,
                            fontWeight: FontWeight.w700,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  reel.localizedTitle(context),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.labelLarge.copyWith(
                    color: primaryText,
                    fontWeight: FontWeight.w800,
                    height: 1.32,
                  ),
                ),
                if (caption.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    caption,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.caption.copyWith(
                      color: secondaryText,
                      height: 1.35,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        gradient: tokens.tealHeroGradient,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.play_arrow_rounded,
                            color: Colors.white,
                            size: 16,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            isAr ? 'شاهد الآن' : 'Watch Now',
                            style: AppTypography.caption.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
