import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sanad_app/features/admin/services/admin_chat_service.dart';
import 'package:sanad_app/features/admin/widgets/broadcast_notification_dialog.dart';
import 'package:sanad_app/features/admin/widgets/notification_destination_picker.dart';
import 'package:sanad_app/routes/app_routes.dart';

class _MockAdminChatService extends Mock implements AdminChatService {}

void main() {
  group('resolveNotificationTarget', () {
    test('returns empty target when mode is none', () {
      final result = resolveNotificationTarget(
        mode: NotificationLinkMode.none,
        selectedRoute: AppRoutes.subscription,
        rawLinkUrl: 'https://youtube.com/watch?v=123',
        rawLinkLabel: 'Watch',
      );
      expect(result.isValid, isTrue);
      expect(result.actionRoute, isNull);
      expect(result.linkUrl, isNull);
      expect(result.linkLabel, isNull);
    });

    test('returns actionRoute only when mode is inApp', () {
      final result = resolveNotificationTarget(
        mode: NotificationLinkMode.inApp,
        selectedRoute: AppRoutes.blog,
        rawLinkUrl: 'https://youtube.com/watch?v=123',
        rawLinkLabel: 'Watch',
      );
      expect(result.isValid, isTrue);
      expect(result.actionRoute, AppRoutes.blog);
      expect(result.linkUrl, isNull);
      expect(result.linkLabel, isNull);
    });

    test('rejects empty route when mode is inApp', () {
      final result = resolveNotificationTarget(
        mode: NotificationLinkMode.inApp,
        selectedRoute: '',
        rawLinkUrl: '',
        rawLinkLabel: '',
      );
      expect(result.isValid, isFalse);
      expect(result.validationError, isNotNull);
    });

    test('returns normalized URL and default Arabic label for externalUrl', () {
      final result = resolveNotificationTarget(
        mode: NotificationLinkMode.externalUrl,
        selectedRoute: AppRoutes.subscription,
        rawLinkUrl: 'https://youtu.be/abc123',
        rawLinkLabel: '',
      );
      expect(result.isValid, isTrue);
      expect(result.actionRoute, isNull);
      expect(result.linkUrl, 'https://youtu.be/abc123');
      expect(result.linkLabel, 'اضغط هنا');
    });

    test('rejects invalid URL for externalUrl', () {
      final result = resolveNotificationTarget(
        mode: NotificationLinkMode.externalUrl,
        selectedRoute: null,
        rawLinkUrl: 'javascript:alert(1)',
        rawLinkLabel: 'Click',
      );
      expect(result.isValid, isFalse);
      expect(result.validationError, isNotNull);
    });

    test('kNotificationDestinations covers all client-requested screens', () {
      final routes = kNotificationDestinations.map((o) => o.route).toSet();
      expect(routes, contains(AppRoutes.subscription));
      expect(routes, contains(AppRoutes.therapists));
      expect(routes, contains(AppRoutes.bookings));
      expect(routes, contains(AppRoutes.blog));
      expect(routes, contains(AppRoutes.exercises));
      expect(routes, contains(AppRoutes.psychologicalTests));
      expect(routes, contains(AppRoutes.sanadTube));
      expect(routes, contains(AppRoutes.sanadPodcast));
    });
  });

  group('BroadcastNotificationDialog', () {
    testWidgets('passes selected in-app actionRoute to broadcastNotificationToAllUsers', (
      tester,
    ) async {
      final mockService = _MockAdminChatService();
      when(
        () => mockService.broadcastNotificationToAllUsers(
          title: any(named: 'title'),
          body: any(named: 'body'),
          actionRoute: any(named: 'actionRoute'),
          linkUrl: any(named: 'linkUrl'),
          linkLabel: any(named: 'linkLabel'),
        ),
      ).thenAnswer(
        (_) async => const BroadcastReport(
          sentCount: 12,
          failedCount: 0,
          failedUserIds: [],
          errors: [],
        ),
      );

      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BroadcastNotificationDialog(chatService: mockService),
          ),
        ),
      );

      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'مقال جديد');
      await tester.enterText(fields.at(1), 'اقرأ المقال الجديد الآن');

      final inAppChip = find.text('صفحة داخل التطبيق · In-App');
      await tester.ensureVisible(inAppChip);
      await tester.pumpAndSettle();
      await tester.tap(inAppChip);
      await tester.pumpAndSettle();

      await tester.tap(find.text('إرسال للجميع'));
      await tester.pump();

      verify(
        () => mockService.broadcastNotificationToAllUsers(
          title: 'مقال جديد',
          body: 'اقرأ المقال الجديد الآن',
          actionRoute: AppRoutes.subscription,
          linkUrl: null,
          linkLabel: null,
        ),
      ).called(1);

      // Drain the 2-second auto-close delay timer cleanly.
      await tester.pump(const Duration(seconds: 3));
    });
  });
}
