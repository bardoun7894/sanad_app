import 'package:firebase_auth/firebase_auth.dart' as firebase_auth;
import 'package:flutter_test/flutter_test.dart';
import 'package:sanad_app/features/auth/repositories/auth_repository.dart';

void main() {
  group('AuthRepository.mapFirebaseException (Spec 007 / US2)', () {
    const codes = [
      'email-already-in-use',
      'invalid-credential',
      'wrong-password',
      'user-not-found',
      'weak-password',
      'invalid-email',
      'too-many-requests',
      'network-request-failed',
      'operation-not-allowed',
      'user-disabled',
    ];

    test('returns non-empty localized Arabic, English, and French messages', () {
      for (final code in codes) {
        final ex = firebase_auth.FirebaseAuthException(code: code);
        final ar = AuthRepository.mapFirebaseException(ex, locale: 'ar');
        final en = AuthRepository.mapFirebaseException(ex, locale: 'en');
        final fr = AuthRepository.mapFirebaseException(ex, locale: 'fr');

        expect(ar, isNotEmpty, reason: 'AR missing for $code');
        expect(en, isNotEmpty, reason: 'EN missing for $code');
        expect(fr, isNotEmpty, reason: 'FR missing for $code');
        expect(ar, isNot(equals(en)), reason: 'AR should differ from EN for $code');
        expect(en, isNot(equals(fr)), reason: 'EN should differ from FR for $code');
      }
    });

    test('handles BILLING_NOT_ENABLED fallback gracefully', () {
      final ex = firebase_auth.FirebaseAuthException(
        code: 'internal-error',
        message: 'BILLING_NOT_ENABLED on project',
      );
      final ar = AuthRepository.mapFirebaseException(ex, locale: 'ar');
      final en = AuthRepository.mapFirebaseException(ex, locale: 'en');
      expect(ar, contains('البريد'));
      expect(en.toLowerCase(), contains('email'));
    });
  });
}
