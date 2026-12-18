import 'package:flutter_test/flutter_test.dart';
import 'package:sanad_app/core/services/notification_routing.dart';
import 'package:sanad_app/features/notifications/models/app_notification.dart';
import 'package:sanad_app/routes/app_routes.dart';

void main() {
  group('communityNotificationRoute (Spec 009)', () {
    test('routes official_sanad_post to official tab with postId', () {
      expect(
        communityNotificationRoute({
          'type': 'official_sanad_post',
          'postId': 'post_99',
        }),
        '/community?postId=post_99&tab=official',
      );
    });

    test('prefers explicit action_route or route when targeting community', () {
      expect(
        communityNotificationRoute({
          'type': 'community_comment',
          'route': '/community?postId=p_12',
        }),
        '/community?postId=p_12',
      );
      expect(
        communityNotificationRoute({
          'type': 'community_official_reply',
          'action_route': '/community?postId=p_77',
        }),
        '/community?postId=p_77',
      );
    });

    test('builds community route from postId fallback for reactions and new posts', () {
      expect(
        communityNotificationRoute({
          'type': 'community_reaction',
          'post_id': 'p_55',
        }),
        '/community?postId=p_55',
      );
      expect(
        communityNotificationRoute({
          'type': 'community_new_post',
          'postId': 'p_88',
        }),
        '/community?postId=p_88',
      );
    });

    test('returns null for unrelated notification types', () {
      expect(
        communityNotificationRoute({'type': 'monthly_badge'}),
        isNull,
      );
    });
  });

  group('gamificationNotificationRoute (Spec 008)', () {
    test('routes monthly_badge to /badges', () {
      expect(
        gamificationNotificationRoute({'type': 'monthly_badge'}),
        AppRoutes.badges,
      );
    });

    test('routes challenge_ready to home or custom action_route', () {
      expect(
        gamificationNotificationRoute({'type': 'challenge_ready'}),
        AppRoutes.home,
      );
      expect(
        gamificationNotificationRoute({
          'type': 'challenge_ready',
          'action_route': '/wallet',
        }),
        '/wallet',
      );
    });

    test('routes challenge_reward and wallet_reward to /wallet', () {
      expect(
        gamificationNotificationRoute({'type': 'challenge_reward'}),
        AppRoutes.wallet,
      );
      expect(
        gamificationNotificationRoute({'type': 'wallet_reward'}),
        AppRoutes.wallet,
      );
    });
  });

  group('AppNotification.resolvedRoute cross-spec deep links', () {
    test('resolves monthly_badge to /badges', () {
      final n = AppNotification(
        id: 'n1',
        userId: 'u1',
        title: 'وسام جديد',
        body: 'مبارك',
        type: NotificationType.system,
        createdAt: DateTime(2026, 12, 1),
        data: const {'type': 'monthly_badge'},
      );
      expect(n.resolvedRoute, AppRoutes.badges);
    });

    test('resolves challenge_ready to /', () {
      final n = AppNotification(
        id: 'n2',
        userId: 'u1',
        title: 'أكمل تحدي اليوم',
        body: 'مضت 10 ساعات',
        type: NotificationType.system,
        createdAt: DateTime(2026, 12, 1),
        data: const {'type': 'challenge_ready'},
      );
      expect(n.resolvedRoute, '/');
    });

    test('resolves official_sanad_post to official tab with postId', () {
      final n = AppNotification(
        id: 'n3',
        userId: 'u1',
        title: 'منشور رسمي',
        body: 'نصيحة اليوم',
        type: NotificationType.community,
        createdAt: DateTime(2026, 12, 1),
        data: const {'type': 'official_sanad_post', 'postId': 'p88'},
      );
      expect(n.resolvedRoute, '/community?postId=p88&tab=official');
    });
  });
}
