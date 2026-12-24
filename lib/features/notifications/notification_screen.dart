import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:timeago/timeago.dart' as timeago;
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_typography.dart';
import '../../core/l10n/language_provider.dart';
import 'models/app_notification.dart';
import 'providers/notification_provider.dart';
import '../../core/widgets/glass_card.dart';
import '../../core/widgets/sanad_glass_background.dart';
import '../../core/widgets/loading_state_widget.dart';
import '../../core/widgets/empty_state_widget.dart';
import '../../core/utils/link_text_parser.dart';
import '../../core/services/notification_routing.dart';
import '../auth/providers/auth_provider.dart';

class NotificationScreen extends ConsumerWidget {
  const NotificationScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final notificationState = ref.watch(notificationProvider);

    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_ios_new_rounded,
            color: isDark ? Colors.white : AppColors.textPrimary,
          ),
          onPressed: () => context.pop(),
        ),
        title: Text(
          s.notifications,
          style: AppTypography.headingMedium.copyWith(
            color: isDark ? Colors.white : AppColors.textPrimary,
            fontWeight: FontWeight.w800,
          ),
        ),
        centerTitle: true,
        actions: [
          if (notificationState.notifications.isNotEmpty)
            PopupMenuButton<String>(
              icon: Icon(
                Icons.more_vert,
                color: isDark ? Colors.white : AppColors.textPrimary,
              ),
              onSelected: (value) {
                if (value == 'mark_all_read') {
                  ref.read(notificationProvider.notifier).markAllAsRead();
                } else if (value == 'clear_all') {
                  _showClearConfirmation(context, ref);
                }
              },
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: 'mark_all_read',
                  child: Row(
                    children: [
                      const Icon(Icons.done_all, size: 20),
                      const SizedBox(width: 8),
                      Text(s.markAllAsRead),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'clear_all',
                  child: Row(
                    children: [
                      const Icon(Icons.delete_sweep, size: 20),
                      const SizedBox(width: 8),
                      Text(s.clearAll),
                    ],
                  ),
                ),
              ],
            ),
        ],
      ),
      body: SanadGlassBackground(
        child: SafeArea(
          child: _buildBody(context, ref, notificationState, isDark, s),
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    WidgetRef ref,
    NotificationState state,
    bool isDark,
    dynamic s,
  ) {
    if (state.isLoading) {
      return const LoadingStateWidget();
    }

    if (state.notifications.isEmpty) {
      return EmptyStateWidget(
        icon: Icons.notifications_none_rounded,
        message: s.noNotifications,
        description: s.noNotificationsDesc,
      );
    }

    return RefreshIndicator(
      onRefresh: () async {
        await Future.delayed(const Duration(milliseconds: 500));
      },
      child: ListView.builder(
        padding: const EdgeInsets.symmetric(vertical: AppTheme.spacingMd),
        itemCount: state.notifications.length,
        itemBuilder: (context, index) {
          final notification = state.notifications[index];
          return _NotificationTile(
            notification: notification,
            isDark: isDark,
            onTap: () => _handleNotificationTap(context, ref, notification),
            onDismiss: () => ref
                .read(notificationProvider.notifier)
                .deleteNotification(notification.id),
          );
        },
      ),
    );
  }

  void _handleNotificationTap(
    BuildContext context,
    WidgetRef ref,
    AppNotification notification,
  ) {
    if (!notification.isRead) {
      ref.read(notificationProvider.notifier).markAsRead(notification.id);
    }

    final externalUrl = notification.linkUrl;
    if (externalUrl != null && externalUrl.isNotEmpty) {
      launchSafeUrl(externalUrl);
      return;
    }

    final rawRoute = normalizeNotificationRoute(notification.resolvedRoute);
    if (rawRoute == null || rawRoute.isEmpty || rawRoute == '/notifications') {
      return;
    }

    final currentUser = ref.read(authProvider).user;
    final route = rewriteChatRouteForViewer(
      rawRoute,
      currentUserId: currentUser?.uid,
      recipientRole:
          (notification.data?['recipientRole'] ??
                  notification.data?['recipient_role'])
              ?.toString(),
      viewerIsTherapist: currentUser?.isTherapist == true,
    );

    if (route == '/') {
      context.go('/');
      return;
    }
    context.push(route);
  }

  void _showClearConfirmation(BuildContext context, WidgetRef ref) {
    final s = ref.read(stringsProvider);
    final isAr = ref.read(languageProvider).language == AppLanguage.arabic;
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(s.clearAll),
        content: Text(
          isAr
              ? 'هل أنت متأكد من حذف جميع الإشعارات؟ لا يمكن التراجع عن هذا الإجراء.'
              : 'Are you sure you want to delete all notifications? This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(s.cancel),
          ),
          TextButton(
            onPressed: () {
              ref.read(notificationProvider.notifier).clearAll();
              Navigator.pop(context);
            },
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: Text(s.clearAll),
          ),
        ],
      ),
    );
  }
}

class _NotificationTile extends ConsumerWidget {
  final AppNotification notification;
  final bool isDark;
  final VoidCallback onTap;
  final VoidCallback onDismiss;

  const _NotificationTile({
    required this.notification,
    required this.isDark,
    required this.onTap,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final langCode = ref.watch(languageProvider).locale.languageCode;
    final isAr = langCode == 'ar';
    final accent = _getTypeColor(notification.type, notification.data);

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTheme.spacingLg,
        vertical: AppTheme.spacingSm,
      ),
      child: Dismissible(
        key: Key(notification.id),
        direction: DismissDirection.endToStart,
        onDismissed: (_) => onDismiss(),
        background: Container(
          alignment: AlignmentDirectional.centerEnd,
          padding: const EdgeInsetsDirectional.only(end: 24),
          decoration: BoxDecoration(
            color: const Color(0xFFEF4444),
            borderRadius: BorderRadius.circular(20),
          ),
          child: const Icon(Icons.delete_outline_rounded, color: Colors.white),
        ),
        child: GlassCard(
          borderRadius: 20,
          padding: const EdgeInsets.all(16),
          onTap: onTap,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Zero-emoji Soft-Glass vector icon tile
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: isDark ? 0.22 : 0.12),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: accent.withValues(alpha: 0.25),
                  ),
                ),
                child: Center(
                  child: Icon(
                    _getTypeIcon(notification.type, notification.data),
                    color: accent,
                    size: 24,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              // Content
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      notification.displayTitle(langCode),
                      style: AppTypography.bodyMedium.copyWith(
                        fontWeight: notification.isRead
                            ? FontWeight.w600
                            : FontWeight.w800,
                        color: isDark
                            ? Colors.white
                            : const Color(0xFF0F172A),
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 6),
                    LinkifiedText(
                      notification.displayBody(langCode),
                      style: AppTypography.bodySmall.copyWith(
                        color: isDark
                            ? const Color(0xFF94A3B8)
                            : const Color(0xFF475569),
                        height: 1.4,
                      ),
                      linkColor: AppColors.primary,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (notification.linkUrl != null) ...[
                      const SizedBox(height: 8),
                      InkWell(
                        onTap: () => launchSafeUrl(notification.linkUrl!),
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(
                              alpha: isDark ? 0.2 : 0.1,
                            ),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: AppColors.primary.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.open_in_new_rounded,
                                size: 13,
                                color: AppColors.primary,
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  notification.linkLabel,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AppColors.primary,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Icon(
                          Icons.access_time_rounded,
                          size: 12,
                          color: isDark
                              ? const Color(0xFF64748B)
                              : const Color(0xFF94A3B8),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          timeago.format(notification.createdAt),
                          style: AppTypography.caption.copyWith(
                            color: isDark
                                ? const Color(0xFF64748B)
                                : const Color(0xFF94A3B8),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const Spacer(),
                        if (!notification.isRead)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              isAr ? 'جديد' : 'New',
                              style: const TextStyle(
                                color: AppColors.primary,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  IconData _getTypeIcon(NotificationType type, Map<String, dynamic>? data) {
    final rawType = data?['type']?.toString() ?? '';
    if (rawType == 'monthly_badge') return Icons.workspace_premium_rounded;
    if (rawType == 'challenge_ready') return Icons.timer_outlined;
    if (rawType == 'challenge_reward' || rawType == 'wallet_reward') {
      return Icons.monetization_on_rounded;
    }
    switch (type) {
      case NotificationType.booking:
        return Icons.calendar_today_rounded;
      case NotificationType.message:
        return Icons.chat_bubble_outline_rounded;
      case NotificationType.community:
        return Icons.groups_outlined;
      case NotificationType.mood:
        return Icons.self_improvement_rounded;
      case NotificationType.therapist:
        return Icons.support_agent_rounded;
      case NotificationType.payment:
        return Icons.credit_card_rounded;
      case NotificationType.system:
        return Icons.notifications_outlined;
      case NotificationType.call:
        return Icons.call_outlined;
      case NotificationType.crisis:
        return Icons.warning_amber_rounded;
    }
  }

  Color _getTypeColor(NotificationType type, Map<String, dynamic>? data) {
    final rawType = data?['type']?.toString() ?? '';
    if (rawType == 'monthly_badge' ||
        rawType == 'challenge_reward' ||
        rawType == 'wallet_reward') {
      return const Color(0xFFD49A2A);
    }
    if (rawType == 'challenge_ready') return AppColors.primary;
    switch (type) {
      case NotificationType.booking:
        return AppColors.primary;
      case NotificationType.message:
        return AppColors.moodCalm;
      case NotificationType.community:
        return AppColors.moodHappy;
      case NotificationType.mood:
        return AppColors.moodEnergetic;
      case NotificationType.therapist:
        return Colors.teal;
      case NotificationType.payment:
        return Colors.green;
      case NotificationType.system:
        return AppColors.primary;
      case NotificationType.call:
        return Colors.orange;
      case NotificationType.crisis:
        return Colors.red;
    }
  }
}
