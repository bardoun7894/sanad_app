import 'package:flutter/gestures.dart';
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
import 'facebook_sheet_route.dart';
import 'post_card_interactions.dart';
import 'reaction_picker_pill.dart';

/// Exposed test keys for verifying smooth Facebook-style sheet interactions.
const Key kCommentsSheetSurfaceKey = ValueKey<String>('comments_sheet_surface');
const Key kCommentsSheetHeaderKey = ValueKey<String>('comments_sheet_header');

/// Opens the instant (<50ms optimistic) Facebook-style comments bottom sheet
/// with 1:1 drag-to-dismiss, drag-coupled backdrop dim, and zero-jump keyboard.
Future<void> showPostCommentsSheet(BuildContext context, Post post) {
  return Navigator.of(context).push<void>(
    FacebookDragSheetRoute(
      builder: (_, onDragDelta, onDragEnd) => _PostCommentsSheet(
        post: post,
        onDragDelta: onDragDelta,
        onDragEnd: onDragEnd,
      ),
    ),
  );
}

class _PostCommentsSheet extends ConsumerStatefulWidget {
  final Post post;
  final ValueChanged<double> onDragDelta;
  final ValueChanged<double> onDragEnd;

  const _PostCommentsSheet({
    required this.post,
    required this.onDragDelta,
    required this.onDragEnd,
  });

  @override
  ConsumerState<_PostCommentsSheet> createState() => _PostCommentsSheetState();
}

class _PostCommentsSheetState extends ConsumerState<_PostCommentsSheet> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _inputFocusNode = FocusNode();
  final ScrollController _scrollController = ScrollController();
  final Set<String> _knownCommentKeys = <String>{};
  bool _seededInitialComments = false;

  // Pointer tracking for seamless list-top pull-down-to-dismiss
  bool _pullingSheetFromList = false;
  VelocityTracker? _listVelocityTracker;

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
    _scrollController.dispose();
    super.dispose();
  }

  void _onInputFocusChanged() {
    if (!_inputFocusNode.hasFocus) return;
    Future<void>.delayed(const Duration(milliseconds: 180), () {
      if (mounted) _scrollToBottom();
    });
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      final target = _scrollController.position.maxScrollExtent;
      if (target <= 0) return;
      _scrollController.animateTo(
        target,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
      );
    });
  }

  void _handleListPointerDown(PointerDownEvent event) {
    _pullingSheetFromList = false;
    _listVelocityTracker = VelocityTracker.withKind(event.kind);
    _listVelocityTracker?.addPosition(event.timeStamp, event.position);
  }

  void _handleListPointerMove(PointerMoveEvent event) {
    _listVelocityTracker?.addPosition(event.timeStamp, event.position);
    final dy = event.delta.dy;
    final dx = event.delta.dx;

    if (_pullingSheetFromList) {
      widget.onDragDelta(dy);
      if (_scrollController.hasClients && _scrollController.offset != 0.0) {
        _scrollController.jumpTo(0.0);
      }
      return;
    }

    final atTop =
        !_scrollController.hasClients || _scrollController.offset <= 0.5;
    if (atTop && dy > 0 && dy.abs() > dx.abs()) {
      _pullingSheetFromList = true;
      widget.onDragDelta(dy);
      if (_scrollController.hasClients && _scrollController.offset != 0.0) {
        _scrollController.jumpTo(0.0);
      }
    }
  }

  void _handleListPointerEnd() {
    if (_pullingSheetFromList) {
      final vy = _listVelocityTracker?.getVelocity().pixelsPerSecond.dy ?? 0.0;
      _pullingSheetFromList = false;
      widget.onDragEnd(vy);
    }
    _listVelocityTracker = null;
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

  Widget _buildScrollablePlaceholder(Widget child) {
    return CustomScrollView(
      controller: _scrollController,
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
    final livePost = ref.watch(
      communityProvider.select((st) {
        for (final p in st.posts) {
          if (p.id == widget.post.id) return p;
        }
        return widget.post;
      }),
    );
    final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;

    final primaryText = isDark ? Colors.white : const Color(0xFF0F2933);
    final secondaryText = isDark ? Colors.white70 : const Color(0xFF4F6B75);

    return Container(
      key: kCommentsSheetSurfaceKey,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF101D24) : const Color(0xFFF6FAFB),
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(28),
        ),
        border: Border.all(color: tokens.glassBorder),
      ),
      child: Column(
        children: [
          // Unified drag-to-dismiss handle + header bar
          GestureDetector(
            key: kCommentsSheetHeaderKey,
            behavior: HitTestBehavior.opaque,
            onVerticalDragUpdate: (details) =>
                widget.onDragDelta(details.delta.dy),
            onVerticalDragEnd: (details) =>
                widget.onDragEnd(details.primaryVelocity ?? 0.0),
            onVerticalDragCancel: () => widget.onDragEnd(0.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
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
                      if (livePost.totalReactions > 0) ...[
                        const SizedBox(width: 12),
                        ReactionSummaryBar(
                          reactions: livePost.reactions,
                          totalCount: livePost.totalReactions,
                        ),
                      ],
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
              ],
            ),
          ),

          // Comments list with seamless list-top pull-down-to-dismiss
          Expanded(
            child: Listener(
              onPointerDown: _handleListPointerDown,
              onPointerMove: _handleListPointerMove,
              onPointerUp: (_) => _handleListPointerEnd(),
              onPointerCancel: (_) => _handleListPointerEnd(),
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
                    return _buildScrollablePlaceholder(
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
                    controller: _scrollController,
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
                loading: () => _buildScrollablePlaceholder(
                  const CircularProgressIndicator(),
                ),
                error: (e, _) => _buildScrollablePlaceholder(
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
          ),

          // Pinned input bar gliding smoothly frame-for-frame above keyboard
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
  }
}
