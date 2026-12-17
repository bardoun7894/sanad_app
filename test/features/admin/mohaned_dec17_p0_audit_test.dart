import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sanad_app/core/l10n/app_strings.dart';
import 'package:sanad_app/core/l10n/app_strings_en.dart';
import 'package:sanad_app/core/l10n/app_strings_fr.dart';
import 'package:sanad_app/features/admin/providers/admin_provider.dart';
import 'package:sanad_app/features/admin/providers/admin_users_provider.dart';
import 'package:sanad_app/features/admin/providers/signup_failures_provider.dart';
import 'package:sanad_app/features/admin/widgets/patient_gamification_card.dart';

void main() {
  group('P0 #1 — Canonical metrics & USD currency unity', () {
    test('monthlyRevenue labels use USD across AR, EN, and FR', () {
      expect(AppStrings.monthlyRevenue, contains('USD'));
      expect(AppStrings.monthlyRevenue, isNot(contains('ر.س')));
      expect(AppStringsEn.monthlyRevenue, contains('USD'));
      expect(AppStringsEn.monthlyRevenue, isNot(contains('SAR')));
      expect(AppStringsFr.monthlyRevenue, contains('USD'));
      expect(AppStringsFr.monthlyRevenue, isNot(contains('SAR')));
    });

    test('isPremiumUserData unifies flag and subscription_status', () {
      expect(isPremiumUserData({'is_premium': true}), isTrue);
      expect(isPremiumUserData({'subscription_status': 'active'}), isTrue);
      expect(isPremiumUserData({'subscription_status': 'premium'}), isTrue);
      expect(isPremiumUserData({'subscription_status': 'trialing'}), isTrue);
      expect(
        isPremiumUserData({'is_premium': false, 'subscription_status': 'free'}),
        isFalse,
      );
    });

    test('isDeletedUserData filters soft-deleted accounts', () {
      expect(isDeletedUserData({'is_deleted': true}), isTrue);
      expect(isDeletedUserData({'account_deleted': true}), isTrue);
      expect(isDeletedUserData({'is_deleted': false}), isFalse);
    });
  });

  group('P0 #4 — Full Wallet Transaction Log (WalletLedgerEntry)', () {
    test('parses admin deduction with exact reason and named admin executor', () {
      final entry = WalletLedgerEntry.fromMap('tx-admin-1', {
        'type': 'admin_deduct',
        'amount': -15,
        'balance_after': 5,
        'title_ar': 'خصم عملات ذهبية (استرداد مكافأة)',
        'title_en': 'Gold Coin Redemption / Deduction',
        'reason': 'استخدام خصم ١٠٪ على جلسة بتاريخ 17 ديسمبر',
        'actor_type': 'admin',
        'actor_name': 'Mohaned Rahma',
        'created_at': Timestamp.fromDate(DateTime.utc(2026, 12, 17, 10, 0)),
      });

      expect(entry.amount, -15);
      expect(entry.balanceAfter, 5);
      expect(entry.isAdminAction, isTrue);
      expect(entry.executorLabel(true), 'مسؤول: Mohaned Rahma');
      expect(entry.executorLabel(false), 'Admin: Mohaned Rahma');
      expect(
        entry.effectiveReason(true),
        'استخدام خصم ١٠٪ على جلسة بتاريخ 17 ديسمبر',
      );
    });

    test('parses legacy musaid_first_use doc with delta only and system executor', () {
      final entry = WalletLedgerEntry.fromMap('tx-sys-legacy', {
        'type': 'musaid_first_use',
        'delta': 1,
        'balance_after': 1,
        'date_key': '2026-12-10', // secret-scan:allow
      });

      expect(entry.amount, 1);
      expect(entry.isAdminAction, isFalse);
      expect(entry.executorLabel(true), 'النظام تلقائياً');
      expect(entry.executorLabel(false), 'System (auto)');
      expect(entry.effectiveReason(true), 'مكافأة أول استخدام لمساعد سند');
      expect(entry.sortTime, DateTime(2026, 12, 10));
    });
  });

  group('P1 #5 — Canonical incomplete profiles, missing fields & 4+ reminder alert', () {
    test('excludes staff roles and reports exact localized missing fields', () {
      final adminNoPhone = AdminUser(
        id: 'admin-1',
        role: 'admin',
        displayName: 'Admin',
        email: 'admin@sanad.app',
      );
      final therapistNoPhone = AdminUser(
        id: 'th-1',
        role: 'therapist',
        displayName: 'Dr. Ali',
        email: 'ali@sanad.app',
      );
      final patientMissingPhone = AdminUser(
        id: 'u-1',
        role: 'user',
        displayName: 'Sara',
        email: 'sara@sanad.app',
        profileReminderCount: 4,
        lastProfileReminderAt: DateTime(2026, 12, 16),
      );

      expect(isIncompleteProfile(adminNoPhone), isFalse);
      expect(isIncompleteProfile(therapistNoPhone), isFalse);
      expect(isIncompleteProfile(patientMissingPhone), isTrue);
      expect(patientMissingPhone.missingBasicProfileFields, ['phone']);
      expect(patientMissingPhone.hasProfileReminderNoResponseAlert, isTrue);
      expect(localizedMissingProfileField('name', true), 'الاسم');
      expect(localizedMissingProfileField('phone', true), 'الهاتف');
      expect(localizedMissingProfileField('email', true), 'البريد');
    });

    test('fetchCanonicalIncompleteProfiles matches AdminUsersProvider definition', () async {
      final fake = FakeFirebaseFirestore();
      await fake.collection('users').doc('complete').set({
        'role': 'user',
        'display_name': 'Sharaf Abubaker',
        'phone': '+249912345678',
        'email': 'sharaf@example.com',
        'auth_provider': 'google',
        'has_complete_profile': false,
      });
      await fake.collection('users').doc('incomplete-phone').set({
        'role': 'user',
        'display_name': 'Lina',
        'email': 'lina@example.com',
        'auth_provider': 'google',
        'profile_reminder_count': 4,
      });
      await fake.collection('users').doc('guest').set({
        'role': 'user',
        'auth_provider': 'anonymous',
      });
      await fake.collection('users').doc('demo').set({
        'role': 'user',
        'is_demo': true,
        'email': 'demo@example.com',
      });
      await fake.collection('users').doc('deleted').set({
        'role': 'user',
        'is_deleted': true,
        'email': 'deleted@example.com',
      });
      await fake.collection('users').doc('staff-admin').set({
        'role': 'admin',
        'display_name': 'Owner',
        'email': 'owner@sanad.app',
      });

      final incomplete = await fetchCanonicalIncompleteProfiles(fake);
      expect(incomplete.map((r) => r.uid).toList(), ['incomplete-phone']);
      expect(incomplete.single.missingFields, ['phone']);
      expect(incomplete.single.reminderCount, 4);
      expect(incomplete.single.hasNoResponseAlert, isTrue);
    });
  });
}
