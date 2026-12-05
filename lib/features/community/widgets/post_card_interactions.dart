import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/soft_glass_tokens.dart';
import '../../gamification/models/monthly_gamification_models.dart';
import '../../gamification/widgets/badge_avatar_frame.dart';
import '../models/post.dart';

/// Shared Facebook-style smooth bottom sheet transition for community modals.
const AnimationStyle kCommunitySheetAnimationStyle = AnimationStyle(
  duration: Duration(milliseconds: 340),
  reverseDuration: Duration(milliseconds: 260),
  curve: Curves.easeOutCubic,
  reverseCurve: Curves.easeInCubic,
);

/// Gradual dim barrier that keeps the underlying post clearly visible.
final Color kCommunitySheetBarrierColor = Colors.black.withValues(alpha: 0.48);

/// Opens a post image in a smooth fade + scale pinch-to-zoom lightbox.
void showPostImageViewer(BuildContext context, String url) {
  showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: Colors.black.withValues(alpha: 0.88),
    transitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (ctx, _, __) => GestureDetector(
      onTap: () => Navigator.of(ctx).pop(),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Stack(
          children: [
            Center(
              child: InteractiveViewer(
                minScale: 0.8,
                maxScale: 4.0,
                child: CachedNetworkImage(
                  imageUrl: url,
                  fit: BoxFit.contain,
                ),
              ),
            ),
            PositionedDirectional(
              top: 48,
              end: 20,
              child: IconButton.filled(
                onPressed: () => Navigator.of(ctx).pop(),
                style: IconButton.styleFrom(
                  backgroundColor: Colors.black54,
                  foregroundColor: Colors.white,
                ),
                icon: const Icon(Icons.close_rounded),
              ),
            ),
          ],
        ),
      ),
    ),
    transitionBuilder: (ctx, animation, _, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.94, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
  );
}

/// Subtle tactile press micro-scale without altering layout or styling.
class TactileActionScale extends StatefulWidget {
  final Widget child;

  const TactileActionScale({super.key, required this.child});

  @override
  State<TactileActionScale> createState() => _TactileActionScaleState();
}

class _TactileActionScaleState extends State<TactileActionScale> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _setPressed(true),
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false),
      child: AnimatedScale(
        scale: _pressed ? 0.95 : 1.0,
        duration: const Duration(milliseconds: 90),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

/// Community post author avatar (official Sanad badge or member avatar ring).
class PostAuthorAvatar extends StatelessWidget {
  final Post post;
  final SoftGlassTokens tokens;
  final bool isDark;

  const PostAuthorAvatar({
    super.key,
    required this.post,
    required this.tokens,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    if (post.isOfficial) {
      return Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            colors: [tokens.tealPrimary, tokens.tealDeep],
          ),
        ),
        child: const Icon(
          Icons.spa_rounded,
          color: Colors.white,
          size: 22,
        ),
      );
    }

    final inner = Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        color: isDark
            ? AppColors.primary.withValues(alpha: 0.2)
            : AppColors.softBlue,
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: post.author.isAnonymous
          ? Icon(
              Icons.person_outline_rounded,
              color: tokens.tealPrimary,
              size: 22,
            )
          : Text(
              post.author.displayName.isEmpty
                  ? '?'
                  : post.author.displayName[0].toUpperCase(),
              style: AppTypography.headingSmall.copyWith(
                color: tokens.tealDeep,
              ),
            ),
    );

    if (post.author.isAnonymous ||
        post.author.badgeTier == MonthlyBadgeTier.none) {
      return inner;
    }

    return BadgeAvatarFrame(
      tier: post.author.badgeTier,
      size: 42,
      showClasp: true,
      enableSheen: false,
      child: inner,
    );
  }
}

/// Official post image preview with smooth lightbox tap-to-zoom.
class PostImageAttachment extends StatelessWidget {
  final String imageUrl;
  final SoftGlassTokens tokens;
  final Color secondaryText;

  const PostImageAttachment({
    super.key,
    required this.imageUrl,
    required this.tokens,
    required this.secondaryText,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
      child: GestureDetector(
        onTap: () => showPostImageViewer(context, imageUrl),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: AspectRatio(
            aspectRatio: 16 / 10,
            child: CachedNetworkImage(
              imageUrl: imageUrl,
              fit: BoxFit.cover,
              placeholder: (_, __) => Container(
                color: tokens.tealPrimary.withValues(alpha: 0.08),
                alignment: Alignment.center,
                child: const CircularProgressIndicator(strokeWidth: 2),
              ),
              errorWidget: (_, __, ___) => Container(
                color: tokens.tealPrimary.withValues(alpha: 0.08),
                alignment: Alignment.center,
                child: Icon(
                  Icons.image_not_supported_outlined,
                  color: secondaryText,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
