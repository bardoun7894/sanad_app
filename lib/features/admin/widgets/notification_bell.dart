import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/l10n/language_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/responsive.dart';
import '../../notifications/models/app_notification.dart';
import '../../notifications/providers/notification_provider.dart';
import 'admin_bento_ui.dart';

/// Instant one-time admin alert emitted when a user crosses 15, 30, or 60 Gold Coins.
class CoinMilestoneAlert {
  final String id;
  final String uid;
  final String userName;
  final int coins;
  final int threshold;
  final String rewardLabelAr;
  final String rewardLabelEn;
  final DateTime createdAt;

  const CoinMilestoneAlert({
    required this.id,
    required this.uid,
    required this.userName,
    required this.coins,
    required this.threshold,
    required this.rewardLabelAr,
    required this.rewardLabelEn,
    required this.createdAt,
  });

  factory CoinMilestoneAlert.fromDoc(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final d = doc.data();
    final ts = d['created_at'];
    final created = ts is Timestamp ? ts.toDate() : DateTime.now();
    final threshold = (d['threshold'] as num?)?.toInt() ?? 15;
    return CoinMilestoneAlert(
      id: doc.id,
      uid: (d['uid'] as String?) ?? '',
      userName: (d['user_name'] as String?) ?? (d['uid'] as String?) ?? '',
      coins: (d['coins'] as num?)?.toInt() ?? threshold,
      threshold: threshold,
      rewardLabelAr: (d['reward_label_ar'] as String?) ??
          (threshold >= 60
              ? 'جلسة مجانية'
              : threshold >= 30
                  ? 'خصم ٢٠٪ على جلسة'
                  : 'خصم ١٠٪ على جلسة'),
      rewardLabelEn: (d['reward_label_en'] as String?) ??
          (threshold >= 60
              ? 'Free session'
              : threshold >= 30
                  ? '20% session discount'
                  : '10% session discount'),
      createdAt: created,
    );
  }
}

final unreadCoinMilestoneAlertsProvider =
    StreamProvider.autoDispose<List<CoinMilestoneAlert>>((ref) {
  return FirebaseFirestore.instance
      .collection('admin_coin_milestone_alerts')
      .where('acknowledged', isEqualTo: false)
      .snapshots()
      .map((snap) {
        final list = snap.docs.map(CoinMilestoneAlert.fromDoc).toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
        return list;
      });
});

Future<void> _acknowledgeMilestoneAlert(String alertId) async {
  try {
    await FirebaseFirestore.instance
        .collection('admin_coin_milestone_alerts')
        .doc(alertId)
        .update({
          'acknowledged': true,
          'acknowledged_at': FieldValue.serverTimestamp(),
        });
  } catch (_) {}
}

typedef AcknowledgeMilestoneAlertFn = Future<void> Function(String alertId);

final acknowledgeCoinMilestoneAlertProvider =
    Provider<AcknowledgeMilestoneAlertFn>(
      (ref) => _acknowledgeMilestoneAlert,
    );

class NotificationBell extends ConsumerWidget {
  final VoidCallback? onTap;

  const NotificationBell({super.key, this.onTap});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(languageProvider).language;
    final s = S(lang);
    final isAr = lang == AppLanguage.arabic;
    final notificationState = ref.watch(notificationProvider);
    final coinAlerts =
        ref.watch(unreadCoinMilestoneAlertsProvider).valueOrNull ?? const [];
    final unreadCount = notificationState.unreadCount + coinAlerts.length;

    return AdminHeaderIconButton(
      icon: Icons.notifications_outlined,
      tooltip: s.notifications,
      badgeCount: unreadCount,
      onTap: onTap ??
          () => _showNotificationsPanel(context, ref, s, isAr, coinAlerts),
    );
  }

  void _showNotificationsPanel(
    BuildContext context,
    WidgetRef ref,
    S strings,
    bool isAr,
    List<CoinMilestoneAlert> coinAlerts,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isMobile = AdminResponsive.isMobile(context);
    final notificationState = ref.read(notificationProvider);
    final notifications = List<AppNotification>.from(
      notificationState.notifications,
    )..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    // On mobile, use a bottom sheet instead of a positioned dialog
    if (isMobile) {
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (sheetContext) => _MobileNotificationSheet(
          isDark: isDark,
          isAr: isAr,
          strings: strings,
          notifications: notifications,
          coinAlerts: coinAlerts,
          ref: ref,
        ),
      );
      return;
    }

    showDialog(
      context: context,
      barrierColor: Colors.transparent,
      builder: (context) => Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              onTap: () => Navigator.pop(context),
              behavior: HitTestBehavior.opaque,
              child: Container(color: Colors.transparent),
            ),
          ),
          PositionedDirectional(
            top: 72,
            end: 24,
            child: Material(
              color: Colors.transparent,
              child: Container(
                width: 372,
                constraints: const BoxConstraints(maxHeight: 490),
                decoration: BoxDecoration(
                  color: AdminBento.surface(isDark),
                  borderRadius: BorderRadius.circular(AdminBento.cardRadius),
                  border: Border.all(color: AdminBento.border(isDark)),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF0F172A).withValues(alpha: 0.14),
                      blurRadius: 24,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Header
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Text(
                            strings.notifications,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: isDark
                                  ? AppColors.adminTextPrimary
                                  : AppColors.textPrimary,
                            ),
                          ),
                          const Spacer(),
                          TextButton(
                            onPressed: notifications.isEmpty
                                ? null
                                : () => ref
                                      .read(notificationProvider.notifier)
                                      .markAllAsRead(),
                            child: Text(
                              strings.markAllRead,
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Divider(
                      height: 1,
                      color: isDark ? AppColors.borderDark : AppColors.border,
                    ),
                    // Notification Items
                    Flexible(
                      child: notificationState.isLoading && coinAlerts.isEmpty
                          ? const Center(child: CircularProgressIndicator())
                          : notifications.isEmpty && coinAlerts.isEmpty
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Text(
                                  strings.noNotifications,
                                  style: TextStyle(
                                    color: isDark
                                        ? AppColors.adminTextSecondary
                                        : AppColors.textSecondary,
                                  ),
                                ),
                              ),
                            )
                          : ListView(
                              shrinkWrap: true,
                              padding: EdgeInsets.zero,
                              children: [
                                if (coinAlerts.isNotEmpty) ...[
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                                    child: Text(
                                      isAr
                                          ? 'تنبيهات عتبات العملات الذهبية (${coinAlerts.length})'
                                          : 'Gold Coin Milestone Alerts (${coinAlerts.length})',
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFFD97706),
                                      ),
                                    ),
                                  ),
                                  ...coinAlerts.map(
                                    (alert) => _CoinMilestoneAlertTile(
                                      alert: alert,
                                      isDark: isDark,
                                      isAr: isAr,
                                      onOpenProfile: () {
                                        Navigator.pop(context);
                                        context.go('/admin/users/${alert.uid}');
                                      },
                                      onDismiss: () {
                                        ref.read(
                                          acknowledgeCoinMilestoneAlertProvider,
                                        )(alert.id);
                                        Navigator.pop(context);
                                      },
                                    ),
                                  ),
                                  Divider(
                                    height: 1,
                                    color: isDark
                                        ? AppColors.borderDark
                                        : AppColors.border,
                                  ),
                                ],
                                ...notifications.map(
                                  (notification) => _NotificationItem(
                                    icon: _iconForType(notification.type),
                                    iconColor: _colorForType(notification.type),
                                    title: notification.title,
                                    subtitle: notification.body,
                                    time: _formatTimeAgo(
                                      notification.createdAt,
                                      strings,
                                    ),
                                    isUnread: !notification.isRead,
                                    isDark: isDark,
                                    onTap: () {
                                      ref
                                          .read(notificationProvider.notifier)
                                          .markAsRead(notification.id);
                                      Navigator.pop(context);
                                      context.go(notification.resolvedRoute);
                                    },
                                  ),
                                ),
                              ],
                            ),
                    ),
                    Divider(
                      height: 1,
                      color: isDark ? AppColors.borderDark : AppColors.border,
                    ),
                    // Footer
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: Text(
                          strings.viewAllNotifications,
                          style: TextStyle(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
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

  IconData _iconForType(NotificationType type) {
    switch (type) {
      case NotificationType.booking:
        return Icons.calendar_today_rounded;
      case NotificationType.message:
        return Icons.chat_rounded;
      case NotificationType.community:
        return Icons.forum_rounded;
      case NotificationType.mood:
        return Icons.mood_rounded;
      case NotificationType.therapist:
        return Icons.medical_services_rounded;
      case NotificationType.payment:
        return Icons.payments_rounded;
      case NotificationType.call:
        return Icons.call_rounded;
      case NotificationType.system:
        return Icons.notifications_rounded;
      case NotificationType.crisis:
        return Icons.warning_rounded;
    }
  }

  Color _colorForType(NotificationType type) {
    switch (type) {
      case NotificationType.booking:
        return AppColors.statusInfo;
      case NotificationType.message:
        return AppColors.primary;
      case NotificationType.community:
        return AppColors.statusSuccess;
      case NotificationType.mood:
        return AppColors.statusWarning;
      case NotificationType.therapist:
        return AppColors.statusInfo;
      case NotificationType.payment:
        return AppColors.statusSuccess;
      case NotificationType.call:
        return Colors.orange;
      case NotificationType.system:
        return AppColors.statusDanger;
      case NotificationType.crisis:
        return AppColors.error;
    }
  }

  String _formatTimeAgo(DateTime time, S strings) {
    final diff = DateTime.now().difference(time);
    if (diff.inMinutes < 60) {
      return '${diff.inMinutes}${strings.minutesAgo}';
    }
    if (diff.inHours < 24) {
      return '${diff.inHours}${strings.hoursAgo}';
    }
    return '${diff.inDays}${strings.daysAgo}';
  }
}

class _NotificationItem extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final String time;
  final bool isUnread;
  final bool isDark;
  final VoidCallback? onTap;

  const _NotificationItem({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.time,
    required this.isUnread,
    required this.isDark,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        color: isUnread
            ? (isDark
                  ? AppColors.primary.withValues(alpha: 0.05)
                  : AppColors.primary.withValues(alpha: 0.03))
            : Colors.transparent,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, size: 18, color: iconColor),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: isUnread
                                ? FontWeight.w600
                                : FontWeight.w500,
                            color: isDark
                                ? AppColors.adminTextPrimary
                                : AppColors.textPrimary,
                          ),
                        ),
                      ),
                      if (isUnread)
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: AppColors.primary,
                            shape: BoxShape.circle,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 13,
                      color: isDark
                          ? AppColors.adminTextSecondary
                          : AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    time,
                    style: TextStyle(
                      fontSize: 12,
                      color: isDark
                          ? AppColors.adminTextSecondary.withValues(alpha: 0.7)
                          : AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CoinMilestoneAlertTile extends StatelessWidget {
  final CoinMilestoneAlert alert;
  final bool isDark;
  final bool isAr;
  final VoidCallback onOpenProfile;
  final VoidCallback onDismiss;

  const _CoinMilestoneAlertTile({
    required this.alert,
    required this.isDark,
    required this.isAr,
    required this.onOpenProfile,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    final reward = isAr ? alert.rewardLabelAr : alert.rewardLabelEn;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      color: const Color(0xFFD97706).withValues(alpha: isDark ? 0.14 : 0.08),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: const Color(0xFFD97706).withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(
              Icons.monetization_on_rounded,
              size: 18,
              color: Color(0xFFD97706),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isAr
                      ? '${alert.userName} وصل إلى ${alert.coins} عملة'
                      : '${alert.userName} reached ${alert.coins} coins',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: isDark ? Colors.white : AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  isAr
                      ? 'مؤهل لـ $reward (عتبة ${alert.threshold} عملة)'
                      : 'Eligible for $reward (${alert.threshold} coin milestone)',
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark
                        ? AppColors.adminTextSecondary
                        : AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    FilledButton.tonalIcon(
                      onPressed: onOpenProfile,
                      icon: const Icon(Icons.person_outline_rounded, size: 14),
                      label: Text(
                        isAr ? 'فتح ملف العميل' : 'Open Profile',
                        style: const TextStyle(fontSize: 11.5),
                      ),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ),
                    TextButton(
                      onPressed: onDismiss,
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: Text(
                        isAr ? 'تمت المراجعة' : 'Dismiss',
                        style: const TextStyle(fontSize: 11.5),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Bottom sheet notification panel for mobile devices.
class _MobileNotificationSheet extends StatelessWidget {
  final bool isDark;
  final bool isAr;
  final S strings;
  final List<AppNotification> notifications;
  final List<CoinMilestoneAlert> coinAlerts;
  final WidgetRef ref;

  const _MobileNotificationSheet({
    required this.isDark,
    required this.isAr,
    required this.strings,
    required this.notifications,
    required this.coinAlerts,
    required this.ref,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.75,
      decoration: BoxDecoration(
        color: isDark ? AppColors.adminSurface : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        children: [
          // Drag handle
          Center(
            child: Container(
              margin: const EdgeInsets.only(top: 12, bottom: 8),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.2)
                    : Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          // Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    strings.notifications,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: isDark
                          ? AppColors.adminTextPrimary
                          : AppColors.textPrimary,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: notifications.isEmpty
                      ? null
                      : () => ref
                            .read(notificationProvider.notifier)
                            .markAllAsRead(),
                  child: Text(
                    strings.markAllRead,
                    style: TextStyle(fontSize: 13, color: AppColors.primary),
                  ),
                ),
              ],
            ),
          ),
          Divider(
            height: 1,
            color: isDark ? AppColors.borderDark : AppColors.border,
          ),
          // Notification list
          Expanded(
            child: notifications.isEmpty && coinAlerts.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        strings.noNotifications,
                        style: TextStyle(
                          color: isDark
                              ? AppColors.adminTextSecondary
                              : AppColors.textSecondary,
                        ),
                      ),
                    ),
                  )
                : ListView(
                    padding: EdgeInsets.zero,
                    children: [
                      if (coinAlerts.isNotEmpty) ...[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                          child: Text(
                            isAr
                                ? 'تنبيهات عتبات العملات الذهبية (${coinAlerts.length})'
                                : 'Gold Coin Milestone Alerts (${coinAlerts.length})',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFFD97706),
                            ),
                          ),
                        ),
                        ...coinAlerts.map(
                          (alert) => _CoinMilestoneAlertTile(
                            alert: alert,
                            isDark: isDark,
                            isAr: isAr,
                            onOpenProfile: () {
                              Navigator.pop(context);
                              context.go('/admin/users/${alert.uid}');
                            },
                            onDismiss: () {
                              ref.read(acknowledgeCoinMilestoneAlertProvider)(
                                alert.id,
                              );
                              Navigator.pop(context);
                            },
                          ),
                        ),
                      ],
                      ...notifications.map(
                        (notification) => _NotificationItem(
                          icon: _iconForType(notification.type),
                          iconColor: _colorForType(notification.type),
                          title: notification.title,
                          subtitle: notification.body,
                          time: _formatTimeAgo(notification.createdAt, strings),
                          isUnread: !notification.isRead,
                          isDark: isDark,
                          onTap: () {
                            ref
                                .read(notificationProvider.notifier)
                                .markAsRead(notification.id);
                            Navigator.pop(context);
                            context.go(notification.resolvedRoute);
                          },
                        ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  IconData _iconForType(NotificationType type) {
    switch (type) {
      case NotificationType.booking:
        return Icons.calendar_today_rounded;
      case NotificationType.message:
        return Icons.chat_rounded;
      case NotificationType.community:
        return Icons.forum_rounded;
      case NotificationType.mood:
        return Icons.mood_rounded;
      case NotificationType.therapist:
        return Icons.medical_services_rounded;
      case NotificationType.payment:
        return Icons.payments_rounded;
      case NotificationType.call:
        return Icons.call_rounded;
      case NotificationType.system:
        return Icons.notifications_rounded;
      case NotificationType.crisis:
        return Icons.warning_rounded;
    }
  }

  Color _colorForType(NotificationType type) {
    switch (type) {
      case NotificationType.booking:
        return AppColors.statusInfo;
      case NotificationType.message:
        return AppColors.primary;
      case NotificationType.community:
        return AppColors.statusSuccess;
      case NotificationType.mood:
        return AppColors.statusWarning;
      case NotificationType.therapist:
        return AppColors.statusInfo;
      case NotificationType.payment:
        return AppColors.statusSuccess;
      case NotificationType.call:
        return Colors.orange;
      case NotificationType.system:
        return AppColors.statusDanger;
      case NotificationType.crisis:
        return AppColors.error;
    }
  }

  String _formatTimeAgo(DateTime time, S strings) {
    final diff = DateTime.now().difference(time);
    if (diff.inMinutes < 60) {
      return '${diff.inMinutes}${strings.minutesAgo}';
    }
    if (diff.inHours < 24) {
      return '${diff.inHours}${strings.hoursAgo}';
    }
    return '${diff.inDays}${strings.daysAgo}';
  }
}
