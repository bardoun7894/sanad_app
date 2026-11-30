import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import '../../../core/config/store_profile.dart';
import '../../../core/l10n/language_provider.dart';
import '../../../core/services/sanad_sound_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/soft_glass_tokens.dart';
import '../../../core/widgets/glass_card.dart';
import '../../gamification/models/monthly_gamification_models.dart';
import '../../gamification/widgets/badge_avatar_frame.dart';
import '../models/post.dart';
import '../services/community_safety_service.dart';
import 'content_safety_menu.dart';
import 'reaction_picker_pill.dart';

/// Soft-Glass Facebook-style community post card (zero emojis).
/// Supports both member text posts and verified official Sanad Therapy posts
/// with images, 6 zero-emoji SVG reactions, and BadgeAvatarFrame rings.
class PostCard extends ConsumerStatefulWidget {
  final Post post;
  final Function(ReactionType) onReaction;
  final VoidCallback onBookmark;
  final VoidCallback onComment;
  final VoidCallback? onTap;

  const PostCard({
    super.key,
    required this.post,
    required this.onReaction,
    required this.onBookmark,
    required this.onComment,
    this.onTap,
  });

  @override
  ConsumerState<PostCard> createState() => _PostCardState();
}

class _PostCardState extends ConsumerState<PostCard> {
  bool _showReactionPicker = false;

  String _formatTime(DateTime dateTime, S s) {
    final now = DateTime.now();
    final diff = now.difference(dateTime);
    if (diff.inMinutes < 1) return s.justNow;
    if (diff.inMinutes < 60) return '${diff.inMinutes}${s.minutesAgo}';
    if (diff.inHours < 24) return '${diff.inHours}${s.hoursAgo}';
    if (diff.inDays < 7) return '${diff.inDays}${s.daysAgo}';
    return '${dateTime.day}/${dateTime.month}/${dateTime.year}';
  }

  void _openImageViewer(BuildContext context, String url) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black87,
      builder: (ctx) => GestureDetector(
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
    );
  }

  @override
  Widget build(BuildContext context) {
    final post = widget.post;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tokens = SoftGlassTokens.of(context);
    final s = ref.watch(stringsProvider);
    final isArabic = ref.watch(languageProvider).language == AppLanguage.arabic;

    final primaryText = isDark ? Colors.white : const Color(0xFF0F2933);
    final secondaryText = isDark ? Colors.white70 : const Color(0xFF4F6B75);
    final categoryColor = PostCategoryData.getColor(post.category);
    final categoryIconColor = PostCategoryData.getIconColor(post.category);

    final officialDisplayName = isAppleCoachingBuild
        ? (isArabic ? 'سند لايف كوتش' : 'Sanad Life Coach')
        : (isArabic ? 'سند ثيرابي' : 'Sanad Therapy');

    final primaryReaction = post.userReactions.isNotEmpty
        ? post.userReactions.first
        : null;

    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 14),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          GlassCard(
            padding: EdgeInsets.zero,
            borderColor: post.isOfficial
                ? tokens.tealPrimary.withValues(alpha: 0.45)
                : null,
            onTap: () {
              if (_showReactionPicker) {
                setState(() => _showReactionPicker = false);
                return;
              }
              widget.onTap?.call();
            },
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 12, 8),
                  child: Row(
                    children: [
                      _buildAvatar(post, tokens, isDark),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    post.isOfficial
                                        ? officialDisplayName
                                        : (post.author.isAnonymous
                                              ? s.anonymous
                                              : post.author.displayName),
                                    style: AppTypography.labelLarge.copyWith(
                                      color: primaryText,
                                      fontWeight: FontWeight.w700,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (post.isOfficial) ...[
                                  const SizedBox(width: 5),
                                  Icon(
                                    Icons.verified_rounded,
                                    size: 16,
                                    color: tokens.tealPrimary,
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 2),
                            Row(
                              children: [
                                Text(
                                  _formatTime(post.createdAt, s),
                                  style: AppTypography.caption.copyWith(
                                    color: secondaryText,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: categoryColor.withValues(
                                      alpha: 0.14,
                                    ),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    PostCategoryData.getLabel(
                                      post.category,
                                      strings: s,
                                    ),
                                    style: AppTypography.caption.copyWith(
                                      color: categoryIconColor,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      if (!post.isOfficial)
                        ContentSafetyMenu(
                          targetType: ReportTargetType.post,
                          postId: post.id,
                          authorId: post.author.id,
                        )
                      else
                        IconButton(
                          icon: Icon(
                            post.isBookmarked
                                ? Icons.bookmark_rounded
                                : Icons.bookmark_border_rounded,
                            color: post.isBookmarked
                                ? tokens.tealPrimary
                                : secondaryText,
                            size: 20,
                          ),
                          onPressed: widget.onBookmark,
                        ),
                    ],
                  ),
                ),

                // Post text content
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                  child: Text(
                    post.content,
                    style: AppTypography.bodyMedium.copyWith(
                      color: primaryText,
                      height: 1.55,
                    ),
                  ),
                ),

                // Official-only Image with pinch-to-zoom viewer
                if (post.hasImage)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                    child: GestureDetector(
                      onTap: () => _openImageViewer(context, post.imageUrl!),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: AspectRatio(
                          aspectRatio: 16 / 10,
                          child: CachedNetworkImage(
                            imageUrl: post.imageUrl!,
                            fit: BoxFit.cover,
                            placeholder: (_, __) => Container(
                              color: tokens.tealPrimary.withValues(alpha: 0.08),
                              alignment: Alignment.center,
                              child: const CircularProgressIndicator(
                                strokeWidth: 2,
                              ),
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
                  ),

                // Stats summary row (Facebook-style stacked SVGs + comment count)
                if (post.totalReactions > 0 || post.commentCount > 0)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: Row(
                      children: [
                        ReactionSummaryBar(
                          reactions: post.reactions,
                          totalCount: post.totalReactions,
                        ),
                        const Spacer(),
                        if (post.commentCount > 0)
                          GestureDetector(
                            onTap: widget.onComment,
                            child: Text(
                              isArabic
                                  ? '${post.commentCount} تعليق'
                                  : '${post.commentCount} comments',
                              style: AppTypography.caption.copyWith(
                                color: secondaryText,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),

                Divider(height: 1, color: tokens.glassBorder),

                // Facebook-style Action Bar: React / Comment / Share
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  child: Row(
                    children: [
                      // React button (tap = quick like/toggle, long-press = 6-reaction pill)
                      Expanded(
                        child: GestureDetector(
                          onLongPress: () {
                            ref
                                .read(sanadSoundServiceProvider)
                                .play(SanadSoundCue.tap);
                            setState(
                              () => _showReactionPicker = !_showReactionPicker,
                            );
                          },
                          child: TextButton.icon(
                            onPressed: () {
                              if (_showReactionPicker) {
                                setState(() => _showReactionPicker = false);
                                return;
                              }
                              final target =
                                  primaryReaction ?? ReactionType.like;
                              ref
                                  .read(sanadSoundServiceProvider)
                                  .play(SanadSoundCue.reaction);
                              widget.onReaction(target);
                            },
                            icon: primaryReaction != null
                                ? ReactionSvgIcon(
                                    type: primaryReaction,
                                    size: 19,
                                  )
                                : Icon(
                                    Icons.thumb_up_outlined,
                                    size: 18,
                                    color: secondaryText,
                                  ),
                            label: Text(
                              primaryReaction != null
                                  ? ReactionData.getLabel(
                                      primaryReaction,
                                      isArabic: isArabic,
                                    )
                                  : (isArabic ? 'تفاعل' : 'React'),
                              style: AppTypography.caption.copyWith(
                                color: primaryReaction != null
                                    ? ReactionData.getColor(primaryReaction)
                                    : secondaryText,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                      // Comment button
                      Expanded(
                        child: TextButton.icon(
                          onPressed: () {
                            ref
                                .read(sanadSoundServiceProvider)
                                .play(SanadSoundCue.tap);
                            widget.onComment();
                          },
                          icon: Icon(
                            Icons.chat_bubble_outline_rounded,
                            size: 18,
                            color: secondaryText,
                          ),
                          label: Text(
                            isArabic ? 'تعليق' : 'Comment',
                            style: AppTypography.caption.copyWith(
                              color: secondaryText,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                      // Share button
                      Expanded(
                        child: TextButton.icon(
                          onPressed: () {
                            ref
                                .read(sanadSoundServiceProvider)
                                .play(SanadSoundCue.tap);
                            SharePlus.instance.share(
                              ShareParams(text: post.content),
                            );
                          },
                          icon: Icon(
                            Icons.share_outlined,
                            size: 18,
                            color: secondaryText,
                          ),
                          label: Text(
                            isArabic ? 'مشاركة' : 'Share',
                            style: AppTypography.caption.copyWith(
                              color: secondaryText,
                              fontWeight: FontWeight.w600,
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

          // Floating 6-reaction SVG pill (long-press trigger)
          if (_showReactionPicker)
            PositionedDirectional(
              bottom: 52,
              start: 12,
              child: ReactionPickerPill(
                userReactions: post.userReactions,
                isArabic: isArabic,
                onSelect: (type) {
                  setState(() => _showReactionPicker = false);
                  ref
                      .read(sanadSoundServiceProvider)
                      .play(SanadSoundCue.reaction);
                  widget.onReaction(type);
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildAvatar(Post post, SoftGlassTokens tokens, bool isDark) {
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
