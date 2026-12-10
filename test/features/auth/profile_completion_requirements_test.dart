import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sanad_app/features/auth/utils/profile_completion_requirements.dart';

void main() {
  group('missingProfileFields (Spec 007 / US3)', () {
    test('Android requires both email and phone alongside full profile fields', () {
      final allExceptEmail = {...ProfileField.values}..remove(ProfileField.email);
      final missing = missingProfileFields(
        platform: TargetPlatform.android,
        isWeb: false,
        filled: allExceptEmail,
      );
      expect(missing, contains(ProfileField.email));

      final allFilled = missingProfileFields(
        platform: TargetPlatform.android,
        isWeb: false,
        filled: {...ProfileField.values},
      );
      expect(allFilled, isEmpty);
    });

    test('Web enforces both email and phone', () {
      final allExceptPhone = {...ProfileField.values}..remove(ProfileField.phone);
      final missing = missingProfileFields(
        platform: TargetPlatform.macOS,
        isWeb: true,
        filled: allExceptPhone,
      );
      expect(missing, contains(ProfileField.phone));
    });

    test('iOS keeps Guideline 5.1.1 minimal required fields (name, phone, email)', () {
      final minimalFilled = {
        ProfileField.firstName,
        ProfileField.lastName,
        ProfileField.phone,
        ProfileField.email,
      };
      final missing = missingProfileFields(
        platform: TargetPlatform.iOS,
        isWeb: false,
        filled: minimalFilled,
      );
      expect(missing, isEmpty);

      final withoutEmail = {...minimalFilled}..remove(ProfileField.email);
      expect(
        missingProfileFields(
          platform: TargetPlatform.iOS,
          isWeb: false,
          filled: withoutEmail,
        ),
        {ProfileField.email},
      );
    });
  });
}
