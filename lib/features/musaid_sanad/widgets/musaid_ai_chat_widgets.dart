import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';

import '../../../core/theme/app_colors.dart';
import '../models/musaid_models.dart';
import 'musaid_mascot.dart';

/// Animated mascot header with live status text and remaining daily quota pill.
class MusaidAiChatHeader extends StatelessWidget {
  final MusaidMascotState mascotState;
  final String assistantLabel;
  final bool isTyping;
  final bool isAr;
  final bool isDark;
  final int remainingAi;
  final int dailyLimit;

  const MusaidAiChatHeader({
    super.key,
    required this.mascotState,
    required this.assistantLabel,
    required this.isTyping,
    required this.isAr,
    required this.isDark,
    required this.remainingAi,
    required this.dailyLimit,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF15242C) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? const Color(0xFF28434A) : const Color(0xFFCDE6E5),
        ),
      ),
      child: Row(
        children: [
          MusaidMascot(state: mascotState, size: 64),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  assistantLabel,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: isDark ? Colors.white : const Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  isTyping
                      ? (isAr
                            ? 'بيفكر ويكتب ردك هسي...'
                            : 'Thinking and writing your reply...')
                      : (isAr
                            ? 'محادثة خاصة بالذكاء الاصطناعي · خصوصيتك محفوظة'
                            : 'Private AI chat · Your privacy is protected'),
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: isTyping
                        ? const Color(0xFF0EA5A4)
                        : (isDark
                              ? const Color(0xFF94A3B8)
                              : const Color(0xFF64748B)),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            key: const ValueKey('musaid_chat_quota_pill'),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: const Color(0xFF0EA5A4).withValues(
                alpha: isDark ? 0.18 : 0.10,
              ),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              '$remainingAi/$dailyLimit',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: isDark
                    ? const Color(0xFF99F6E4)
                    : const Color(0xFF0F766E),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// First-use gold coin reward pill shown after a user's first AI chat turn.
class MusaidAiFirstUseCoinPill extends StatelessWidget {
  final bool isAr;

  const MusaidAiFirstUseCoinPill({super.key, required this.isAr});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xFFFEF3C7),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: const Color(0xFFF59E0B)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.monetization_on_rounded,
              size: 16,
              color: Color(0xFFD97706),
            ),
            const SizedBox(width: 6),
            Text(
              isAr
                  ? 'مكافأة أول استخدام: +1 عملة ذهبية!'
                  : 'First-use reward: +1 gold coin!',
              style: const TextStyle(
                color: Color(0xFF92400E),
                fontWeight: FontWeight.w800,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Renders a single user, assistant (Markdown), or error bubble in AI chat.
class MusaidAiChatBubble extends StatelessWidget {
  final MusaidChatMessage message;
  final String senderLabel;
  final bool isDark;

  const MusaidAiChatBubble({
    super.key,
    required this.message,
    required this.senderLabel,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final isUser = message.isUser;
    final bubbleColor = isUser
        ? AppColors.primary
        : (message.isError
              ? (isDark ? const Color(0xFF3A1D22) : const Color(0xFFFEF2F2))
              : (isDark ? const Color(0xFF15242C) : Colors.white));
    final textColor = isUser
        ? Colors.white
        : (isDark ? Colors.white : const Color(0xFF0F172A));
    final headerColor = isUser
        ? Colors.white.withValues(alpha: 0.85)
        : (message.isError
              ? const Color(0xFFEF4444)
              : const Color(0xFF0EA5A4));

    return Align(
      alignment: isUser
          ? AlignmentDirectional.centerEnd
          : AlignmentDirectional.centerStart,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 340),
        child: Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
          decoration: BoxDecoration(
            color: bubbleColor,
            borderRadius: BorderRadiusDirectional.only(
              topStart: const Radius.circular(18),
              topEnd: const Radius.circular(18),
              bottomStart: Radius.circular(isUser ? 18 : 6),
              bottomEnd: Radius.circular(isUser ? 6 : 18),
            ),
            border: isUser
                ? null
                : Border.all(
                    color: message.isError
                        ? const Color(0xFFFCA5A5)
                        : (isDark
                              ? const Color(0xFF28434A)
                              : const Color(0xFFCDE6E5)),
                  ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.16 : 0.04),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    isUser
                        ? Icons.person_outline_rounded
                        : Icons.auto_awesome_rounded,
                    size: 13,
                    color: headerColor,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    senderLabel,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: headerColor,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              if (isUser || message.isError)
                Text(
                  message.content,
                  style: TextStyle(
                    fontSize: 14.5,
                    height: 1.55,
                    color: textColor,
                    fontWeight: FontWeight.w500,
                  ),
                )
              else
                MarkdownBody(
                  data: message.content,
                  selectable: true,
                  styleSheet: MarkdownStyleSheet(
                    p: TextStyle(
                      fontSize: 14.5,
                      height: 1.65,
                      color: textColor,
                    ),
                    listBullet: TextStyle(
                      fontSize: 14.5,
                      height: 1.6,
                      color: textColor,
                    ),
                    strong: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: textColor,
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

/// Typing indicator bubble displayed while Gemini generates a reply.
class MusaidAiTypingBubble extends StatelessWidget {
  final String assistantLabel;
  final bool isAr;
  final bool isDark;

  const MusaidAiTypingBubble({
    super.key,
    required this.assistantLabel,
    required this.isAr,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Container(
        key: const ValueKey('musaid_chat_typing_indicator'),
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF15242C) : Colors.white,
          borderRadius: const BorderRadiusDirectional.only(
            topStart: Radius.circular(18),
            topEnd: Radius.circular(18),
            bottomEnd: Radius.circular(18),
            bottomStart: Radius.circular(6),
          ),
          border: Border.all(
            color: isDark ? const Color(0xFF28434A) : const Color(0xFFCDE6E5),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2.2,
                color: Color(0xFF0EA5A4),
              ),
            ),
            const SizedBox(width: 10),
            Text(
              isAr
                  ? '$assistantLabel بيكتب هسي...'
                  : '$assistantLabel is typing...',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: isDark
                    ? const Color(0xFF99F6E4)
                    : const Color(0xFF0F766E),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Bottom multi-turn text composer bar for Musaid AI chat.
class MusaidAiChatComposer extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final bool inputBlocked;
  final bool quotaExceeded;
  final bool isAr;
  final bool isDark;
  final ValueChanged<String?> onSend;

  const MusaidAiChatComposer({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.inputBlocked,
    required this.quotaExceeded,
    required this.isAr,
    required this.isDark,
    required this.onSend,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF121D26) : Colors.white,
        border: Border(
          top: BorderSide(
            color: isDark ? const Color(0xFF223442) : const Color(0xFFE2E8F0),
          ),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: TextField(
              key: const ValueKey('musaid_chat_input_field'),
              controller: controller,
              focusNode: focusNode,
              enabled: !inputBlocked,
              minLines: 1,
              maxLines: 4,
              maxLength: 600,
              textInputAction: TextInputAction.send,
              onSubmitted: onSend,
              decoration: InputDecoration(
                counterText: '',
                hintText: quotaExceeded
                    ? (isAr
                          ? 'وصلت لحد الاستخدام اليومي — يمكنك التواصل مع فريق الدعم'
                          : 'Daily usage limit reached — continue with Support')
                    : (isAr
                          ? 'اكتب ردك لمساعد سند...'
                          : 'Reply to Musaid Sanad...'),
                filled: true,
                fillColor: isDark
                    ? const Color(0xFF1A2934)
                    : const Color(0xFFF8FAFC),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 11,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: BorderSide(
                    color: isDark
                        ? const Color(0xFF28434A)
                        : const Color(0xFFCDE6E5),
                  ),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: BorderSide(
                    color: isDark
                        ? const Color(0xFF28434A)
                        : const Color(0xFFCDE6E5),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            height: 46,
            width: 46,
            child: ElevatedButton(
              key: const ValueKey('musaid_chat_send_button'),
              onPressed: inputBlocked ? null : () => onSend(null),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                disabledBackgroundColor: isDark
                    ? const Color(0xFF263845)
                    : const Color(0xFFCBD5E1),
                padding: EdgeInsets.zero,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: const Icon(Icons.arrow_upward_rounded, size: 22),
            ),
          ),
        ],
      ),
    );
  }
}
