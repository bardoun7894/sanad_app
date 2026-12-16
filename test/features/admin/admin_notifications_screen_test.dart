import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sanad_app/features/admin/screens/admin_notifications_screen.dart';
import 'package:sanad_app/features/admin/widgets/notification_destination_picker.dart';
import 'package:sanad_app/routes/app_routes.dart';

void main() {
  group('AdminNotificationsScreen & deep-link routing', () {
    test('AppRoutes exposes /admin/notifications and deep-link paths', () {
      expect(AppRoutes.adminNotifications, '/admin/notifications');
      expect(
        AppRoutes.psychTestItemPath('gad7'),
        '/psychological-tests/item/gad7',
      );
      expect(AppRoutes.contentItemPath('art-1'), '/content/item/art-1');
    });

    test('segment list matches all 8 backend audience segments', () {
      final keys = kAdminNotificationSegments.map((s) => s.key).toList();
      expect(keys, [
        'all',
        'premium',
        'free',
        'incomplete_profile',
        'active_7d',
        'inactive_14d',
        'therapists',
        'push_enabled',
      ]);
    });

    testWidgets('renders composer, live preview, targeting, and test-send CTA', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: AdminNotificationsScreen(
              loadOnInit: false,
              catalogItemsOverride: [
                NotificationContentOption(
                  id: 'art-1',
                  titleAr: 'مقال القلق',
                  category: NotificationContentCategory.article,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('استوديو الإشعارات والرسائل الفورية'), findsOneWidget);
      expect(find.text('معاينة الإشعار قبل الإرسال'), findsOneWidget);
      expect(find.text('إرسال تجريبي لحسابي'), findsOneWidget);
      expect(find.text('إرسال الحملة الآن'), findsOneWidget);

      await tester.enterText(find.byType(TextField).first, 'تنبيه مسائي');
      await tester.pump();
      expect(find.text('تنبيه مسائي'), findsWidgets);
    });
  });
}
