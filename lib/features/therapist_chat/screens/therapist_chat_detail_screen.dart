import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../../../core/services/presence_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/l10n/language_provider.dart';
import '../../../core/services/zego_call_service.dart';
import '../../../core/utils/user_display_name.dart';
import '../models/therapist_chat.dart';
import '../models/therapist_message.dart';
import '../providers/therapist_chat_provider.dart';
import '../widgets/quick_reply_sheet.dart';
import '../widgets/session_timer.dart';
import '../services/therapist_chat_service.dart';
import '../../auth/providers/auth_provider.dart';

/// Chat detail screen for therapist-user conversation
class TherapistChatDetailScreen extends ConsumerStatefulWidget {
  final String chatId;
  final TherapistChatThread? initialThread;

  const TherapistChatDetailScreen({
    super.key,
    required this.chatId,
    this.initialThread,
  });

  @override
  ConsumerState<TherapistChatDetailScreen> createState() =>
      _TherapistChatDetailScreenState();
}

class _TherapistChatDetailScreenState
    extends ConsumerState<TherapistChatDetailScreen> {
  final _messageController = TextEditingController();
  final _scrollController = ScrollController();
  final _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    // Lazy-create safety net: if the user has an assigned therapist but the
    // chat thread doc was never written (e.g. partial failure at assignment
    // time), create it silently. NO welcome message — that is exclusively the
    // assignment provider's job.
    WidgetsBinding.instance.addPostFrameCallback((_) => _lazySeedChat());
  }

  Future<void> _lazySeedChat() async {
    final thread = widget.initialThread;
    if (thread == null) return; // no therapist context → nothing to seed

    final currentUser = ref.read(authProvider).user;
    if (currentUser == null) return;
    if (currentUser.assignedTherapistId != thread.therapistId) return;

    try {
      final chatService = TherapistChatService();
      final exists =
          await chatService.chatExists(thread.therapistId, currentUser.uid);
      if (!exists) {
        await chatService.getOrCreateChat(
          therapistId: thread.therapistId,
          userId: currentUser.uid,
          therapistName: thread.therapistName,
          therapistPhotoUrl: thread.therapistPhotoUrl,
          userName: thread.userName,
          userPhotoUrl: thread.userPhotoUrl,
          source: ChatSource.direct,
        );
      }
    } catch (e) {
      debugPrint('[ChatDetail] lazySeedChat failed: $e');
    }
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  /// Message being replied to, if the therapist long-pressed a bubble.
  MessageReply? _replyTo;

  /// Distance from the bottom (px) within which the reader still counts as
  /// "following" the conversation.
  static const double _nearBottomThreshold = 120;

  int _lastMessageCount = 0;

  bool get _isNearBottom {
    if (!_scrollController.hasClients) return true;
    final position = _scrollController.position;
    return position.maxScrollExtent - position.pixels <= _nearBottomThreshold;
  }

  /// Auto-scroll only when the message list actually grew AND the reader is
  /// already at the bottom. build() also reruns on every typing-indicator
  /// tick; scrolling unconditionally from there is what used to yank the list
  /// back down while the reader was looking at older messages.
  void _autoScrollOnNewMessages(int messageCount) {
    if (messageCount == _lastMessageCount) return;
    final grew = messageCount > _lastMessageCount;
    final isFirstLoad = _lastMessageCount == 0;
    _lastMessageCount = messageCount;
    if (grew && (isFirstLoad || _isNearBottom)) _scrollToBottom();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final messagesAsync = ref.watch(chatMessagesProvider(widget.chatId));
    final messages = messagesAsync.asData?.value;
    if (_replyTo != null &&
        messages != null &&
        !messages.any((message) => message.id == _replyTo!.messageId)) {
      _replyTo = null;
    }
    final typingAsync = ref.watch(typingStatusProvider(widget.chatId));
    final thread = widget.initialThread;
    final currentUser = ref.watch(authProvider).user;
    final participants = TherapistMessage.parseChatParticipants(
      widget.chatId,
      threadTherapistId: thread?.therapistId,
      threadUserId: thread?.userId,
    );
    final sessionParams = ChatSessionParams(
      chatId: widget.chatId,
      senderType: SenderType.therapist,
    );
    final sessionState = ref.watch(chatSessionProvider(sessionParams));
    final s = ref.watch(stringsProvider);

    return Scaffold(
      backgroundColor: isDark
          ? AppColors.backgroundDark
          : AppColors.backgroundLight,
      appBar: _buildAppBar(isDark, typingAsync, thread, currentUser, s),
      body: Column(
        children: [
          // Messages
          Expanded(
            child: messagesAsync.when(
              data: (messages) {
                _autoScrollOnNewMessages(messages.length);
                if (messages.isEmpty) {
                  return Center(child: Text(s.noMessagesYet));
                }
                return ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.all(16),
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final message = messages[index];
                    final effectiveSenderType = message.resolvedSenderType(
                      therapistId: participants?.therapistId,
                      userId: participants?.userId,
                    );
                    final showDate =
                        index == 0 ||
                        !_isSameDay(
                          messages[index - 1].timestamp,
                          message.timestamp,
                        );

                    return Column(
                      children: [
                        if (showDate) _buildDateSeparator(message.timestamp),
                        GestureDetector(
                          onLongPress: effectiveSenderType != SenderType.system
                              ? () => _startReply(
                                    message,
                                    effectiveSenderType: effectiveSenderType,
                                  )
                              : null,
                          child: _MessageBubble(
                            message: message,
                            effectiveSenderType: effectiveSenderType,
                            isFromTherapist:
                                effectiveSenderType == SenderType.therapist,
                            strings: s,
                          ),
                        ),
                      ],
                    );
                  },
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, stack) => Center(child: Text('Error: $error')),
            ),
          ),

          // Typing indicator
          typingAsync.maybeWhen(
            data: (typing) {
              if (typing.userTyping) {
                return _buildTypingIndicator(isDark);
              }
              return const SizedBox.shrink();
            },
            orElse: () => const SizedBox.shrink(),
          ),

          // Input bar
          if (_replyTo != null) _buildReplyPreview(isDark, s),
          _buildInputBar(isDark, sessionState, sessionParams, s),
        ],
      ),
    );
  }

  PreferredSizeWidget _buildAppBar(
    bool isDark,
    AsyncValue<TypingStatus> typingAsync,
    TherapistChatThread? thread,
    dynamic currentUser,
    S s,
  ) {
    return AppBar(
      backgroundColor: isDark ? AppColors.surfaceDark : Colors.white,
      elevation: 1,
      leading: IconButton(
        icon: Icon(
          Icons.arrow_back_ios_rounded,
          color: isDark ? Colors.white : AppColors.textPrimary,
        ),
        onPressed: () => Navigator.pop(context),
      ),
      titleSpacing: 0,
      title: _ChatHeaderTitle(
        chatId: widget.chatId,
        thread: thread,
        currentUser: currentUser,
        isDark: isDark,
        s: s,
        typingAsync: typingAsync,
        firestore: ref.read(therapistChatServiceProvider).firestore,
      ),
      actions: [
        // Audio call button — uses Zego built-in call invitation.
        // Target depends on who the viewer is — therapist calls patient,
        // patient calls therapist. Without this branch the patient would
        // try to call themselves.
        IconButton(
          icon: Icon(Icons.phone_rounded, color: Colors.white, size: 18),
          style: IconButton.styleFrom(
            backgroundColor: AppColors.success,
            padding: const EdgeInsets.all(8),
            minimumSize: const Size(36, 36),
            shape: const CircleBorder(),
          ),
          tooltip: 'Call',
          onPressed: () async {
            if (currentUser == null) return;

            final viewerIsTherapist = currentUser.isTherapist == true;

            // Prefer the cached thread, but fall back to splitting the chatId
            // so the call works even when the screen was pushed without a
            // thread (e.g. tapping a row from My Patients).
            final parts = widget.chatId.split('_');
            final chatTherapistId = parts.isNotEmpty ? parts.first : '';
            final chatUserId =
                parts.length >= 2 ? parts.sublist(1).join('_') : '';

            String targetUserId = viewerIsTherapist
                ? (thread?.userId.isNotEmpty == true
                    ? thread!.userId
                    : chatUserId)
                : (thread?.therapistId.isNotEmpty == true
                    ? thread!.therapistId
                    : chatTherapistId);

            if (targetUserId.isEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(s.failedToInitiateCall),
                  backgroundColor: Colors.red,
                ),
              );
              return;
            }

            // Resolve the counterparty's display name from the live doc so
            // the invitation card on the receiving device shows the right
            // caller. Best-effort — if it fails we fall back to whatever the
            // thread carried.
            String targetUserName = viewerIsTherapist
                ? (thread?.userName ?? '')
                : (thread?.therapistName ?? '');
            try {
              final col = viewerIsTherapist ? 'users' : 'therapists';
              final snap = await FirebaseFirestore.instance
                  .collection(col)
                  .doc(targetUserId)
                  .get();
              if (snap.exists) {
                final d = snap.data() ?? const {};
                final live = (d['display_name'] ??
                        d['name'] ??
                        d['full_name'] ??
                        '')
                    .toString();
                if (live.isNotEmpty) targetUserName = live;
              }
            } catch (_) {}

            final callerName = currentUser.displayName ??
                (viewerIsTherapist ? targetUserName : targetUserName);

            final result = await ZegoCallService.instance.sendCallInvitation(
              targetUserId: targetUserId,
              targetUserName: targetUserName,
              callerUserId: currentUser.uid,
              callerName: callerName,
              chatId: widget.chatId,
              locale: s.language.code,
            );

            if (!mounted) return;
            if (!result.ok) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    '${s.failedToInitiateCall}${result.error != null ? '\n${result.error}' : ''}',
                  ),
                  backgroundColor: Colors.red,
                  duration: const Duration(seconds: 6),
                ),
              );
            } else if (result.warning != null) {
              // The call went out, but the callee's device may not be
              // listening — say so rather than let it ring unexplained.
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(result.warning!),
                  backgroundColor: Colors.orange.shade800,
                  duration: const Duration(seconds: 6),
                ),
              );
            }
          },
        ),
        const SizedBox(width: 4),
        IconButton(
          icon: Icon(
            Icons.notification_important_rounded,
            color: Colors.red[400],
            size: 18,
          ),
          style: IconButton.styleFrom(
            backgroundColor: Colors.red.withValues(alpha: 0.10),
            padding: const EdgeInsets.all(8),
            minimumSize: const Size(36, 36),
            shape: const CircleBorder(),
          ),
          onPressed: () => _showEmergencyDialog(s),
          tooltip: s.reportEmergency,
        ),
        IconButton(
          icon: Icon(
            Icons.more_vert_rounded,
            size: 20,
            color: isDark
                ? Colors.white
                : const Color.fromARGB(255, 38, 34, 34),
          ),
          onPressed: () => _showOptionsMenu(s),
        ),
        const SizedBox(width: 4),
      ],
    );
  }

  void _showEmergencyDialog(S s) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.red, size: 28),
            const SizedBox(width: 8),
            Text(s.reportEmergency),
          ],
        ),
        content: Text(s.emergencyFlagConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(s.cancel),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              // Trigger alert logic here
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(s.emergencyAlertSent),
                  backgroundColor: Colors.red,
                ),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: Text(s.reportEmergency),
          ),
        ],
      ),
    );
  }

  Widget _buildDateSeparator(DateTime date) {
    final now = DateTime.now();
    String label;

    if (_isSameDay(date, now)) {
      label = 'Today';
    } else if (_isSameDay(date, now.subtract(const Duration(days: 1)))) {
      label = 'Yesterday';
    } else {
      label = DateFormat('MMMM d, yyyy').format(date);
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Row(
        children: [
          Expanded(child: Divider(color: Colors.grey.withValues(alpha: 0.3))),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              label,
              style: AppTypography.caption.copyWith(color: Colors.grey),
            ),
          ),
          Expanded(child: Divider(color: Colors.grey.withValues(alpha: 0.3))),
        ],
      ),
    );
  }

  Widget _buildTypingIndicator(bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      alignment: Alignment.centerLeft,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isDark ? Colors.white10 : Colors.grey[200],
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: List.generate(
                3,
                (index) => _TypingDot(delay: index * 200),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInputBar(
    bool isDark,
    ChatSessionState sessionState,
    ChatSessionParams sessionParams,
    S s,
  ) {
    return Container(
      margin: EdgeInsets.only(
        left: 16,
        right: 16,
        bottom: MediaQuery.of(context).padding.bottom + 16,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: isDark ? AppColors.surfaceDark : Colors.white,
        borderRadius: BorderRadius.circular(32),
        border: Border.all(
          color: isDark ? Colors.white10 : Colors.grey.withValues(alpha: 0.2),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            offset: const Offset(0, 4),
            blurRadius: 12,
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _messageController,
              focusNode: _focusNode,
              maxLines: 4,
              minLines: 1,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                hintText: s.typeAMessage,
                hintStyle: AppTypography.bodyMedium.copyWith(
                  color: isDark ? Colors.white38 : Colors.grey,
                ),
                filled: true,
                fillColor: isDark ? Colors.white10 : Colors.grey[100],
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: BorderSide.none,
                ),
              ),
              style: AppTypography.bodyMedium.copyWith(
                color: isDark
                    ? Colors.white
                    : const Color.fromARGB(255, 0, 0, 0),
              ),
              onChanged: (value) {
                if (value.isNotEmpty) {
                  ref
                      .read(chatSessionProvider(sessionParams).notifier)
                      .onTyping();
                }
              },
            ),
          ),
          SizedBox(width: 8),
          IconButton(
            onPressed: () {
              showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                backgroundColor: Colors.transparent,
                builder: (context) => QuickReplySheet(
                  onReplySelected: (text) {
                    _messageController.text = text;
                    _messageController.selection = TextSelection.fromPosition(
                      TextPosition(offset: _messageController.text.length),
                    );
                    FocusScope.of(context).requestFocus(_focusNode);
                    ref
                        .read(chatSessionProvider(sessionParams).notifier)
                        .onTyping();
                  },
                ),
              );
            },
            icon: Icon(
              Icons.flash_on_rounded,
              color: isDark ? Colors.orangeAccent : Colors.orange,
            ),
            tooltip: 'Quick Responses',
          ),
          const SizedBox(width: 8),
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            child: GestureDetector(
              onTap: sessionState.isSending
                  ? null
                  : () {
                      final content = _messageController.text.trim();
                      if (content.isNotEmpty) {
                        ref
                            .read(chatSessionProvider(sessionParams).notifier)
                            .sendMessage(content, replyTo: _replyTo);
                        _messageController.clear();
                        setState(() => _replyTo = null);
                        _scrollToBottom();
                      }
                    },
              child: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  shape: BoxShape.circle,
                ),
                child: sessionState.isSending
                    ? const Padding(
                        padding: EdgeInsets.all(12),
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(
                        Icons.send_rounded,
                        color: Colors.white,
                        size: 22,
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Bar above the input showing which message the reply targets.
  Widget _buildReplyPreview(bool isDark, S s) {
    final reply = _replyTo!;
    final author = reply.senderType == SenderType.therapist
        ? s.youLabel
        : ((reply.senderName?.trim().isNotEmpty ?? false)
              ? reply.senderName!.trim()
              : '');
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.only(left: 12, right: 4, top: 6, bottom: 6),
      decoration: BoxDecoration(
        color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(12),
        border: const BorderDirectional(
          start: BorderSide(color: AppColors.primary, width: 3),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  author.isEmpty ? s.replyingTo : '${s.replyingTo} $author',
                  style: AppTypography.caption.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w700,
                    fontSize: 10,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  reply.content,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.caption.copyWith(
                    fontSize: 11,
                    color: isDark ? Colors.white60 : AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close_rounded, size: 18),
            color: isDark ? Colors.white54 : Colors.grey,
            visualDensity: VisualDensity.compact,
            onPressed: () => setState(() => _replyTo = null),
          ),
        ],
      ),
    );
  }

  /// Long-press on a bubble starts a reply to it.
  void _startReply(
    TherapistMessage message, {
    SenderType? effectiveSenderType,
  }) {
    setState(
      () => _replyTo = MessageReply.fromMessage(
        message,
        resolvedSenderType: effectiveSenderType,
      ),
    );
    _focusNode.requestFocus();
  }

  /// Resolve the patient userId from the chat thread.
  ///
  /// Chat IDs are formatted "${therapistId}_${userId}". Prefer the typed
  /// thread when available; fall back to splitting the chatId.
  String? _patientUserId() {
    final thread = widget.initialThread;
    if (thread != null && thread.userId.isNotEmpty) return thread.userId;
    final parts = widget.chatId.split('_');
    if (parts.length >= 2) return parts.sublist(1).join('_');
    return null;
  }

  bool _isTherapistViewer() {
    final user = ref.read(authProvider).user;
    if (user == null) return false;
    return user.isTherapist;
  }

  void _showOptionsMenu(S s) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).brightness == Brightness.dark
          ? AppColors.surfaceDark
          : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.person_outline_rounded),
                title: Text(s.viewProfile),
                onTap: () {
                  Navigator.pop(context);
                  _openProfile();
                },
              ),
              ListTile(
                leading: const Icon(Icons.calendar_today_rounded),
                title: Text(s.viewBookings),
                onTap: () {
                  Navigator.pop(context);
                  _openBookings();
                },
              ),
              ListTile(
                leading: Icon(Icons.archive_outlined, color: Colors.orange),
                title: Text(s.archiveChat),
                onTap: () {
                  Navigator.pop(context);
                  _confirmArchive(s);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  void _openProfile() {
    if (_isTherapistViewer()) {
      // Therapist viewing the patient.
      final userId = _patientUserId();
      if (userId == null || userId.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Patient id missing.')),
        );
        return;
      }
      context.push('/therapist/patient/$userId');
    } else {
      // Patient — there is no per-therapist detail screen wired to a route
      // param yet, so jump to the therapist list (their assigned therapist
      // appears at the top of /therapists).
      context.push('/therapists');
    }
  }

  void _openBookings() {
    if (_isTherapistViewer()) {
      context.push('/therapist/bookings');
    } else {
      context.push('/bookings');
    }
  }

  Future<void> _confirmArchive(S s) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.archiveChat),
        content: const Text(
          'Archive this chat? You can still re-open it from the chat list.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton.icon(
            icon: const Icon(Icons.archive_outlined, size: 18),
            label: Text(s.archiveChat),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.orange,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await TherapistChatService().archiveChat(widget.chatId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Chat archived.')),
      );
      context.pop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Archive failed: $e')),
      );
    }
  }

  bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }
}

class _MessageBubble extends StatelessWidget {
  final TherapistMessage message;
  final SenderType effectiveSenderType;
  final bool isFromTherapist;
  final S strings;

  const _MessageBubble({
    required this.message,
    required this.effectiveSenderType,
    required this.isFromTherapist,
    required this.strings,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (effectiveSenderType == SenderType.system) {
      return _buildSystemMessage(isDark);
    }

    final incomingBg = isDark ? AppColors.surfaceCurve : Colors.white;
    final incomingBorder = isDark ? AppColors.borderDark : AppColors.border;
    final incomingSenderColor =
        isDark ? AppColors.primaryLight : AppColors.primaryDark;
    final incomingTimeColor =
        isDark ? AppColors.textMutedLight : AppColors.textSecondary;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: isFromTherapist
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        children: [
          Container(
            key: ValueKey(
              'therapist_bubble_${message.id}_${isFromTherapist ? 'out' : 'in'}',
            ),
            constraints: BoxConstraints(
              maxWidth: MediaQuery.of(context).size.width * 0.75,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: isFromTherapist ? AppColors.primary : incomingBg,
              borderRadius: BorderRadiusDirectional.only(
                topStart: const Radius.circular(20),
                topEnd: const Radius.circular(20),
                bottomStart: Radius.circular(isFromTherapist ? 20 : 4),
                bottomEnd: Radius.circular(isFromTherapist ? 4 : 20),
              ),
              boxShadow: [
                BoxShadow(
                  color: isFromTherapist
                      ? AppColors.primary.withValues(alpha: isDark ? 0.25 : 0.16)
                      : Colors.black.withValues(alpha: isDark ? 0.28 : 0.06),
                  offset: const Offset(0, 2),
                  blurRadius: 8,
                ),
              ],
              border: isFromTherapist
                  ? null
                  : Border.all(color: incomingBorder, width: 1.2),
            ),
            child: Column(
              crossAxisAlignment: isFromTherapist
                  ? CrossAxisAlignment.end
                  : CrossAxisAlignment.start,
              children: [
                if (message.replyTo != null) _buildQuote(isDark),
                // Sender name — show on the counterparty's messages
                // so it's always clear, even on replayed/forwarded messages
                if (!isFromTherapist &&
                    message.senderName != null &&
                    message.senderName!.trim().isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      message.senderName!,
                      style: AppTypography.caption.copyWith(
                        color: incomingSenderColor,
                        fontWeight: FontWeight.w600,
                        fontSize: 11,
                      ),
                    ),
                  ),
                Text(
                  message.content,
                  style: AppTypography.bodyMedium.copyWith(
                    color: isFromTherapist
                        ? Colors.white
                        : (isDark ? Colors.white : AppColors.textPrimary),
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      DateFormat('h:mm a').format(message.timestamp),
                      style: AppTypography.caption.copyWith(
                        color: isFromTherapist
                            ? Colors.white.withValues(alpha: 0.90)
                            : incomingTimeColor,
                        fontSize: 10,
                      ),
                    ),
                    if (isFromTherapist) ...[
                      const SizedBox(width: 4),
                      Icon(
                        message.isRead
                            ? Icons.done_all_rounded
                            : Icons.done_rounded,
                        size: 14,
                        color: message.isRead
                            ? Colors.white
                            : Colors.white.withValues(alpha: 0.85),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// WhatsApp-style quote of the message this one replies to.
  Widget _buildQuote(bool isDark) {
    final reply = message.replyTo!;
    final quotedIsMine = reply.senderType == SenderType.therapist;
    final author = quotedIsMine
        ? strings.youLabel
        : ((reply.senderName?.trim().isNotEmpty ?? false)
              ? reply.senderName!.trim()
              : '');
    final onColored = isFromTherapist;
    final quoteAccent =
        isDark ? AppColors.primaryLight : AppColors.primaryDark;
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: onColored
            ? Colors.white.withValues(alpha: 0.18)
            : (isDark
                  ? Colors.white.withValues(alpha: 0.08)
                  : Colors.black.withValues(alpha: 0.04)),
        borderRadius: BorderRadius.circular(10),
        border: BorderDirectional(
          start: BorderSide(
            color: onColored ? Colors.white70 : quoteAccent,
            width: 3,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (author.isNotEmpty)
            Text(
              author,
              style: AppTypography.caption.copyWith(
                fontWeight: FontWeight.w700,
                fontSize: 10,
                color: onColored ? Colors.white : quoteAccent,
              ),
            ),
          Text(
            reply.content,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.caption.copyWith(
              fontSize: 11,
              color: onColored
                  ? Colors.white.withValues(alpha: 0.90)
                  : (isDark
                        ? AppColors.textMutedLight
                        : AppColors.textSecondary),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSystemMessage(bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: isDark ? AppColors.surfaceDark : AppColors.borderLight,
            border: Border.all(
              color: isDark ? AppColors.borderDark : AppColors.border,
            ),
            borderRadius: BorderRadius.circular(AppTheme.radiusMd),
          ),
          child: Text(
            message.content,
            style: AppTypography.caption.copyWith(
              color: isDark
                  ? AppColors.textMutedLight
                  : AppColors.textSecondary,
              fontStyle: FontStyle.italic,
            ),
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}

class _TypingDot extends StatefulWidget {
  final int delay;

  const _TypingDot({required this.delay});

  @override
  State<_TypingDot> createState() => _TypingDotState();
}

class _TypingDotState extends State<_TypingDot>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );

    _animation = Tween<double>(
      begin: 0,
      end: -6,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));

    Future.delayed(Duration(milliseconds: widget.delay), () {
      if (mounted) {
        _controller.repeat(reverse: true);
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        return Container(
          margin: const EdgeInsets.symmetric(horizontal: 2),
          child: Transform.translate(
            offset: Offset(0, _animation.value),
            child: Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: Colors.grey,
                shape: BoxShape.circle,
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Chat header — avatar + name + presence/timer.
///
/// Resolves the *counterparty* (i.e. the person the viewer is chatting with):
/// - Therapist viewing a patient → shows users/{userId}.display_name|name
/// - Patient viewing therapist → shows therapists/{therapistId}.name
/// Falls back to the cached thread fields when the live read is in flight,
/// then to a localised "Client" placeholder. Without this the header would
/// stay on the cached thread's userName which is empty for chats created via
/// admin-assignment, and patients would even see their own name (since the
/// cache stores userName for the user-side too).
class _ChatHeaderTitle extends StatelessWidget {
  final String chatId;
  final TherapistChatThread? thread;
  final dynamic currentUser;
  final bool isDark;
  final S s;
  final AsyncValue<TypingStatus> typingAsync;
  final FirebaseFirestore? firestore;

  const _ChatHeaderTitle({
    required this.chatId,
    required this.thread,
    required this.currentUser,
    required this.isDark,
    required this.s,
    required this.typingAsync,
    this.firestore,
  });

  /// Chat IDs are formatted "${therapistId}_${userId}".
  /// First segment = therapistId, remainder = userId (since user uids may
  /// contain underscores).
  ({String therapistId, String userId}) _splitChatId() {
    final parts = chatId.split('_');
    if (parts.length < 2) return (therapistId: '', userId: '');
    return (therapistId: parts.first, userId: parts.sublist(1).join('_'));
  }

  @override
  Widget build(BuildContext context) {
    final viewerIsTherapist = (currentUser?.isTherapist ?? false) == true;
    final ids = _splitChatId();
    final cachedName = viewerIsTherapist
        ? (thread?.userName ?? '')
        : (thread?.therapistName ?? '');
    final cachedPhoto = viewerIsTherapist
        ? thread?.userPhotoUrl
        : thread?.therapistPhotoUrl;
    final fallbackPlaceholder =
        viewerIsTherapist ? 'Client' : s.therapist;

    final counterpartyId = viewerIsTherapist
        ? (thread?.userId.isNotEmpty == true ? thread!.userId : ids.userId)
        : (thread?.therapistId.isNotEmpty == true
            ? thread!.therapistId
            : ids.therapistId);
    final collection = viewerIsTherapist ? 'users' : 'therapists';

    final liveStream = counterpartyId.isEmpty
        ? null
        : (firestore ?? FirebaseFirestore.instance)
            .collection(collection)
            .doc(counterpartyId)
            .snapshots();

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: liveStream,
      builder: (context, snap) {
        String name = cachedName;
        String? photo = cachedPhoto;
        PresenceState presence =
            const PresenceState(isOnlineFlag: false, lastSeen: null);
        if (snap.hasData && snap.data!.exists) {
          final d = snap.data!.data() ?? const {};
          final live = resolveDisplayNameFromUserDoc(d);
          if (live != null && live.isNotEmpty) name = live;
          final livePhoto =
              (d['photo_url'] ?? d['avatar_url'] ?? '').toString();
          if (livePhoto.isNotEmpty) photo = livePhoto;
          // Therapist docs don't have presence yet — only users do.
          if (collection == 'users') {
            presence = PresenceState.fromUserDoc(d);
          }
        }
        if (name.isEmpty) name = fallbackPlaceholder;

        final isOnline = presence.isOnline;
        final presenceLabel = isOnline
            ? s.onlineStatus
            : s.formatLastSeen(presence.lastSeen);
        final presenceColor = isOnline ? AppColors.success : Colors.grey;

        return Row(
          children: [
            // Avatar with online dot
            Stack(
              clipBehavior: Clip.none,
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: AppColors.primary.withValues(alpha: 0.1),
                  backgroundImage: photo != null && photo.isNotEmpty
                      ? NetworkImage(photo)
                      : null,
                  child: photo == null || photo.isEmpty
                      ? Text(
                          name.isNotEmpty
                              ? name.characters.first.toUpperCase()
                              : '?',
                          style: AppTypography.labelLarge.copyWith(
                            color: AppColors.primary,
                          ),
                        )
                      : null,
                ),
                if (isOnline)
                  Positioned(
                    right: -1,
                    bottom: -1,
                    child: Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: AppColors.success,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: isDark
                              ? AppColors.surfaceDark
                              : Colors.white,
                          width: 2,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: AppTypography.labelLarge.copyWith(
                      color: isDark ? Colors.white : AppColors.textPrimary,
                      fontFamily: 'Tajawal',
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (thread?.bookingId != null) ...[
                    const SizedBox(height: 2),
                    SessionTimer(bookingId: thread!.bookingId!),
                  ] else
                    typingAsync.maybeWhen(
                      data: (typing) {
                        if (typing.userTyping) {
                          return Text(
                            s.typingIndicator,
                            style: AppTypography.caption.copyWith(
                              color: AppColors.success,
                              fontStyle: FontStyle.italic,
                            ),
                          );
                        }
                        return Text(
                          presenceLabel,
                          style: AppTypography.caption.copyWith(
                            color: presenceColor,
                          ),
                        );
                      },
                      orElse: () => Text(
                        presenceLabel,
                        style: AppTypography.caption.copyWith(
                          color: presenceColor,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
