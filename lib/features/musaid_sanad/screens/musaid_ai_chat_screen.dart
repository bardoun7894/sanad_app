import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/language_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/soft_glass_tokens.dart';
import '../../../core/widgets/sanad_glass_background.dart';
import '../../../routes/app_routes.dart';
import '../../auth/providers/auth_provider.dart';
import '../../profile/providers/profile_provider.dart';
import '../../subscription/providers/subscription_provider.dart';
import '../models/musaid_models.dart';
import '../providers/musaid_provider.dart';
import '../widgets/musaid_ai_chat_widgets.dart';
import '../widgets/musaid_ai_quota_banner.dart';
import '../widgets/musaid_mascot.dart';
import '../widgets/musaid_safety_view.dart';

/// Dedicated free-text AI chat window opened from «أكتب بنفسي» or free-text
/// submission on any Musaid Sanad level.
///
/// - Pressing Back returns to the exact sub-card level underneath (`false`).
/// - Tapping «الرجوع للرئيسية» ("Back to Home") pops with `true` to reset
///   Musaid Sanad to Level 1.
/// - Renders the live animated [MusaidMascot] (transparent WebP) switching
///   between listening, searching, and guidance states.
/// - Shows numberless usage-limit messaging when the daily or monthly quota
///   is reached, so admin limit edits never leave stale numbers in copy.
class MusaidAiChatScreen extends ConsumerStatefulWidget {
  final String? initialPrompt;

  const MusaidAiChatScreen({super.key, this.initialPrompt});

  @override
  ConsumerState<MusaidAiChatScreen> createState() => _MusaidAiChatScreenState();
}

class _MusaidAiChatScreenState extends ConsumerState<MusaidAiChatScreen> {
  final TextEditingController _chatInputController = TextEditingController();
  final ScrollController _chatScrollController = ScrollController();
  final FocusNode _chatFocusNode = FocusNode();

  final List<MusaidChatMessage> _chatMessages = [];
  bool _isAiChatTyping = false;
  bool _chatQuotaExceeded = false;
  bool _chatMonthlyCapReached = false;
  bool _chatAwardedFirstUseCoin = false;
  bool _inSafetyMode = false;
  int _usedAiToday = 0;
  int? _serverDailyLimit;
  bool _bootstrapped = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _bootstrapChat());
  }

  @override
  void dispose() {
    _chatInputController.dispose();
    _chatScrollController.dispose();
    _chatFocusNode.dispose();
    super.dispose();
  }

  Future<void> _bootstrapChat() async {
    if (_bootstrapped || !mounted) return;
    _bootstrapped = true;

    final isAr = ref.read(languageProvider).language == AppLanguage.arabic;
    final config =
        ref.read(musaidConfigProvider).valueOrNull ?? MusaidConfig.defaults();
    final isPremium = ref.read(isPremiumProvider);
    final userId = ref.read(authProvider).user?.uid;

    final usedToday = await ref
        .read(musaidServiceProvider)
        .getDailyChatUsageCount(userId);
    if (!mounted) return;

    final limit = isPremium
        ? config.premiumDailyChatLimit
        : config.freeDailyChatLimit;
    final initial = widget.initialPrompt?.trim() ?? '';

    setState(() {
      _usedAiToday = usedToday;
      _chatQuotaExceeded = usedToday >= limit;
      if (initial.isEmpty && _chatMessages.isEmpty) {
        _chatMessages.add(
          MusaidChatMessage(
            role: 'assistant',
            content: isAr
                ? 'أهلاً بيك 🌿 أنا هنا بسمعك بخصوصية تامة. اكتب لي أي شي في بالك هسي، وخلينا نفكر سوا بهدوء.'
                : 'Welcome 🌿 I am here to listen in complete privacy. Share whatever is on your mind right now.',
            timestamp: DateTime.now(),
          ),
        );
      }
    });

    if (initial.isNotEmpty) {
      await _sendMessage(initial);
    } else if (!_chatQuotaExceeded) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _chatFocusNode.requestFocus();
      });
    }
  }

  String _resolveDisplayUserName(bool isAr) {
    final profile = ref.read(profileProvider).user;
    final auth = ref.read(authProvider);
    final candidate = (profile?.name ?? auth.user?.displayName ?? '').trim();
    if (candidate.isNotEmpty) return candidate;
    return isAr ? 'أنت' : 'You';
  }

  void _scrollChatToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_chatScrollController.hasClients) return;
      _chatScrollController.animateTo(
        _chatScrollController.position.maxScrollExtent + 120,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _sendMessage([String? overrideText]) async {
    final raw = (overrideText ?? _chatInputController.text).trim();
    if (raw.isEmpty || _isAiChatTyping) return;

    final config =
        ref.read(musaidConfigProvider).valueOrNull ?? MusaidConfig.defaults();
    final auth = ref.read(authProvider);
    final userId = auth.user?.uid;
    final isPremium = ref.read(isPremiumProvider);
    final isAr = ref.read(languageProvider).language == AppLanguage.arabic;
    final displayName = _resolveDisplayUserName(isAr);

    final priorHistory = _chatMessages
        .where((m) => !m.isError)
        .toList(growable: false);

    _chatInputController.clear();

    setState(() {
      _chatMessages.add(
        MusaidChatMessage(
          role: 'user',
          content: raw,
          timestamp: DateTime.now(),
        ),
      );
      _isAiChatTyping = true;
    });
    _scrollChatToBottom();

    final turn = await ref
        .read(musaidServiceProvider)
        .sendFreeTextChatMessage(
          rawInput: raw,
          history: priorHistory,
          config: config,
          userId: userId,
          userName: displayName,
          isPremium: isPremium,
          isArabic: isAr,
        );

    if (!mounted) return;

    if (turn.isDanger) {
      setState(() {
        _isAiChatTyping = false;
        _inSafetyMode = true;
      });
      return;
    }

    setState(() {
      _isAiChatTyping = false;
      if (turn.usedToday > 0 || turn.quotaExceeded) {
        _usedAiToday = turn.usedToday;
      }
      if (turn.dailyLimit >= 0 &&
          (turn.usedToday > 0 || turn.quotaExceeded || turn.reply.isNotEmpty)) {
        _serverDailyLimit = turn.dailyLimit;
      }
      if (turn.awardedFirstUseCoin) {
        _chatAwardedFirstUseCoin = true;
      }

      if (turn.quotaExceeded) {
        _chatQuotaExceeded = true;
      } else if (turn.monthlyCapReached) {
        _chatMonthlyCapReached = true;
      } else if (turn.errorMessage != null && turn.reply.isEmpty) {
        _chatMessages.add(
          MusaidChatMessage(
            role: 'assistant',
            content: turn.errorMessage!,
            timestamp: DateTime.now(),
            isError: true,
          ),
        );
      } else if (turn.reply.isNotEmpty) {
        _chatMessages.add(
          MusaidChatMessage(
            role: 'assistant',
            content: turn.reply,
            timestamp: DateTime.now(),
          ),
        );
      }
    });
    _scrollChatToBottom();
  }

  void _openSanadSupport() {
    ref.read(musaidServiceProvider).logConversionClick('support_chat');
    context.push(AppRoutes.userSupportChat);
  }

  void _openSubscription() {
    ref.read(musaidServiceProvider).logConversionClick('subscription');
    context.push(AppRoutes.subscription);
  }

  @override
  Widget build(BuildContext context) {
    final isAr = ref.watch(languageProvider).language == AppLanguage.arabic;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tokens = SoftGlassTokens.of(context);
    final isPremium = ref.watch(isPremiumProvider);
    final config =
        ref.watch(musaidConfigProvider).valueOrNull ?? MusaidConfig.defaults();

    final configDailyLimit = isPremium
        ? config.premiumDailyChatLimit
        : config.freeDailyChatLimit;
    final dailyLimit = _serverDailyLimit ?? configDailyLimit;
    final remainingAi = (dailyLimit - _usedAiToday).clamp(0, dailyLimit);
    final userName = _resolveDisplayUserName(isAr);
    final assistantLabel = config.title(isAr);
    final hasAssistantReply = _chatMessages.any((m) => !m.isUser && !m.isError);
    final mascotState = _isAiChatTyping
        ? MusaidMascotState.searching
        : (hasAssistantReply
              ? MusaidMascotState.guidance
              : MusaidMascotState.listening);
    final inputBlocked =
        _isAiChatTyping || _chatQuotaExceeded || _chatMonthlyCapReached;

    return Scaffold(
      key: const ValueKey('musaid_ai_chat_window'),
      backgroundColor: tokens.canvasBase,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        title: Text(
          assistantLabel,
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 18,
            color: isDark ? Colors.white : const Color(0xFF0F172A),
          ),
        ),
        actions: [
          TextButton(
            key: const ValueKey('musaid_ai_chat_return_home'),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(
              isAr ? 'الرجوع للرئيسية' : 'Back to Home',
              style: const TextStyle(
                color: AppColors.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
      body: SanadGlassBackground(
        child: SafeArea(
          child: _inSafetyMode
              ? MusaidSafetyView(isArabic: isAr)
              : Column(
                  key: const ValueKey('stage_ai_chat'),
                  children: [
                    MusaidAiChatHeader(
                      mascotState: mascotState,
                      assistantLabel: assistantLabel,
                      isTyping: _isAiChatTyping,
                      isAr: isAr,
                      isDark: isDark,
                      remainingAi: remainingAi,
                      dailyLimit: dailyLimit,
                    ),
                    if (_chatAwardedFirstUseCoin)
                      MusaidAiFirstUseCoinPill(isAr: isAr),
                    Expanded(
                      child: ListView.builder(
                        controller: _chatScrollController,
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                        itemCount:
                            _chatMessages.length + (_isAiChatTyping ? 1 : 0),
                        itemBuilder: (context, index) {
                          if (_isAiChatTyping &&
                              index == _chatMessages.length) {
                            return MusaidAiTypingBubble(
                              assistantLabel: assistantLabel,
                              isAr: isAr,
                              isDark: isDark,
                            );
                          }
                          final msg = _chatMessages[index];
                          return MusaidAiChatBubble(
                            message: msg,
                            senderLabel: msg.isUser ? userName : assistantLabel,
                            isDark: isDark,
                          );
                        },
                      ),
                    ),
                    if (_chatQuotaExceeded || _chatMonthlyCapReached)
                      MusaidAiQuotaBanner(
                        isAr: isAr,
                        isDark: isDark,
                        isPremium: isPremium,
                        monthlyCapReached: _chatMonthlyCapReached,
                        onOpenSupport: _openSanadSupport,
                        onReturnHome: () => Navigator.of(context).pop(true),
                        onUpgradePremium: _openSubscription,
                      ),
                    MusaidAiChatComposer(
                      controller: _chatInputController,
                      focusNode: _chatFocusNode,
                      inputBlocked: inputBlocked,
                      quotaExceeded: _chatQuotaExceeded,
                      isAr: isAr,
                      isDark: isDark,
                      onSend: _sendMessage,
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
