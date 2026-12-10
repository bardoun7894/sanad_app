import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/config/store_profile.dart';
import '../../../core/l10n/language_provider.dart';
import '../../../core/services/sanad_sound_service.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/soft_glass_tokens.dart';
import '../../../core/widgets/glass_card.dart';
import '../models/post.dart';
import '../services/community_safety_service.dart';
import 'content_safety_menu.dart';
import 'post_card_action_bar.dart';
import 'post_card_interactions.dart';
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
  final ValueNotifier<String?>? activeReactionPickerPostId;

  const PostCard({
    super.key,
    required this.post,
    required this.onReaction,
    required this.onBookmark,
    required this.onComment,
    this.onTap,
    this.activeReactionPickerPostId,
  });

  @override
  ConsumerState<PostCard> createState() => _PostCardState();
}

class _PostCardState extends ConsumerState<PostCard>
    with SingleTickerProviderStateMixin {
  bool _localShowReactionPicker = false;
  late final AnimationController _reactionPopController;
  late final Animation<double> _reactionPopScale;

  bool get _showReactionPicker =>
      widget.activeReactionPickerPostId != null
      ? widget.activeReactionPickerPostId!.value == widget.post.id
      : _localShowReactionPicker;

  void _setShowReactionPicker(bool show) {
    final shared = widget.activeReactionPickerPostId;
    if (shared != null) {
      shared.value = show ? widget.post.id : null;
      return;
    }
    if (_localShowReactionPicker == show) return;
    setState(() => _localShowReactionPicker = show);
  }

  void _onSharedPickerChanged() {
    if (mounted) setState(() {});
  }

  void _triggerReactionPop() {
    _reactionPopController.forward(from: 0.0);
  }

  @override
  void initState() {
    super.initState();
    widget.activeReactionPickerPostId?.addListener(_onSharedPickerChanged);
    _reactionPopController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );
    _reactionPopScale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.0, end: 1.24).chain(
          CurveTween(curve: Curves.easeOutCubic),
        ),
        weight: 45,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.24, end: 1.0).chain(
          CurveTween(curve: Curves.easeOutBack),
        ),
        weight: 55,
      ),
    ]).animate(_reactionPopController);
  }

  @override
  void didUpdateWidget(covariant PostCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.activeReactionPickerPostId !=
        widget.activeReactionPickerPostId) {
      oldWidget.activeReactionPickerPostId?.removeListener(
        _onSharedPickerChanged,
      );
      widget.activeReactionPickerPostId?.addListener(_onSharedPickerChanged);
    }
  }

  @override
  void dispose() {
    widget.activeReactionPickerPostId?.removeListener(_onSharedPickerChanged);
    _reactionPopController.dispose();
    super.dispose();
  }

  String _formatTime(DateTime dateTime, S s) {
    final now = DateTime.now();
    final diff = now.difference(dateTime);
    if (diff.inMinutes < 1) return s.justNow;
    if (diff.inMinutes < 60) return '${diff.inMinutes}${s.minutesAgo}';
    if (diff.inHours < 24) return '${diff.inHours}${s.hoursAgo}';
    if (diff.inDays < 7) return '${diff.inDays}${s.daysAgo}';
    return '${dateTime.day}/${dateTime.month}/${dateTime.year}';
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
                _setShowReactionPicker(false);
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
                      PostAuthorAvatar(
                        post: post,
                        tokens: tokens,
                        isDark: isDark,
                      ),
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
                          icon: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 180),
                            transitionBuilder: (child, anim) =>
                                ScaleTransition(scale: anim, child: child),
                            child: Icon(
                              post.isBookmarked
                                  ? Icons.bookmark_rounded
                                  : Icons.bookmark_border_rounded,
                              key: ValueKey<bool>(post.isBookmarked),
                              color: post.isBookmarked
                                  ? tokens.tealPrimary
                                  : secondaryText,
                              size: 20,
                            ),
                          ),
                          onPressed: () {
                            HapticFeedback.lightImpact();
                            widget.onBookmark();
                          },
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
                  PostImageAttachment(
                    imageUrl: post.imageUrl!,
                    tokens: tokens,
                    secondaryText: secondaryText,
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
                            onTap: () {
                              HapticFeedback.selectionClick();
                              widget.onComment();
                            },
                            child: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 180),
                              transitionBuilder: (child, anim) =>
                                  FadeTransition(opacity: anim, child: child),
                              child: Text(
                                isArabic
                                    ? '${post.commentCount} تعليق'
                                    : '${post.commentCount} comments',
                                key: ValueKey<int>(post.commentCount),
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

                Divider(height: 1, color: tokens.glassBorder),

                // Facebook-style Action Bar: React / Comment / Share
                PostCardActionBar(
                  post: post,
                  primaryReaction: primaryReaction,
                  isArabic: isArabic,
                  secondaryText: secondaryText,
                  showReactionPicker: _showReactionPicker,
                  reactionPopScale: _reactionPopScale,
                  onTogglePicker: () =>
                      _setShowReactionPicker(!_showReactionPicker),
                  onDismissPicker: () => _setShowReactionPicker(false),
                  onQuickReaction: (target) {
                    _triggerReactionPop();
                    widget.onReaction(target);
                  },
                  onComment: widget.onComment,
                ),
              ],
            ),
          ),

          // Floating 6-reaction SVG pill (smooth scale + fade pop-in/out)
          PositionedDirectional(
            bottom: 52,
            start: 12,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              reverseDuration: const Duration(milliseconds: 160),
              switchInCurve: Curves.easeOutBack,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, anim) => FadeTransition(
                opacity: anim,
                child: ScaleTransition(
                  scale: Tween<double>(begin: 0.88, end: 1.0).animate(anim),
                  alignment: isArabic
                      ? Alignment.bottomRight
                      : Alignment.bottomLeft,
                  child: child,
                ),
              ),
              child: _showReactionPicker
                  ? ReactionPickerPill(
                      key: const ValueKey<String>('reaction_picker'),
                      userReactions: post.userReactions,
                      isArabic: isArabic,
                      onSelect: (type) {
                        HapticFeedback.lightImpact();
                        _setShowReactionPicker(false);
                        _triggerReactionPop();
                        ref
                            .read(sanadSoundServiceProvider)
                            .play(SanadSoundCue.reaction);
                        widget.onReaction(type);
                      },
                    )
                  : const SizedBox.shrink(
                      key: ValueKey<String>('reaction_picker_hidden'),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
