import 'package:flutter_test/flutter_test.dart';
import 'package:sanad_app/features/admin/models/activity_log.dart';
import 'package:sanad_app/features/admin/models/cms_models.dart';
import 'package:sanad_app/features/admin/providers/admin_provider.dart';
import 'package:sanad_app/features/admin/providers/admin_therapist_provider.dart';
import 'package:sanad_app/features/admin/screens/cms/cms_editor_helpers.dart';
import 'package:sanad_app/features/admin/screens/data_management_screen.dart';

void main() {
  group('computeTherapistWorkload', () {
    test('classifies available, busy, and full accurately', () {
      final low = computeTherapistWorkload(5, weeklyCapacity: 20);
      expect(low.status, TherapistWorkloadStatus.available);
      expect(low.utilizationPercent, 25);
      expect(low.label(true), 'متاح');
      expect(low.label(false), 'Available');

      final busy = computeTherapistWorkload(13, weeklyCapacity: 20);
      expect(busy.status, TherapistWorkloadStatus.busy);
      expect(busy.utilizationPercent, 65);
      expect(busy.label(true), 'مزدحم');

      final full = computeTherapistWorkload(19, weeklyCapacity: 20);
      expect(full.status, TherapistWorkloadStatus.full);
      expect(full.utilizationPercent, 95);
      expect(full.label(false), 'Full');
    });

    test('clamps invalid negative counts and zero capacity safely', () {
      final clamped = computeTherapistWorkload(-3, weeklyCapacity: 0);
      expect(clamped.activeSessionsThisWeek, 0);
      expect(clamped.weeklyCapacity, 1);
      expect(clamped.status, TherapistWorkloadStatus.available);
    });
  });

  group('buildAuditLogCsv', () {
    test('outputs header and escapes commas, quotes, and newlines', () {
      final csv = buildAuditLogCsv([
        ActivityLog(
          id: 'log-1',
          type: ActivityType.therapistApproved,
          userId: 't-1',
          userName: 'Dr. "Ali", PhD',
          description: 'Approved profile\nwith note, verified',
          timestamp: DateTime.utc(2026, 12, 16, 10, 30),
          actorUid: 'admin-42',
        ),
      ]);

      final lines = csv.trim().split('\n');
      expect(lines.length, 2);
      expect(
        lines[0],
        'timestamp,scope,type,actor_name,actor_uid,target_or_user_id,description',
      );
      expect(lines[1], contains('اعتماد أخصائي'));
      expect(lines[1], contains('"Dr. ""Ali"", PhD"'));
      expect(lines[1], contains('"Approved profile with note, verified"'));
      expect(lines[1], contains('admin-42'));
    });
  });

  group('CMS Editor Helpers', () {
    test('normalizeCmsTitle unifies Arabic orthography and whitespace', () {
      expect(
        normalizeCmsTitle('  إدارة   القلق  اليوميّة  '),
        normalizeCmsTitle('ادارة القلق اليوميه'),
      );
      expect(normalizeCmsTitle('  Hello   World '), 'hello world');
    });

    test('findDuplicateContentTitles detects Arabic & English matches and respects excludeId', () {
      final existing = [
        AppContent(
          id: 'c1',
          title: 'إدارة القلق اليومية',
          titleEn: 'Daily Anxiety Guide',
          category: 'القلق',
          type: ContentType.article,
          createdAt: DateTime(2026, 1, 1),
        ),
        AppContent(
          id: 'c2',
          title: 'تمرين التنفس العميق',
          titleEn: 'Deep Breathing Exercise',
          category: 'الاسترخاء',
          type: ContentType.exercise,
          createdAt: DateTime(2026, 1, 2),
        ),
      ];

      // Arabic orthographic match
      final dupAr = findDuplicateContentTitles(
        existing,
        titleAr: 'اداره القلق اليوميه',
        titleEn: '',
      );
      expect(dupAr.map((e) => e.id), ['c1']);

      // Excluded when editing self
      final editingSelf = findDuplicateContentTitles(
        existing,
        titleAr: 'اداره القلق اليوميه',
        titleEn: 'Daily Anxiety Guide',
        excludeId: 'c1',
      );
      expect(editingSelf, isEmpty);

      // Case-insensitive English match
      final dupEn = findDuplicateContentTitles(
        existing,
        titleAr: 'عنوان جديد',
        titleEn: '  deep breathing exercise ',
      );
      expect(dupEn.map((e) => e.id), ['c2']);
    });

    test('evaluateCmsReadiness scores all 5 readiness checks and templates pass all 5', () {
      final empty = evaluateCmsReadiness(
        titleAr: '',
        categoryAr: '',
        categoryEn: '',
        bodyAr: 'short',
        moodTags: const {},
        hasDuplicateTitle: true,
      );
      expect(empty.totalCount, 5);
      expect(empty.passedCount, 0);
      expect(empty.allPassed, isFalse);

      for (final tpl in kCmsContentTemplates) {
        final report = evaluateCmsReadiness(
          titleAr: tpl.titleAr,
          categoryAr: tpl.categoryAr,
          categoryEn: tpl.categoryEn,
          bodyAr: tpl.bodyAr,
          moodTags: tpl.moodTags.toSet(),
          hasDuplicateTitle: false,
        );
        expect(
          report.allPassed,
          isTrue,
          reason: 'Template ${tpl.id} should satisfy all readiness checks',
        );
      }
    });
  });

  group('isGuestUserData', () {
    test('flags anonymous and bare unknown accounts as guests', () {
      expect(isGuestUserData({'auth_provider': 'anonymous'}), isTrue);
      expect(isGuestUserData({'email': '', 'phone': ''}), isTrue);
      expect(
        isGuestUserData({'auth_provider': 'unknown', 'email': 'No Email'}),
        isTrue,
      );
    });

    test('keeps registered users with email, phone, or known provider', () {
      expect(
        isGuestUserData({'email': 'user@sanad.app'}),
        isFalse,
      );
      expect(
        isGuestUserData({'phone_number': '+966500000000'}),
        isFalse,
      );
      expect(
        isGuestUserData({'auth_provider': 'google'}),
        isFalse,
      );
    });
  });
}
