import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import '../../../core/services/sanad_sound_service.dart';
import '../../../core/theme/app_typography.dart';
import '../models/post.dart';
import 'post_card_interactions.dart';
import 'reaction_picker_pill.dart';

/// Facebook-style community post action bar (React / Comment / Share) with
/// elastic reaction pop animation while keeping exact Soft-Glass styling.
class PostCardActionBar extends ConsumerWidget {
  final Post post;
  final ReactionType? primaryReaction;
  final bool isArabic;
  final Color secondaryText;
  final bool showReactionPicker;
  final Animation<double> reactionPopScale;
  final VoidCallback onTogglePicker;
  final VoidCallback onDismissPicker;
  final ValueChanged<ReactionType> onQuickReaction;
  final VoidCallback onComment;

  const PostCardActionBar({
    super.key,
    required this.post,
    required this.primaryReaction,
    required this.isArabic,
    required this.secondaryText,
    required this.showReactionPicker,
    required this.reactionPopScale,
    required this.onTogglePicker,
    required this.onDismissPicker,
    required this.onQuickReaction,
    required this.onComment,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        children: [
          // React button (tap = quick like/toggle, long-press = 6-reaction pill)
          Expanded(
            child: TactileActionScale(
              child: GestureDetector(
                onLongPress: () {
                  HapticFeedback.mediumImpact();
                  ref
                      .read(sanadSoundServiceProvider)
                      .play(SanadSoundCue.tap);
                  onTogglePicker();
                },
                child: TextButton.icon(
                  onPressed: () {
                    if (showReactionPicker) {
                      onDismissPicker();
                      return;
                    }
                    HapticFeedback.lightImpact();
                    final target = primaryReaction ?? ReactionType.like;
                    ref
                        .read(sanadSoundServiceProvider)
                        .play(SanadSoundCue.reaction);
                    onQuickReaction(target);
                  },
                  icon: ScaleTransition(
                    scale: reactionPopScale,
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 180),
                      transitionBuilder: (child, anim) =>
                          ScaleTransition(scale: anim, child: child),
                      child: primaryReaction != null
                          ? ReactionSvgIcon(
                              key: ValueKey<ReactionType>(primaryReaction!),
                              type: primaryReaction!,
                              size: 19,
                            )
                          : Icon(
                              Icons.thumb_up_outlined,
                              key: const ValueKey<String>('none'),
                              size: 18,
                              color: secondaryText,
                            ),
                    ),
                  ),
                  label: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 160),
                    child: Text(
                      primaryReaction != null
                          ? ReactionData.getLabel(
                              primaryReaction!,
                              isArabic: isArabic,
                            )
                          : (isArabic ? 'تفاعل' : 'React'),
                      key: ValueKey<String>(
                        primaryReaction?.name ?? 'react',
                      ),
                      style: AppTypography.caption.copyWith(
                        color: primaryReaction != null
                            ? ReactionData.getColor(primaryReaction!)
                            : secondaryText,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          // Comment button
          Expanded(
            child: TactileActionScale(
              child: TextButton.icon(
                onPressed: () {
                  if (showReactionPicker) onDismissPicker();
                  HapticFeedback.selectionClick();
                  ref
                      .read(sanadSoundServiceProvider)
                      .play(SanadSoundCue.tap);
                  onComment();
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
          ),
          // Share button
          Expanded(
            child: TactileActionScale(
              child: TextButton.icon(
                onPressed: () {
                  if (showReactionPicker) onDismissPicker();
                  HapticFeedback.selectionClick();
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
          ),
        ],
      ),
    );
  }
}
