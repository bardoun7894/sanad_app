import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/link_text_parser.dart';
import '../../../routes/app_routes.dart';

/// How tapping an admin-sent notification routes the user.
enum NotificationLinkMode {
  /// Open the default notifications screen.
  none,

  /// Navigate directly to an in-app GoRouter destination (`action_route`).
  inApp,

  /// Launch an external http/https URL (`link_url`, e.g. a YouTube video).
  externalUrl,
}

/// Curated in-app destinations already registered in `user_router.dart`.
class NotificationDestinationOption {
  final String route;
  final String labelAr;
  final String labelEn;
  final IconData icon;

  const NotificationDestinationOption({
    required this.route,
    required this.labelAr,
    required this.labelEn,
    required this.icon,
  });

  String get displayLabel => '$labelAr · $labelEn';
}

/// Every route listed here is handled by both `FCMService._navigateFromNotification`
/// and `NotificationScreen._handleNotificationTap` on currently shipped mobile builds.
const List<NotificationDestinationOption> kNotificationDestinations = [
  NotificationDestinationOption(
    route: AppRoutes.subscription,
    labelAr: 'الاشتراكات والباقات والتجديد',
    labelEn: 'Subscriptions & Renewal',
    icon: Icons.workspace_premium_rounded,
  ),
  NotificationDestinationOption(
    route: AppRoutes.therapists,
    labelAr: 'المعالجون وحجز الجلسات',
    labelEn: 'Therapists & Booking',
    icon: Icons.psychology_rounded,
  ),
  NotificationDestinationOption(
    route: AppRoutes.bookings,
    labelAr: 'جلساتي وحجوزاتي',
    labelEn: 'My Bookings',
    icon: Icons.calendar_month_rounded,
  ),
  NotificationDestinationOption(
    route: AppRoutes.blog,
    labelAr: 'المدونة والمقالات',
    labelEn: 'Blog & Articles',
    icon: Icons.article_rounded,
  ),
  NotificationDestinationOption(
    route: AppRoutes.exercises,
    labelAr: 'التمارين',
    labelEn: 'Exercises',
    icon: Icons.self_improvement_rounded,
  ),
  NotificationDestinationOption(
    route: AppRoutes.psychologicalTests,
    labelAr: 'الاختبارات النفسية',
    labelEn: 'Psychological Tests',
    icon: Icons.quiz_rounded,
  ),
  NotificationDestinationOption(
    route: AppRoutes.sanadTube,
    labelAr: 'سند تيوب (الفيديوهات)',
    labelEn: 'Sanad Tube',
    icon: Icons.play_circle_rounded,
  ),
  NotificationDestinationOption(
    route: AppRoutes.sanadPodcast,
    labelAr: 'سند بودكاست',
    labelEn: 'Sanad Podcast',
    icon: Icons.podcasts_rounded,
  ),
  NotificationDestinationOption(
    route: AppRoutes.reels,
    labelAr: 'الريلز',
    labelEn: 'Reels',
    icon: Icons.video_library_rounded,
  ),
  NotificationDestinationOption(
    route: AppRoutes.community,
    labelAr: 'المجتمع',
    labelEn: 'Community',
    icon: Icons.groups_rounded,
  ),
  NotificationDestinationOption(
    route: AppRoutes.musaidSanad,
    labelAr: 'مساعد سند',
    labelEn: 'Musaid Sanad',
    icon: Icons.assistant_navigation,
  ),
  NotificationDestinationOption(
    route: AppRoutes.userSupportChat,
    labelAr: 'دعم سند',
    labelEn: 'Sanad Support',
    icon: Icons.support_agent_rounded,
  ),
  NotificationDestinationOption(
    route: AppRoutes.moodTracker,
    labelAr: 'متتبع المزاج',
    labelEn: 'Mood Tracker',
    icon: Icons.mood_rounded,
  ),
  NotificationDestinationOption(
    route: AppRoutes.journal,
    labelAr: 'اليوميات',
    labelEn: 'Journal',
    icon: Icons.menu_book_rounded,
  ),
  NotificationDestinationOption(
    route: AppRoutes.badges,
    labelAr: 'الإنجازات والشارات',
    labelEn: 'Badges',
    icon: Icons.military_tech_rounded,
  ),
  NotificationDestinationOption(
    route: AppRoutes.wallet,
    labelAr: 'المحفظة',
    labelEn: 'Wallet',
    icon: Icons.account_balance_wallet_rounded,
  ),
  NotificationDestinationOption(
    route: AppRoutes.home,
    labelAr: 'الصفحة الرئيسية',
    labelEn: 'Home',
    icon: Icons.home_rounded,
  ),
];

/// Validated payload fields derived from the admin's destination selection.
class ResolvedNotificationTarget {
  final String? actionRoute;
  final String? linkUrl;
  final String? linkLabel;
  final String? validationError;

  const ResolvedNotificationTarget({
    this.actionRoute,
    this.linkUrl,
    this.linkLabel,
    this.validationError,
  });

  bool get isValid => validationError == null;
}

/// Resolves mutually exclusive `actionRoute` vs `linkUrl` fields so a tap
/// destination is never ambiguous between in-app navigation and an external URL.
ResolvedNotificationTarget resolveNotificationTarget({
  required NotificationLinkMode mode,
  required String? selectedRoute,
  required String rawLinkUrl,
  required String rawLinkLabel,
}) {
  switch (mode) {
    case NotificationLinkMode.none:
      return const ResolvedNotificationTarget();
    case NotificationLinkMode.inApp:
      final route = selectedRoute?.trim() ?? '';
      if (route.isEmpty) {
        return const ResolvedNotificationTarget(
          validationError:
              'الرجاء اختيار صفحة داخل التطبيق / Please choose an in-app screen.',
        );
      }
      return ResolvedNotificationTarget(actionRoute: route);
    case NotificationLinkMode.externalUrl:
      final trimmedUrl = rawLinkUrl.trim();
      if (trimmedUrl.isEmpty) {
        return const ResolvedNotificationTarget(
          validationError:
              'الرجاء إدخال الرابط / Please enter the external URL.',
        );
      }
      final normalized = normalizeSafeUrl(trimmedUrl);
      if (normalized == null) {
        return const ResolvedNotificationTarget(
          validationError:
              'الرجاء إدخال رابط صحيح يبدأ بـ https:// / Please enter a valid https:// URL.',
        );
      }
      final trimmedLabel = rawLinkLabel.trim();
      return ResolvedNotificationTarget(
        linkUrl: normalized,
        linkLabel: trimmedLabel.isNotEmpty ? trimmedLabel : 'اضغط هنا',
      );
  }
}

/// Reusable destination picker section for Admin broadcast & direct-user
/// notification dialogs.
class NotificationDestinationSection extends StatelessWidget {
  final NotificationLinkMode mode;
  final String? selectedRoute;
  final TextEditingController linkLabelController;
  final TextEditingController linkUrlController;
  final bool enabled;
  final ValueChanged<NotificationLinkMode> onModeChanged;
  final ValueChanged<String?> onRouteChanged;

  const NotificationDestinationSection({
    super.key,
    required this.mode,
    required this.selectedRoute,
    required this.linkLabelController,
    required this.linkUrlController,
    required this.enabled,
    required this.onModeChanged,
    required this.onRouteChanged,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fieldFill = isDark ? AppColors.adminSurface : Colors.white;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppColors.primary.withValues(alpha: 0.2),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.near_me_rounded,
                size: 18,
                color: AppColors.primary,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'وجهة الإشعار عند الضغط (اختياري) · Tap Destination',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ChoiceChip(
                label: const Text('بدون توجيه · None'),
                selected: mode == NotificationLinkMode.none,
                onSelected: enabled
                    ? (_) => onModeChanged(NotificationLinkMode.none)
                    : null,
              ),
              ChoiceChip(
                label: const Text('صفحة داخل التطبيق · In-App'),
                selected: mode == NotificationLinkMode.inApp,
                onSelected: enabled
                    ? (_) {
                        onModeChanged(NotificationLinkMode.inApp);
                        if (selectedRoute == null) {
                          onRouteChanged(kNotificationDestinations.first.route);
                        }
                      }
                    : null,
              ),
              ChoiceChip(
                label: const Text('رابط خارجي · External URL'),
                selected: mode == NotificationLinkMode.externalUrl,
                onSelected: enabled
                    ? (_) => onModeChanged(NotificationLinkMode.externalUrl)
                    : null,
              ),
            ],
          ),
          if (mode == NotificationLinkMode.inApp) ...[
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: selectedRoute ?? kNotificationDestinations.first.route,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: 'اختر القسم داخل التطبيق / In-App Screen',
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                filled: true,
                fillColor: fieldFill,
              ),
              items: kNotificationDestinations
                  .map(
                    (opt) => DropdownMenuItem<String>(
                      value: opt.route,
                      child: Row(
                        children: [
                          Icon(opt.icon, size: 18, color: AppColors.primary),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              opt.displayLabel,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                  .toList(),
              onChanged: enabled ? onRouteChanged : null,
            ),
          ],
          if (mode == NotificationLinkMode.externalUrl) ...[
            const SizedBox(height: 12),
            TextField(
              controller: linkLabelController,
              enabled: enabled,
              maxLength: 60,
              decoration: InputDecoration(
                labelText: 'اسم غلاف الرابط (مثلاً: اضغط هنا)',
                hintText: 'اضغط هنا',
                counterText: '',
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                filled: true,
                fillColor: fieldFill,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: linkUrlController,
              enabled: enabled,
              keyboardType: TextInputType.url,
              decoration: InputDecoration(
                labelText: 'الرابط (URL — يوتيوب أو موقع)',
                hintText: 'https://youtube.com/...',
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                filled: true,
                fillColor: fieldFill,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
