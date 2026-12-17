import 'package:flutter_test/flutter_test.dart';
import 'package:sanad_app/features/admin/models/activity_log.dart';
import 'package:sanad_app/features/admin/models/rbac_permissions.dart';
import 'package:sanad_app/features/admin/services/admin_global_search_service.dart';
import 'package:sanad_app/features/admin/services/duplicate_message_guard.dart';
import 'package:sanad_app/features/admin/widgets/pre_publish_media_validator.dart';

void main() {
  group('Spec 018: RbacPermissionsMatrix', () {
    test('defaults grant owner all permissions and lock reveal_secrets to owner only', () {
      final matrix = RbacPermissionsMatrix.defaults();

      for (final spec in kRbacPermissionSpecs) {
        expect(matrix.hasPermission('owner', spec.key), isTrue);
      }
      expect(matrix.hasPermission('admin', 'manage_users'), isTrue);
      expect(matrix.hasPermission('admin', 'reveal_secrets'), isFalse);
      expect(matrix.hasPermission('therapist', 'manage_bookings'), isTrue);
      expect(matrix.hasPermission('therapist', 'manage_settings'), isFalse);
      expect(matrix.hasPermission('user', 'manage_bookings'), isFalse);
    });

    test('withPermission mutates editable roles but ignores owner and ownerOnly keys', () {
      final base = RbacPermissionsMatrix.defaults();

      // Cannot revoke owner permissions
      final attemptedOwner = base.withPermission(
        roleKey: 'owner',
        permissionKey: 'manage_users',
        enabled: false,
      );
      expect(attemptedOwner.hasPermission('owner', 'manage_users'), isTrue);

      // Cannot grant ownerOnly permission to admin
      final attemptedSecret = base.withPermission(
        roleKey: 'admin',
        permissionKey: 'reveal_secrets',
        enabled: true,
      );
      expect(attemptedSecret.hasPermission('admin', 'reveal_secrets'), isFalse);

      // Can toggle non-ownerOnly permissions on admin/therapist
      final updated = base.withPermission(
        roleKey: 'admin',
        permissionKey: 'manage_billing',
        enabled: false,
      );
      expect(updated.hasPermission('admin', 'manage_billing'), isFalse);
      expect(updated.hasPermission('admin', 'manage_users'), isTrue);
    });

    test('fromMap sanitizes stored owner and ownerOnly overrides', () {
      final loaded = RbacPermissionsMatrix.fromMap({
        'roles': {
          'owner': {'manage_users': false},
          'admin': {'reveal_secrets': true, 'manage_content': false},
          'therapist': {'view_analytics': true},
        },
        'updated_by_name': 'Mohaned',
      });

      expect(loaded.hasPermission('owner', 'manage_users'), isTrue);
      expect(loaded.hasPermission('admin', 'reveal_secrets'), isFalse);
      expect(loaded.hasPermission('admin', 'manage_content'), isFalse);
      expect(loaded.hasPermission('therapist', 'view_analytics'), isTrue);
      expect(loaded.updatedByName, 'Mohaned');
    });
  });

  group('Spec 018 & 021: ActivityLog separation and Arabic localization', () {
    test('separates admin actions from end-user activity events', () {
      final adminLog = ActivityLog.fromMap('a1', {
        'type': 'rbacUpdated',
        'user_id': 'admin_1',
        'user_name': 'Mohaned',
        'description': 'Updated RBAC matrix',
        'timestamp': DateTime.now().toIso8601String(),
      });
      final userLog = ActivityLog.fromMap('u1', {
        'type': 'moodLogged',
        'user_id': 'user_1',
        'user_name': 'Sara',
        'description': 'Logged mood: happy',
        'timestamp': DateTime.now().toIso8601String(),
      });

      expect(adminLog.isAdminAction, isTrue);
      expect(adminLog.logScope, 'admin');
      expect(userLog.isAdminAction, isFalse);
      expect(userLog.logScope, 'user');
    });

    test('localizes legacy English activity descriptions and relative time into Arabic', () {
      final blocked = ActivityLog(
        id: 'log1',
        type: ActivityType.userBlocked,
        userId: 'admin_1',
        userName: 'Admin',
        description: 'Blocked user Ahmad',
        timestamp: DateTime.now().subtract(const Duration(minutes: 5)),
        logScope: 'admin',
      );

      expect(blocked.localizedDescription(true), 'حظر المستخدم Ahmad');
      expect(blocked.localizedDescription(false), 'Blocked user Ahmad');
      expect(blocked.localizedTimeAgo(true), 'قبل 5 دقيقة');
      expect(blocked.localizedTimeAgo(false), '5 mins ago');
    });
  });

  group('Spec 020: AdminGlobalSearchService', () {
    test('normalizes Arabic forms and diacritics accurately', () {
      expect(
        AdminGlobalSearchService.normalizeQuery('  أحمد   الإدَارِيّة '),
        'احمد الاداريه',
      );
    });

    test('ranks exact > prefix > substring matches', () {
      final q = AdminGlobalSearchService.normalizeQuery('paypal');
      final exact = AdminGlobalSearchService.matchScore(q, ['PayPal']);
      final prefix = AdminGlobalSearchService.matchScore(q, ['PayPal Health']);
      final sub = AdminGlobalSearchService.matchScore(q, ['Gateway PayPal Config']);
      final none = AdminGlobalSearchService.matchScore(q, ['Freemius']);

      expect(exact, greaterThan(prefix));
      expect(prefix, greaterThan(sub));
      expect(sub, greaterThan(0));
      expect(none, 0);
    });

    test('finds admin pages in Arabic and English', () {
      final arMatches = AdminGlobalSearchService.searchPages('مدفوعات', isAr: true);
      expect(arMatches, isNotEmpty);
      expect(arMatches.first.route, '/admin/payments');

      final enMatches = AdminGlobalSearchService.searchPages('quotes', isAr: false);
      expect(enMatches, isNotEmpty);
      expect(enMatches.first.route, '/admin/cms/quotes');
    });
  });

  group('Spec 020: PrePublishMediaValidator', () {
    test('validates URL syntax properly', () {
      expect(PrePublishMediaValidator.validateUrlSyntax('').isValid, isTrue);
      expect(
        PrePublishMediaValidator.validateUrlSyntax('https://sanadtherapy.com/img.png').isValid,
        isTrue,
      );
      expect(
        PrePublishMediaValidator.validateUrlSyntax('ftp://invalid.com/a.png').isValid,
        isFalse,
      );
      expect(
        PrePublishMediaValidator.validateUrlSyntax('not-a-url').isValid,
        isFalse,
      );
    });

    test('computes centered aspect-ratio crop rectangle for wide and tall images', () {
      // Wide source (2000x1000) -> 1:1 square should crop horizontally centered
      final squareFromWide = PrePublishMediaValidator.computeCenterCropRect(
        sourceWidth: 2000,
        sourceHeight: 1000,
        targetAspectRatio: 1.0,
      );
      expect(squareFromWide.width, closeTo(1000, 0.01));
      expect(squareFromWide.height, closeTo(1000, 0.01));
      expect(squareFromWide.left, closeTo(500, 0.01));
      expect(squareFromWide.top, closeTo(0, 0.01));

      // Tall source (1000x2000) -> 16:9 should crop vertically centered
      final bannerFromTall = PrePublishMediaValidator.computeCenterCropRect(
        sourceWidth: 1000,
        sourceHeight: 2000,
        targetAspectRatio: 16 / 9,
      );
      expect(bannerFromTall.width, closeTo(1000, 0.01));
      expect(bannerFromTall.height, closeTo(562.5, 0.1));
      expect(bannerFromTall.left, closeTo(0, 0.01));
      expect(bannerFromTall.top, closeTo((2000 - 562.5) / 2, 0.1));
    });
  });

  group('Spec 020: DuplicateMessageGuard', () {
    test('normalizes Arabic variations and detects recent duplicate messages', () {
      final now = DateTime(2026, 12, 17, 15, 0);
      final result = DuplicateMessageGuard.detectInHistory(
        candidateText: 'مرحباً! تذكير   بجلستك   القادمة',
        recentMessages: [
          (
            text: 'مرحبا! تذكير بجلستك القادمه',
            sentAt: now.subtract(const Duration(hours: 2)),
          ),
          (
            text: 'رسالة قديمة مختلفة',
            sentAt: now.subtract(const Duration(hours: 1)),
          ),
        ],
        window: const Duration(hours: 24),
        now: now,
      );

      expect(result.isDuplicate, isTrue);
      expect(result.matchCount, 1);
      expect(result.lastSentAt, now.subtract(const Duration(hours: 2)));
    });

    test('ignores identical messages outside the configured time window', () {
      final now = DateTime(2026, 12, 17, 15, 0);
      final result = DuplicateMessageGuard.detectInHistory(
        candidateText: 'تذكير بالموعد',
        recentMessages: [
          (
            text: 'تذكير بالموعد',
            sentAt: now.subtract(const Duration(days: 10)),
          ),
        ],
        window: const Duration(days: 7),
        now: now,
      );

      expect(result.isDuplicate, isFalse);
      expect(result.matchCount, 0);
    });
  });
}
