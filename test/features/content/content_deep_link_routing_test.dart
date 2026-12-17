import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:sanad_app/core/services/notification_routing.dart';
import 'package:sanad_app/features/admin/widgets/notification_destination_picker.dart';
import 'package:sanad_app/features/content/models/content_models.dart';
import 'package:sanad_app/features/content/screens/content_deep_link_screens.dart';
import 'package:sanad_app/routes/app_routes.dart';

void main() {
  group('normalizeNotificationRoute', () {
    test('preserves specific content and psych-test deep-link routes', () {
      expect(
        normalizeNotificationRoute('/content/item/O30IxLcOIAHYB04yiOOo'),
        '/content/item/O30IxLcOIAHYB04yiOOo',
      );
      expect(
        normalizeNotificationRoute(' /psychological-tests/item/gad7 '),
        '/psychological-tests/item/gad7',
      );
    });

    test('normalizes legacy aliases and missing leading slash', () {
      expect(normalizeNotificationRoute('/home'), AppRoutes.home);
      expect(normalizeNotificationRoute('home'), AppRoutes.home);
      expect(
        normalizeNotificationRoute('/support-chat'),
        AppRoutes.userSupportChat,
      );
      expect(normalizeNotificationRoute('blog'), '/blog');
    });

    test('returns null for null or blank strings', () {
      expect(normalizeNotificationRoute(null), isNull);
      expect(normalizeNotificationRoute(''), isNull);
      expect(normalizeNotificationRoute('   '), isNull);
    });
  });

  group('ContentItem.fromJson numeric tolerance', () {
    test('accepts double duration_minutes from Firestore without throwing', () {
      final item = ContentItem.fromJson({
        'id': 'O30IxLcOIAHYB04yiOOo',
        'title': 'مقال اختبار',
        'content_text': 'نص المقال',
        'type': 'article',
        'duration_minutes': 5.0,
      });
      expect(item.id, 'O30IxLcOIAHYB04yiOOo');
      expect(item.durationMinutes, 5);
    });
  });

  group('Deep-link GoRouter matching & error fallback', () {
    testWidgets('matches /content/item/:contentId and /psychological-tests/item/:testId', (
      tester,
    ) async {
      final router = GoRouter(
        initialLocation: AppRoutes.contentItemPath('O30IxLcOIAHYB04yiOOo'),
        errorBuilder: (context, state) =>
            RouteNotFoundFallbackScreen(attemptedPath: state.uri.path),
        routes: [
          GoRoute(
            path: AppRoutes.home,
            builder: (_, _) => const Scaffold(body: Text('HOME_SCREEN')),
          ),
          GoRoute(
            path: AppRoutes.blog,
            builder: (_, _) => const Scaffold(body: Text('BLOG_SCREEN')),
          ),
          GoRoute(
            path: AppRoutes.contentItem,
            builder: (_, state) => Scaffold(
              body: Text('CONTENT:${state.pathParameters['contentId']}'),
            ),
          ),
          GoRoute(
            path: AppRoutes.psychTestItem,
            builder: (_, state) => Scaffold(
              body: Text('TEST:${state.pathParameters['testId']}'),
            ),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        ProviderScope(child: MaterialApp.router(routerConfig: router)),
      );
      await tester.pumpAndSettle();

      expect(find.text('CONTENT:O30IxLcOIAHYB04yiOOo'), findsOneWidget);

      router.go(AppRoutes.psychTestItemPath('gad7'));
      await tester.pumpAndSettle();
      expect(find.text('TEST:gad7'), findsOneWidget);
    });

    testWidgets('RouteNotFoundFallbackScreen shows localized fallback and section CTA for /content/* paths', (
      tester,
    ) async {
      final router = GoRouter(
        initialLocation: '/content/legacy/missing-id',
        errorBuilder: (context, state) =>
            RouteNotFoundFallbackScreen(attemptedPath: state.uri.path),
        routes: [
          GoRoute(
            path: AppRoutes.home,
            builder: (_, _) => const Scaffold(body: Text('HOME_SCREEN')),
          ),
          GoRoute(
            path: AppRoutes.blog,
            builder: (_, _) => const Scaffold(body: Text('BLOG_SCREEN')),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        ProviderScope(child: MaterialApp.router(routerConfig: router)),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('GoException'), findsNothing);
      expect(find.text('تعذر فتح هذه الصفحة'), findsOneWidget);
      expect(find.text('تصفح المقالات والمحتوى'), findsOneWidget);
      expect(find.text('العودة للرئيسية'), findsOneWidget);

      await tester.tap(find.text('تصفح المقالات والمحتوى'));
      await tester.pumpAndSettle();
      expect(find.text('BLOG_SCREEN'), findsOneWidget);
    });
  });

  group('NotificationDestinationSection compatibility notice', () {
    testWidgets('shows v1.2.1+ compatibility warning in specificContent mode', (
      tester,
    ) async {
      final labelCtrl = TextEditingController();
      final urlCtrl = TextEditingController();
      addTearDown(() {
        labelCtrl.dispose();
        urlCtrl.dispose();
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: NotificationDestinationSection(
                mode: NotificationLinkMode.specificContent,
                selectedRoute: '/content/item/O30IxLcOIAHYB04yiOOo',
                linkLabelController: labelCtrl,
                linkUrlController: urlCtrl,
                enabled: true,
                onModeChanged: (_) {},
                onRouteChanged: (_) {},
                specificItems: const [
                  NotificationContentOption(
                    id: 'O30IxLcOIAHYB04yiOOo',
                    titleAr: 'مقال القلق',
                    category: NotificationContentCategory.article,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('v1.2.1'), findsOneWidget);
    });
  });
}
