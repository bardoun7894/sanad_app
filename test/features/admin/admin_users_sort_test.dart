import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sanad_app/features/admin/providers/admin_users_provider.dart';
import 'package:sanad_app/features/admin/screens/users_list_screen.dart';

AdminUser _user(String id, {DateTime? createdAt}) =>
    AdminUser(id: id, email: '$id@x.com', createdAt: createdAt);

void main() {
  group('sortUsersByCreatedAtDesc', () {
    test('orders newest first and puts null createdAt last', () {
      final users = [
        _user('a', createdAt: DateTime(2026, 1, 1)),
        _user('no_date_1'), // null createdAt
        _user('b', createdAt: DateTime(2026, 6, 1)),
        _user('no_date_2'), // null createdAt
        _user('c', createdAt: DateTime(2026, 3, 1)),
      ];

      sortUsersByCreatedAtDesc(users);

      // Dated docs come first, newest → oldest.
      expect(users[0].id, 'b'); // June
      expect(users[1].id, 'c'); // March
      expect(users[2].id, 'a'); // January
      // Null-createdAt docs (e.g. phone-only signups) are kept, placed last —
      // never dropped the way an orderBy('created_at') query would drop them.
      expect(users[3].id.startsWith('no_date'), isTrue);
      expect(users[4].id.startsWith('no_date'), isTrue);
    });

    test('handles empty and single-element lists', () {
      final empty = <AdminUser>[];
      sortUsersByCreatedAtDesc(empty);
      expect(empty, isEmpty);

      final single = [_user('only')];
      sortUsersByCreatedAtDesc(single);
      expect(single.single.id, 'only');
    });
  });

  group('AdminUser.fullName', () {
    test('prefers first+last over the legacy "User" placeholder', () {
      final u = AdminUser(
        id: '1',
        email: 'No Email',
        displayName: 'User',
        firstName: 'محمد',
        lastName: 'البردوني',
      );
      expect(u.fullName, 'محمد البردوني');
    });

    test('uses display_name when it is a real name', () {
      final u = AdminUser(id: '2', email: 'x', displayName: 'Sara Ali');
      expect(u.fullName, 'Sara Ali');
    });

    test('returns null when nothing usable exists', () {
      final u = AdminUser(id: '3', email: 'No Email');
      expect(u.fullName, isNull);
    });
  });

  group('isGuestUser', () {
    test('hides anonymous accounts', () {
      final u = AdminUser(id: 'g', email: 'No Email', authProvider: 'anonymous');
      expect(isGuestUser(u), isTrue);
    });

    test('hides not-yet-tagged guest (unknown provider, no email, no phone)', () {
      final u = AdminUser(id: 'g2', email: 'No Email', authProvider: 'unknown');
      expect(isGuestUser(u), isTrue);
    });

    test('keeps a Google user (has email)', () {
      final u = AdminUser(
          id: 'r1', email: 'real@gmail.com', authProvider: 'google');
      expect(isGuestUser(u), isFalse);
    });

    test('keeps a phone-only signup (has phone, no email)', () {
      final u = AdminUser(
          id: 'r2',
          email: 'No Email',
          phoneNumber: '+249123456789',
          authProvider: 'phone');
      expect(isGuestUser(u), isFalse);
    });

    test('keeps an incomplete Google user (email present, unknown provider)',
        () {
      // e.g. signed up with Google but never finished profile — still a real user.
      final u = AdminUser(id: 'r3', email: 'ola123@gmail.com');
      expect(isGuestUser(u), isFalse);
    });
  });

  group('hasBasicProfile / isIncompleteProfile & filterAdminUsers', () {
    test(
        'treats user with name + phone + email as complete even if hasCompleteProfile flag is false',
        () {
      // Regression for WA #108414 (e.g. Sharaf Abubaker): users with all 3
      // core fields must NOT show up under the "الملفات الناقصة" filter.
      final sharaf = AdminUser(
        id: 'sharaf',
        displayName: 'Sharaf Abubaker',
        phoneNumber: '+249912345678',
        email: 'sharaf@example.com',
        hasCompleteProfile: false,
      );
      expect(sharaf.hasBasicProfile, isTrue);
      expect(isIncompleteProfile(sharaf), isFalse);
    });

    test('accepts first+last name and whatsapp fallback as complete', () {
      final u = AdminUser(
        id: 'wa-user',
        displayName: 'User',
        firstName: 'أحمد',
        lastName: 'حسن',
        whatsappNumber: '+249900001111',
        email: 'ahmed@example.com',
        hasCompleteProfile: false,
      );
      expect(u.effectivePhoneNumber, '+249900001111');
      expect(u.hasBasicProfile, isTrue);
      expect(isIncompleteProfile(u), isFalse);
    });

    test('flags user as incomplete if missing any of name, phone, or email',
        () {
      final missingName = AdminUser(
        id: 'no-name',
        displayName: 'User',
        phoneNumber: '+249911111111',
        email: 'a@example.com',
        hasCompleteProfile: true,
      );
      final arabicPlaceholderName = AdminUser(
        id: 'ar-placeholder',
        displayName: 'مستخدم',
        phoneNumber: '+249911111111',
        email: 'b@example.com',
      );
      final missingPhone = AdminUser(
        id: 'no-phone',
        displayName: 'Sara Ali',
        email: 'sara@example.com',
        hasCompleteProfile: true,
      );
      final missingEmail = AdminUser(
        id: 'no-email',
        displayName: 'Omar Noor',
        phoneNumber: '+249922222222',
        email: 'No Email',
        hasCompleteProfile: true,
      );

      expect(isIncompleteProfile(missingName), isTrue);
      expect(isIncompleteProfile(arabicPlaceholderName), isTrue);
      expect(isIncompleteProfile(missingPhone), isTrue);
      expect(isIncompleteProfile(missingEmail), isTrue);
    });

    test('filterAdminUsers(profileFilter: incomplete) excludes complete profiles',
        () {
      final completeFlagFalse = AdminUser(
        id: 'complete-1',
        displayName: 'Sharaf Abubaker',
        phoneNumber: '+249912345678',
        email: 'sharaf@example.com',
        hasCompleteProfile: false,
      );
      final missingPhone = AdminUser(
        id: 'incomplete-phone',
        displayName: 'Lina',
        email: 'lina@example.com',
        hasCompleteProfile: false,
      );
      final missingEmail = AdminUser(
        id: 'incomplete-email',
        displayName: 'Tariq',
        phoneNumber: '+249933333333',
        email: 'No Email',
        hasCompleteProfile: true,
      );

      final result = filterAdminUsers(
        [completeFlagFalse, missingPhone, missingEmail],
        UsersFilter(profileFilter: 'incomplete'),
      );

      expect(result.map((u) => u.id).toList(), [
        'incomplete-phone',
        'incomplete-email',
      ]);
    });

    test(
        'fromFirestore skips legacy placeholder display_name when name/full_name is real',
        () async {
      final fakeFirestore = FakeFirebaseFirestore();
      await fakeFirestore.collection('users').doc('legacy-u1').set({
        'display_name': 'User',
        'name': 'Sharaf Abubaker',
        'phone': '+249912345678',
        'email': 'sharaf@example.com',
        'has_complete_profile': false,
      });
      final snap =
          await fakeFirestore.collection('users').doc('legacy-u1').get();
      final user = AdminUser.fromFirestore(snap);

      expect(user.fullName, 'Sharaf Abubaker');
      expect(user.hasBasicProfile, isTrue);
      expect(isIncompleteProfile(user), isFalse);
    });
  });
}
