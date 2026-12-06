import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/l10n/language_provider.dart';
import '../../../core/services/sanad_sound_service.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/soft_glass_tokens.dart';
import '../../../core/widgets/login_prompt.dart';
import '../../auth/providers/auth_provider.dart';
import '../models/post.dart';
import '../providers/community_provider.dart';
import '../providers/community_safety_provider.dart';
import 'comment_tile.dart';
import 'post_card_interactions.dart';

/// Opens the instant (<50ms optimistic) Facebook-style comments bottom sheet for [post].
void showPostCommentsSheet(BuildContext context, Post post) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    isDismissible: true,
    enableDrag: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    barrierColor: kCommunitySheetBarrierColor,
    sheetAnimationStyle: kCommunitySheetAnimationStyle,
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
  final FocusNode _inputFocusNode = FocusNode();
  final DraggableScrollableController _sheetController =
      DraggableScrollableController();
  ScrollController? _activeScrollController;
  final Set<String> _knownCommentKeys = <String>{};
  bool _seededInitialComments = false;

  @override
  void initState() {
    super.initState();
    _inputFocusNode.addListener(_onInputFocusChanged);
  }

  @override
  void dispose() {
    _inputFocusNode.removeListener(_onInputFocusChanged);
    _inputFocusNode.dispose();
    _controller.dispose();
    _sheetController.dispose();
    super.dispose();
  }

  void _onInputFocusChanged() {
    if (!_inputFocusNode.hasFocus) return;
    if (_sheetController.isAttached && _sheetController.size < 0.88) {
      _sheetController.animateTo(
        0.94,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    }
    Future<void>.delayed(const Duration(milliseconds: 160), () {
      if (mounted) _scrollToBottom();
    });
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final scroll = _activeScrollController;
      if (scroll == null || !scroll.hasClients) return;
      final target = scroll.position.maxScrollExtent;
      if (target <= 0) return;
      scroll.animateTo(
        target,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    });
  }

  String _commentIdentity(Comment comment) =>
      comment.clientTempId ?? comment.id;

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

    HapticFeedback.lightImpact();
    _controller.clear();
    ref.read(sanadSoundServiceProvider).play(SanadSoundCue.comment);
    _scrollToBottom();

    await ref
        .read(communityProvider.notifier)
        .addComment(widget.post.id, text);
  }

  Widget _buildDraggablePlaceholder(ScrollController sheetScroll, Widget child) {
    return CustomScrollView(
      controller: sheetScroll,
      physics: const AlwaysScrollableScrollPhysics(
        parent: BouncingScrollPhysics(),
      ),
      slivers: [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(child: child),
        ),
      ],
    );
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
    final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;

    final primaryText = isDark ? Colors.white : const Color(0xFF0F2933);
    final secondaryText = isDark ? Colors.white70 : const Color(0xFF4F6B75);

    return DraggableScrollableSheet(
      controller: _sheetController,
      initialChildSize: 0.72,
      minChildSize: 0.50,
      maxChildSize: 0.94,
      snap: true,
      snapSizes: const [0.72, 0.94],
      expand: false,
      builder: (context, sheetScroll) {
        _activeScrollController = sheetScroll;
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
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        Navigator.of(context).pop();
                      },
                      icon: Icon(Icons.close_rounded, color: secondaryText),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: tokens.glassBorder),

              // Comments list (directly bound to sheetScroll for smooth drag-to-dismiss)
              Expanded(
                child: commentsAsync.when(
                  data: (serverComments) {
                    final merged = mergeServerAndPendingComments(
                      serverComments,
                      pending,
                    );
                    if (!_seededInitialComments) {
                      _seededInitialComments = true;
                      for (final c in merged) {
                        _knownCommentKeys.add(_commentIdentity(c));
                      }
                    }
                    if (merged.isEmpty) {
                      return _buildDraggablePlaceholder(
                        sheetScroll,
                        Padding(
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
                      controller: sheetScroll,
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      physics: const AlwaysScrollableScrollPhysics(
                        parent: BouncingScrollPhysics(),
                      ),
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                      itemCount: merged.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final comment = merged[index];
                        final keyId = _commentIdentity(comment);
                        final isFresh = !_knownCommentKeys.contains(keyId);
                        if (isFresh) {
                          _knownCommentKeys.add(keyId);
                        }
                        return CommunityCommentTile(
                          key: ValueKey<String>(keyId),
                          comment: comment,
                          isArabic: isArabic,
                          animateEntrance: isFresh,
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
                  loading: () => _buildDraggablePlaceholder(
                    sheetScroll,
                    const CircularProgressIndicator(),
                  ),
                  error: (e, _) => _buildDraggablePlaceholder(
                    sheetScroll,
                    Text(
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

              // Pinned input bar gliding cleanly above keyboard without sheet jumps
              Padding(
                padding: EdgeInsets.only(bottom: keyboardInset),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                  decoration: BoxDecoration(
                    color: tokens.glassSurfaceElevated,
                    border: Border(top: BorderSide(color: tokens.glassBorder)),
                  ),
                  child: SafeArea(
                    top: false,
                    bottom: keyboardInset == 0,
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _controller,
                            focusNode: _inputFocusNode,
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
                        TactileActionScale(
                          child: IconButton.filled(
                            onPressed: _submitComment,
                            style: IconButton.styleFrom(
                              backgroundColor: tokens.tealPrimary,
                              foregroundColor: Colors.white,
                            ),
                            icon: const Icon(Icons.send_rounded, size: 19),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
