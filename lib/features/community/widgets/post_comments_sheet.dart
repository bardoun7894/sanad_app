import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/config/store_profile.dart';
import '../../../core/l10n/language_provider.dart';
import '../../../core/services/sanad_sound_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/soft_glass_tokens.dart';
import '../../../core/widgets/login_prompt.dart';
import '../../auth/providers/auth_provider.dart';
import '../../gamification/widgets/badge_avatar_frame.dart';
import '../models/post.dart';
import '../providers/community_provider.dart';
import '../providers/community_safety_provider.dart';

/// Opens the instant (<50ms optimistic) comments bottom sheet for [post].
void showPostCommentsSheet(BuildContext context, Post post) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _PostCommentsSheet(post: post),
  );
}

class _PostCommentsSheet extends ConsumerStatefulWidget {
  final Post post;

  const _PostCommentsSheet({required this.post});

  @override
  ConsumerState<_PostCommentsSheet> createState() => _PostCommentsSheetState();
}

class _PostCommentsSheetState extends ConsumerState<_PostCommentsSheet> {
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent + 80,
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  Future<void> _submitComment() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;

    final user = ref.read(authProvider).user;
    if (user == null || user.isGuest) {
      final s = ref.read(stringsProvider);
      await showLoginPrompt(
        context,
        feature: s.commenting,
        description: s.loginToComment,
      );
      return;
    }

    if (!await ensureCommunityTermsAccepted(context, ref)) return;
    if (!mounted) return;

    _controller.clear();
    ref.read(sanadSoundServiceProvider).play(SanadSoundCue.comment);
    _scrollToBottom();

    await ref
        .read(communityProvider.notifier)
        .addComment(widget.post.id, text);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tokens = SoftGlassTokens.of(context);
    final isArabic = ref.watch(languageProvider).language == AppLanguage.arabic;
    final s = ref.watch(stringsProvider);
    final commentsAsync = ref.watch(postCommentsProvider(widget.post.id));
    final pending = ref.watch(
      communityProvider.select((st) => st.pendingCommentsFor(widget.post.id)),
    );

    final primaryText = isDark ? Colors.white : const Color(0xFF0F2933);
    final secondaryText = isDark ? Colors.white70 : const Color(0xFF4F6B75);

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: DraggableScrollableSheet(
        initialChildSize: 0.72,
        minChildSize: 0.45,
        maxChildSize: 0.94,
        expand: false,
        builder: (context, sheetScroll) {
          return Container(
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF101D24) : const Color(0xFFF6FAFB),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(28),
              ),
              border: Border.all(color: tokens.glassBorder),
            ),
            child: Column(
              children: [
                // Handle
                Container(
                  margin: const EdgeInsets.only(top: 10, bottom: 8),
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white24 : Colors.black12,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 6,
                  ),
                  child: Row(
                    children: [
                      Text(
                        isArabic ? 'التعليقات' : s.comments,
                        style: AppTypography.headingSmall.copyWith(
                          color: primaryText,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: Icon(Icons.close_rounded, color: secondaryText),
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: tokens.glassBorder),

                // Comments list
                Expanded(
                  child: commentsAsync.when(
                    data: (serverComments) {
                      final merged = mergeServerAndPendingComments(
                        serverComments,
                        pending,
                      );
                      if (merged.isEmpty) {
                        return Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              isArabic
                                  ? 'كن أول من يترك تعليقاً داعماً هنا.'
                                  : 'Be the first to leave a supportive comment.',
                              style: AppTypography.bodyMedium.copyWith(
                                color: secondaryText,
                              ),
                            ),
                          ),
                        );
                      }
                      return ListView.separated(
                        controller: _scrollController,
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                        itemCount: merged.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final comment = merged[index];
                          return _CommentTile(
                            comment: comment,
                            isArabic: isArabic,
                            onRetry: comment.failed
                                ? () => ref
                                    .read(communityProvider.notifier)
                                    .retryFailedComment(
                                      widget.post.id,
                                      comment,
                                    )
                                : null,
                          );
                        },
                      );
                    },
                    loading: () => const Center(
                      child: CircularProgressIndicator(),
                    ),
                    error: (e, _) => Center(
                      child: Text(
                        isArabic
                            ? 'تعذر تحميل التعليقات حالياً.'
                            : 'Unable to load comments right now.',
                        style: AppTypography.bodySmall.copyWith(
                          color: secondaryText,
                        ),
                      ),
                    ),
                  ),
                ),

                // Input bar
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                  decoration: BoxDecoration(
                    color: tokens.glassSurfaceElevated,
                    border: Border(top: BorderSide(color: tokens.glassBorder)),
                  ),
                  child: SafeArea(
                    top: false,
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _controller,
                            textInputAction: TextInputAction.send,
                            onSubmitted: (_) => _submitComment(),
                            minLines: 1,
                            maxLines: 3,
                            style: TextStyle(color: primaryText),
                            decoration: InputDecoration(
                              hintText: isArabic
                                  ? 'اكتب تعليقاً...'
                                  : 'Write a comment...',
                              hintStyle: TextStyle(color: secondaryText),
                              filled: true,
                              fillColor: isDark
                                  ? Colors.white.withValues(alpha: 0.06)
                                  : Colors.white,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 10,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(22),
                                borderSide: BorderSide(
                                  color: tokens.glassBorder,
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(22),
                                borderSide: BorderSide(
                                  color: tokens.glassBorder,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton.filled(
                          onPressed: _submitComment,
                          style: IconButton.styleFrom(
                            backgroundColor: tokens.tealPrimary,
                            foregroundColor: Colors.white,
                          ),
                          icon: const Icon(Icons.send_rounded, size: 19),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _CommentTile extends StatelessWidget {
  final Comment comment;
  final bool isArabic;
  final VoidCallback? onRetry;

  const _CommentTile({
    required this.comment,
    required this.isArabic,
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

    return Opacity(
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
                      if (comment.isPending)
                        Text(
                          isArabic ? 'جاري الإرسال...' : 'Sending...',
                          style: AppTypography.caption.copyWith(
                            color: secondaryText,
                            fontSize: 10,
                          ),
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
  }
}
