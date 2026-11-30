import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sanad_app/features/auth/utils/login_sync_patch.dart';
import 'package:sanad_app/features/profile/models/user_profile.dart';
import 'package:sanad_app/features/profile/services/profile_service.dart';

void main() {
  group('buildExistingUserLoginPatch (Spec 007 / FR-007-1)', () {
    test('never overwrites existing custom name, avatar, or email on relogin', () {
      final patch = buildExistingUserLoginPatch(
        existingData: {
          'name': 'اختبار حفظ الاسم',
          'avatar_url': 'assets/images/avatars/avatar_2.png',
          'email': 'custom@sanad.app',
          'profile_customized': true,
        },
        authEmail: 'google-default@gmail.com',
        authDisplayName: 'Google Default Name',
        authPhotoUrl: 'https://lh3.googleusercontent.com/default.jpg',
        timestampValue: 'NOW',
      );

      expect(patch, {'last_login': 'NOW'});
      expect(patch.containsKey('name'), isFalse);
      expect(patch.containsKey('avatar_url'), isFalse);
      expect(patch.containsKey('email'), isFalse);
    });

    test('never overwrites non-empty name even on legacy docs without profile_customized', () {
      final patch = buildExistingUserLoginPatch(
        existingData: {
          'name': 'سارة أحمد',
          'avatar_url': 'https://storage.sanad.app/photo.jpg',
        },
        authEmail: 'sara@gmail.com',
        authDisplayName: 'Sara Google',
        authPhotoUrl: 'https://lh3.googleusercontent.com/sara.jpg',
        timestampValue: 'NOW',
      );

      expect(patch['last_login'], 'NOW');
      expect(patch['email'], 'sara@gmail.com');
      expect(patch.containsKey('name'), isFalse);
      expect(patch.containsKey('avatar_url'), isFalse);
    });

    test('backfills placeholder User name and missing avatar when not customized', () {
      final patch = buildExistingUserLoginPatch(
        existingData: {
          'name': 'User',
          'avatar_url': '',
          'email': '',
        },
        authEmail: 'new@gmail.com',
        authDisplayName: 'أحمد منصور',
        authPhotoUrl: 'https://lh3.googleusercontent.com/ahmed.jpg',
        timestampValue: 'NOW',
      );

      expect(patch['name'], 'أحمد منصور');
      expect(patch['avatar_url'], 'https://lh3.googleusercontent.com/ahmed.jpg');
      expect(patch['email'], 'new@gmail.com');
    });
  });

  group('ProfileService persistence (Spec 007)', () {
    test('saveUserProfile with markCustomized persists name, avatar, and flag across reload', () async {
      final fakeFs = FakeFirebaseFirestore();
      final service = ProfileService(firestore: fakeFs);
      final profile = UserProfile(
        id: 'u_test_1',
        name: 'اختبار حفظ الاسم',
        email: 'test@sanad.app',
        phone: '+249912345678',
        avatarUrl: 'assets/images/avatars/avatar_4.png',
        createdAt: DateTime(2026, 11, 30),
      );

      await service.saveUserProfile(profile, markCustomized: true);

      final raw = await fakeFs.collection('users').doc('u_test_1').get();
      expect(raw.data()?['profile_customized'], isTrue);
      expect(raw.data()?['display_name'], 'اختبار حفظ الاسم');

      final reloaded = await service.getUserProfile('u_test_1');
      expect(reloaded?.name, 'اختبار حفظ الاسم');
      expect(reloaded?.avatarUrl, 'assets/images/avatars/avatar_4.png');
    });
  });
}
