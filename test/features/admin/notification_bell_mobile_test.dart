import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:sanad_app/core/l10n/language_provider.dart';
import 'package:sanad_app/features/admin/widgets/notification_bell.dart';
import 'package:sanad_app/features/auth/providers/auth_provider.dart';
import 'package:sanad_app/features/notifications/services/notification_service.dart';

void main() {
  testWidgets(
    'mobile NotificationBell Open Profile navigates without dismissing gold-coin milestone alert; Dismiss acknowledges explicitly',
    (tester) async {
      // Mobile viewport (< 768px) triggers _MobileNotificationSheet.
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final acknowledgedIds = <String>[];
      final fakeFirestore = FakeFirebaseFirestore();
      final alert = CoinMilestoneAlert(
        id: 'user_42_30',
        uid: 'user_42',
        userName: 'أحمد علي',
        coins: 30,
        threshold: 30,
        rewardLabelAr: 'خصم ٢٠٪ على جلسة',
        rewardLabelEn: '20% session discount',
        createdAt: DateTime.utc(2026, 12, 17, 10, 0),
      );

      final router = GoRouter(
        initialLocation: '/admin',
        routes: [
          GoRoute(
            path: '/admin',
            builder: (context, state) => const Scaffold(
              body: Center(child: NotificationBell()),
            ),
          ),
          GoRoute(
            path: '/admin/users/:uid',
            builder: (context, state) => Scaffold(
              body: Text('PROFILE:${state.pathParameters['uid']}'),
            ),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            languageProvider.overrideWith(
              (ref) => LanguageNotifier(initial: AppLanguage.arabic),
            ),
            currentUserProvider.overrideWithValue(null),
            notificationServiceProvider.overrideWithValue(
              NotificationService(firestore: fakeFirestore),
            ),
            unreadCoinMilestoneAlertsProvider.overrideWith(
              (ref) => Stream.value([alert]),
            ),
            acknowledgeCoinMilestoneAlertProvider.overrideWithValue(
              (alertId) async {
                acknowledgedIds.add(alertId);
              },
            ),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      // Open the mobile bottom sheet
      await tester.tap(find.byIcon(Icons.notifications_outlined));
      await tester.pumpAndSettle();

      expect(find.textContaining('أحمد علي وصل إلى 30 عملة'), findsOneWidget);
      expect(find.text('فتح ملف العميل'), findsOneWidget);

      // Tapping Open Profile must navigate to user profile WITHOUT dismissing alert
      await tester.tap(find.text('فتح ملف العميل'));
      await tester.pumpAndSettle();

      expect(find.text('PROFILE:user_42'), findsOneWidget);
      expect(
        acknowledgedIds,
        isEmpty,
        reason:
            'Opening user profile from mobile sheet must not auto-dismiss unresolved gold-coin milestone alert',
      );

      // Navigate back, re-open mobile sheet, and verify explicit Dismiss acknowledges the alert
      router.go('/admin');
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.notifications_outlined));
      await tester.pumpAndSettle();

      await tester.tap(find.text('تمت المراجعة'));
      await tester.pumpAndSettle();

      expect(acknowledgedIds, ['user_42_30']);
    },
  );
}
