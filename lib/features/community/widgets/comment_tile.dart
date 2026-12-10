import 'package:flutter/material.dart';
import '../../../core/config/store_profile.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/soft_glass_tokens.dart';
import '../../gamification/widgets/badge_avatar_frame.dart';
import '../models/post.dart';

/// Renders a single community comment tile with smooth pending opacity
/// and optional subtle slide+fade entrance for newly submitted comments.
class CommunityCommentTile extends StatelessWidget {
  final Comment comment;
  final bool isArabic;
  final bool animateEntrance;
  final VoidCallback? onRetry;

  const CommunityCommentTile({
    super.key,
    required this.comment,
    required this.isArabic,
    this.animateEntrance = false,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tokens = SoftGlassTokens.of(context);
    final isOfficial = comment.isOfficialReply;
    final primaryText = isDark ? Colors.white : const Color(0xFF0F2933);
    final secondaryText = isDark ? Colors.white70 : const Color(0xFF4F6B75);

    final officialName = isAppleCoachingBuild
        ? (isArabic ? 'سند لايف كوتش' : 'Sanad Life Coach')
        : (isArabic ? 'سند ثيرابي' : 'Sanad Therapy');

    final avatar = CircleAvatar(
      radius: 17,
      backgroundColor: isOfficial
          ? tokens.tealPrimary
          : tokens.tealPrimary.withValues(alpha: 0.14),
      child: isOfficial
          ? const Icon(Icons.verified_rounded, size: 18, color: Colors.white)
          : Text(
              comment.author.displayName.isNotEmpty
                  ? comment.author.displayName[0].toUpperCase()
                  : '?',
              style: TextStyle(
                color: tokens.tealDeep,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
    );

    final tile = AnimatedOpacity(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
      opacity: comment.isPending ? 0.78 : 1.0,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isOfficial
              ? tokens.tealPrimary.withValues(alpha: isDark ? 0.18 : 0.09)
              : tokens.glassSurface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isOfficial
                ? tokens.tealPrimary.withValues(alpha: 0.55)
                : tokens.glassBorder,
            width: isOfficial ? 1.3 : 1.0,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            BadgeAvatarFrame(
              tier: comment.author.badgeTier,
              size: 34,
              showClasp: false,
              enableSheen: false,
              child: avatar,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          isOfficial
                              ? officialName
                              : comment.author.displayName,
                          style: AppTypography.labelMedium.copyWith(
                            color: isOfficial ? tokens.tealDeep : primaryText,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      if (isOfficial) ...[
                        const SizedBox(width: 5),
                        Icon(
                          Icons.verified_rounded,
                          size: 15,
                          color: tokens.tealPrimary,
                        ),
                      ],
                      const Spacer(),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 180),
                        child: comment.isPending
                            ? Text(
                                key: const ValueKey('sending'),
                                isArabic ? 'جاري الإرسال...' : 'Sending...',
                                style: AppTypography.caption.copyWith(
                                  color: secondaryText,
                                  fontSize: 10,
                                ),
                              )
                            : const SizedBox.shrink(key: ValueKey('sent')),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    comment.content,
                    style: AppTypography.bodySmall.copyWith(
                      color: primaryText,
                      height: 1.45,
                    ),
                  ),
                  if (comment.failed && onRetry != null) ...[
                    const SizedBox(height: 6),
                    InkWell(
                      onTap: onRetry,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.refresh_rounded,
                            size: 14,
                            color: AppColors.error,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            isArabic
                                ? 'فشل الإرسال — اضغط لإعادة المحاولة'
                                : 'Failed — Tap to retry',
                            style: AppTypography.caption.copyWith(
                              color: AppColors.error,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );

    if (!animateEntrance) return tile;

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, (1.0 - value) * 10),
          child: child,
        ),
      ),
      child: tile,
    );
  }
}
