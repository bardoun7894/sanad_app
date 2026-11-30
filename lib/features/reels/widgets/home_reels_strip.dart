import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import '../../../core/l10n/language_provider.dart';
import '../../../core/services/sanad_sound_service.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/soft_glass_tokens.dart';
import '../../../routes/app_routes.dart';
import '../models/reel_item.dart';
import '../providers/reels_provider.dart';

/// Horizontal Soft-Glass strip of 9:16 Sanad Reels cards placed on HomeScreen
/// below Daily Challenge & Mood Check-in. Collapses cleanly when empty.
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
      return _buildStrip(context, ref, reelsOverride!);
    }

    final reelsAsync = ref.watch(publishedReelsProvider);
    return reelsAsync.when(
      loading: () => const SizedBox.shrink(),
      error: (_, _) => const SizedBox.shrink(),
      data: (reels) => _buildStrip(context, ref, reels),
    );
  }

  Widget _buildStrip(
    BuildContext context,
    WidgetRef ref,
    List<ReelItem> reels,
  ) {
    if (reels.isEmpty) return const SizedBox.shrink();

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
                  'assets/icons/soft_glass/ic_reels.svg',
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
        SizedBox(
          height: 196,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 20),
            itemCount: reels.length > 10 ? 10 : reels.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final reel = reels[index];
              return _ReelThumbCard(
                reel: reel,
                onTap: () {
                  ref.read(sanadSoundServiceProvider).play(SanadSoundCue.tap);
                  if (onOpenReel != null) {
                    onOpenReel!(reel);
                  } else {
                    context.push('${AppRoutes.reels}?id=${reel.id}');
                  }
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

class _ReelThumbCard extends StatelessWidget {
  final ReelItem reel;
  final VoidCallback onTap;

  const _ReelThumbCard({required this.reel, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final tokens = SoftGlassTokens.of(context);
    final thumbUrl = reel.effectiveThumbnailUrl;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 118,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: tokens.glassBorder, width: 1.1),
          boxShadow: [
            BoxShadow(
              color: tokens.glassShadow,
              blurRadius: 12,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(19),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (thumbUrl.isNotEmpty)
                CachedNetworkImage(
                  imageUrl: thumbUrl,
                  fit: BoxFit.cover,
                  placeholder: (_, _) => Container(
                    decoration: BoxDecoration(
                      gradient: tokens.tealHeroGradient,
                    ),
                  ),
                  errorWidget: (_, _, _) => Container(
                    decoration: BoxDecoration(
                      gradient: tokens.tealHeroGradient,
                    ),
                  ),
                )
              else
                Container(
                  decoration: BoxDecoration(gradient: tokens.tealHeroGradient),
                ),

              // Scrim for crisp white caption legibility
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.14),
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.72),
                    ],
                  ),
                ),
              ),

              // Duration chip
              PositionedDirectional(
                top: 8,
                end: 8,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.48),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    reel.formattedDuration,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),

              // Center frosted play pill
              Center(
                child: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.28),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.65),
                    ),
                  ),
                  child: const Icon(
                    Icons.play_arrow_rounded,
                    color: Colors.white,
                    size: 24,
                  ),
                ),
              ),

              // Bottom title
              PositionedDirectional(
                start: 9,
                end: 9,
                bottom: 9,
                child: Text(
                  reel.localizedTitle(context),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.caption.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    height: 1.25,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
