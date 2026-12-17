import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/l10n/language_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/responsive.dart';
import '../models/activity_log.dart';
import '../providers/activity_log_provider.dart';
import '../providers/admin_provider.dart';
import '../providers/admin_users_provider.dart';
import '../utils/csv_download_stub.dart'
    if (dart.library.js_interop) '../utils/csv_download_web.dart';
import '../utils/users_csv.dart';
import '../widgets/admin_bento_ui.dart';

class _CollectionMeta {
  final String id;
  final String labelAr;
  final String labelEn;
  final IconData icon;
  final String? route;

  const _CollectionMeta({
    required this.id,
    required this.labelAr,
    required this.labelEn,
    required this.icon,
    this.route,
  });
}

const List<_CollectionMeta> _kTrackedCollections = [
  _CollectionMeta(
    id: 'users',
    labelAr: 'المستخدمون',
    labelEn: 'Users',
    icon: Icons.people_outline_rounded,
    route: '/admin/users',
  ),
  _CollectionMeta(
    id: 'therapists',
    labelAr: 'الأخصائيون',
    labelEn: 'Therapists',
    icon: Icons.psychology_alt_outlined,
    route: '/admin/therapists',
  ),
  _CollectionMeta(
    id: 'bookings',
    labelAr: 'الجلسات والحجوزات',
    labelEn: 'Bookings',
    icon: Icons.calendar_today_outlined,
    route: '/admin/bookings',
  ),
  _CollectionMeta(
    id: 'payments',
    labelAr: 'المدفوعات',
    labelEn: 'Payments',
    icon: Icons.payments_outlined,
    route: '/admin/payments',
  ),
  _CollectionMeta(
    id: 'content',
    labelAr: 'المقالات والتمارين',
    labelEn: 'Content & Exercises',
    icon: Icons.article_outlined,
    route: '/admin/cms/content',
  ),
  _CollectionMeta(
    id: 'daily_challenges',
    labelAr: 'التحديات اليومية',
    labelEn: 'Daily Challenges',
    icon: Icons.emoji_events_outlined,
    route: '/admin/cms/challenges',
  ),
  _CollectionMeta(
    id: 'daily_quotes',
    labelAr: 'النصائح اليومية',
    labelEn: 'Daily Tips',
    icon: Icons.lightbulb_outline_rounded,
    route: '/admin/cms/content',
  ),
  _CollectionMeta(
    id: 'posts',
    labelAr: 'منشورات المجتمع',
    labelEn: 'Community Posts',
    icon: Icons.forum_outlined,
    route: '/admin/community',
  ),
  _CollectionMeta(
    id: 'activity_logs',
    labelAr: 'سجل التدقيق',
    labelEn: 'Audit Logs',
    icon: Icons.history_rounded,
  ),
];

class DataOverviewSnapshot {
  final Map<String, int> collectionCounts;
  final Map<String, int> roleCounts;
  final int rawUsersDocs;
  final int excludedUsersDocs;
  final DateTime fetchedAt;

  const DataOverviewSnapshot({
    required this.collectionCounts,
    required this.roleCounts,
    this.rawUsersDocs = 0,
    this.excludedUsersDocs = 0,
    required this.fetchedAt,
  });

  int get totalDocuments =>
      collectionCounts.values.fold<int>(0, (sum, v) => sum + v);
}

final adminDataOverviewProvider = FutureProvider<DataOverviewSnapshot>((
  ref,
) async {
  final firestore = FirebaseFirestore.instance;

  Future<int> safeCount(Query<Map<String, dynamic>> query) async {
    try {
      final agg = await query.count().get();
      return agg.count ?? 0;
    } catch (_) {
      return 0;
    }
  }

  // Canonical users calculation matching Home, Users List & Notifications Studio:
  // exclude deleted, demo, and anonymous/guest accounts.
  final nonUserCollections =
      _kTrackedCollections.where((c) => c.id != 'users').toList();

  final results = await Future.wait([
    firestore.collection('users').get(),
    ...nonUserCollections.map((c) => safeCount(firestore.collection(c.id))),
  ]);

  final usersSnap = results[0] as QuerySnapshot<Map<String, dynamic>>;
  int canonicalUsers = 0;
  int excludedUsers = 0;
  int adminRoleCount = 0;
  int therapistRoleCount = 0;
  int regularUserRoleCount = 0;

  for (final doc in usersSnap.docs) {
    final data = doc.data();
    if (isDeletedUserData(data) || isDemoUser(data) || isGuestUserData(data)) {
      excludedUsers++;
      continue;
    }
    canonicalUsers++;
    final role = (data['role'] as String? ?? 'user').toLowerCase();
    if (role == 'admin') {
      adminRoleCount++;
    } else if (role == 'therapist') {
      therapistRoleCount++;
    } else {
      regularUserRoleCount++;
    }
  }

  final collectionCounts = <String, int>{'users': canonicalUsers};
  for (var i = 0; i < nonUserCollections.length; i++) {
    collectionCounts[nonUserCollections[i].id] = results[i + 1] as int;
  }

  final roleCounts = <String, int>{
    'admin': adminRoleCount,
    'therapist': therapistRoleCount,
    'user': regularUserRoleCount,
  };

  return DataOverviewSnapshot(
    collectionCounts: collectionCounts,
    roleCounts: roleCounts,
    rawUsersDocs: usersSnap.docs.length,
    excludedUsersDocs: excludedUsers,
    fetchedAt: DateTime.now(),
  );
});

/// Builds a CSV export string for the audit log table.
String buildAuditLogCsv(List<ActivityLog> logs) {
  String esc(String value) {
    final clean = value.replaceAll('\r\n', ' ').replaceAll('\n', ' ');
    if (clean.contains(',') || clean.contains('"')) {
      return '"${clean.replaceAll('"', '""')}"';
    }
    return clean;
  }

  final buf = StringBuffer()
    ..writeln('timestamp,type,actor_name,actor_uid,user_id,description');
  for (final log in logs) {
    buf.writeln(
      [
        esc(log.timestamp.toIso8601String()),
        esc(log.type.name),
        esc(log.userName),
        esc(log.actorUid ?? ''),
        esc(log.userId),
        esc(log.description),
      ].join(','),
    );
  }
  return buf.toString();
}

class DataManagementScreen extends ConsumerStatefulWidget {
  const DataManagementScreen({super.key});

  @override
  ConsumerState<DataManagementScreen> createState() =>
      _DataManagementScreenState();
}

class _DataManagementScreenState extends ConsumerState<DataManagementScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String _selectedCategory = 'all';
  bool _exporting = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool _matchesCategory(ActivityType type, String category) {
    switch (category) {
      case 'users':
        return type == ActivityType.userRegistered ||
            type == ActivityType.userUpdated ||
            type == ActivityType.userSuspended ||
            type == ActivityType.userDeleted;
      case 'therapists':
        return type == ActivityType.therapistApproved ||
            type == ActivityType.therapistRejected;
      case 'billing':
        return type == ActivityType.paymentVerified ||
            type == ActivityType.subscriptionAssigned ||
            type == ActivityType.subscriptionRevoked;
      case 'sessions':
        return type == ActivityType.bookingCreated ||
            type == ActivityType.sessionCompleted;
      case 'engagement':
        return type == ActivityType.moodLogged ||
            type == ActivityType.postCreated;
      case 'all':
      default:
        return true;
    }
  }

  String _activityTypeLabel(ActivityType type, bool isAr) {
    switch (type) {
      case ActivityType.sessionCompleted:
        return isAr ? 'جلسة مكتملة' : 'Session Completed';
      case ActivityType.bookingCreated:
        return isAr ? 'حجز جديد' : 'Booking Created';
      case ActivityType.moodLogged:
        return isAr ? 'تسجيل مزاج' : 'Mood Logged';
      case ActivityType.postCreated:
        return isAr ? 'منشور مجتمع' : 'Community Post';
      case ActivityType.userRegistered:
        return isAr ? 'تسجيل مستخدم' : 'User Registered';
      case ActivityType.userUpdated:
        return isAr ? 'تعديل مستخدم' : 'User Updated';
      case ActivityType.userSuspended:
        return isAr ? 'إيقاف حساب' : 'User Suspended';
      case ActivityType.userDeleted:
        return isAr ? 'حذف حساب' : 'User Deleted';
      case ActivityType.therapistApproved:
        return isAr ? 'اعتماد أخصائي' : 'Therapist Approved';
      case ActivityType.therapistRejected:
        return isAr ? 'رفض أخصائي' : 'Therapist Rejected';
      case ActivityType.paymentVerified:
        return isAr ? 'تأكيد دفع' : 'Payment Verified';
      case ActivityType.subscriptionAssigned:
        return isAr ? 'تفعيل اشتراك' : 'Subscription Assigned';
      case ActivityType.subscriptionRevoked:
        return isAr ? 'إلغاء اشتراك' : 'Subscription Revoked';
    }
  }

  Color _activityTypeColor(ActivityType type) {
    switch (type) {
      case ActivityType.therapistApproved:
      case ActivityType.paymentVerified:
      case ActivityType.subscriptionAssigned:
      case ActivityType.sessionCompleted:
        return AppColors.statusSuccess;
      case ActivityType.userSuspended:
      case ActivityType.userDeleted:
      case ActivityType.therapistRejected:
      case ActivityType.subscriptionRevoked:
        return AppColors.statusDanger;
      case ActivityType.bookingCreated:
      case ActivityType.userRegistered:
        return AppColors.primary;
      case ActivityType.userUpdated:
      case ActivityType.moodLogged:
      case ActivityType.postCreated:
        return const Color(0xFF0D9488);
    }
  }

  Future<void> _exportTextFile({
    required String content,
    required String filename,
    required bool isAr,
    required String successLabelAr,
    required String successLabelEn,
  }) async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      if (kIsWeb) {
        downloadCsvOnWeb(content, filename);
      } else {
        await Clipboard.setData(ClipboardData(text: content));
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            kIsWeb
                ? (isAr ? successLabelAr : successLabelEn)
                : (isAr
                    ? 'تم نسخ البيانات إلى الحافظة (التنزيل المباشر متاح على الويب)'
                    : 'Copied to clipboard (direct file download is enabled on Web)'),
          ),
          backgroundColor: AppColors.statusSuccess,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAr ? 'تعذر التصدير: $e' : 'Export failed: $e',
          ),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _exportUsersCsv(bool isAr) async {
    final notifier = ref.read(adminUsersProvider.notifier);
    if (ref.read(adminUsersProvider).users.isEmpty) {
      await notifier.loadUsers();
    }
    final users = ref.read(adminUsersProvider).users;
    final csv = buildUsersCsv(users);
    final stamp = DateFormat('yyyy-MM-dd').format(DateTime.now());
    await _exportTextFile(
      content: csv,
      filename: 'sanad_users_$stamp.csv',
      isAr: isAr,
      successLabelAr: 'تم تصدير دليل المستخدمين (${users.length} سجل)',
      successLabelEn: 'Exported Users Directory (${users.length} rows)',
    );
  }

  Future<void> _exportSnapshotJson(
    DataOverviewSnapshot snapshot,
    bool isAr,
  ) async {
    final payload = {
      'exported_at': DateTime.now().toIso8601String(),
      'total_documents': snapshot.totalDocuments,
      'collections': snapshot.collectionCounts,
      'roles': snapshot.roleCounts,
    };
    final jsonText = const JsonEncoder.withIndent('  ').convert(payload);
    final stamp = DateFormat('yyyy-MM-dd').format(DateTime.now());
    await _exportTextFile(
      content: jsonText,
      filename: 'sanad_data_manifest_$stamp.json',
      isAr: isAr,
      successLabelAr: 'تم تصدير ملخص قاعدة البيانات (JSON)',
      successLabelEn: 'Exported database manifest (JSON)',
    );
  }

  Future<void> _exportAuditCsv(List<ActivityLog> logs, bool isAr) async {
    final csv = buildAuditLogCsv(logs);
    final stamp = DateFormat('yyyy-MM-dd').format(DateTime.now());
    await _exportTextFile(
      content: csv,
      filename: 'sanad_audit_log_$stamp.csv',
      isAr: isAr,
      successLabelAr: 'تم تصدير سجل التدقيق (${logs.length} عملية)',
      successLabelEn: 'Exported audit log (${logs.length} entries)',
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isAr = ref.watch(languageProvider).language == AppLanguage.arabic;
    final isMobile = AdminResponsive.isMobile(context);

    final overviewAsync = ref.watch(adminDataOverviewProvider);
    final auditAsync = ref.watch(auditLogsProvider(100));

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SingleChildScrollView(
        padding: AdminResponsive.pagePadding(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(
              isDark: isDark,
              isAr: isAr,
              isMobile: isMobile,
              overview: overviewAsync.valueOrNull,
              logs: auditAsync.valueOrNull ?? const [],
            ),
            const SizedBox(height: 22),

            // 1. Live Firestore Collections & Export Tools
            _buildCollectionsSection(
              overviewAsync: overviewAsync,
              isDark: isDark,
              isAr: isAr,
            ),
            const SizedBox(height: 22),

            // 2. Roles & Permissions Matrix
            _buildRolesPermissionsSection(
              overviewAsync: overviewAsync,
              isDark: isDark,
              isAr: isAr,
            ),
            const SizedBox(height: 22),

            // 3. Full Searchable Audit Log Viewer
            _buildAuditLogSection(
              auditAsync: auditAsync,
              isDark: isDark,
              isAr: isAr,
            ),
            const SizedBox(height: 36),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader({
    required bool isDark,
    required bool isAr,
    required bool isMobile,
    required DataOverviewSnapshot? overview,
    required List<ActivityLog> logs,
  }) {
    return Wrap(
      spacing: 16,
      runSpacing: 12,
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.storage_rounded,
                      color: AppColors.primary,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Flexible(
                    child: Text(
                      isAr
                          ? 'إدارة البيانات والصلاحيات وسجل التدقيق'
                          : 'Data Management, Roles & Audit Log',
                      style: TextStyle(
                        fontSize: isMobile ? 20 : 25,
                        fontWeight: FontWeight.w800,
                        color: AdminBento.textPrimary(isDark),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                isAr
                    ? 'إحصائيات مباشرة لمجموعات Firestore، تصدير البيانات بصيغ CSV وJSON، مصفوفة الأدوار والصلاحيات، وسجل تدقيق كامل للعمليات الإدارية.'
                    : 'Live Firestore collection metrics, CSV/JSON data exports, role-permission overview, and searchable admin audit trail.',
                style: TextStyle(
                  fontSize: 13.5,
                  color: AdminBento.textSecondary(isDark),
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
        Wrap(
          spacing: 10,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: () {
                ref.invalidate(adminDataOverviewProvider);
                ref.invalidate(auditLogsProvider(100));
              },
              icon: const Icon(Icons.refresh_rounded, size: 17),
              label: Text(isAr ? 'تحديث الأرقام' : 'Refresh'),
            ),
            OutlinedButton.icon(
              onPressed: _exporting ? null : () => _exportUsersCsv(isAr),
              icon: const Icon(Icons.people_alt_outlined, size: 17),
              label: Text(isAr ? 'تصدير المستخدمين CSV' : 'Export Users CSV'),
            ),
            OutlinedButton.icon(
              onPressed: _exporting || overview == null
                  ? null
                  : () => _exportSnapshotJson(overview, isAr),
              icon: const Icon(Icons.data_object_rounded, size: 17),
              label: Text(isAr ? 'ملخص البيانات JSON' : 'Manifest JSON'),
            ),
            ElevatedButton.icon(
              onPressed: _exporting || logs.isEmpty
                  ? null
                  : () => _exportAuditCsv(logs, isAr),
              icon: const Icon(Icons.download_rounded, size: 17),
              label: Text(
                isAr ? 'تصدير سجل التدقيق CSV' : 'Export Audit CSV',
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildCollectionsSection({
    required AsyncValue<DataOverviewSnapshot> overviewAsync,
    required bool isDark,
    required bool isAr,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: AdminBento.cardDecoration(isDark),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isAr
                          ? 'نظرة عامة على مجموعات قاعدة البيانات (Firestore)'
                          : 'Live Firestore Collections',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AdminBento.textPrimary(isDark),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isAr
                          ? 'عدد السجلات الفعلي لكل مجموعة مع وصول سريع لشاشة الإدارة المختصة'
                          : 'Live aggregate document counts with direct links to each workspace',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AdminBento.textSecondary(isDark),
                      ),
                    ),
                  ],
                ),
              ),
              if (overviewAsync.valueOrNull != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    isAr
                        ? 'الإجمالي: ${overviewAsync.valueOrNull!.totalDocuments} سجل'
                        : 'Total: ${overviewAsync.valueOrNull!.totalDocuments} docs',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          overviewAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.symmetric(vertical: 28),
              child: Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              ),
            ),
            error: (e, _) => Text(
              isAr ? 'تعذر تحميل الإحصائيات: $e' : 'Failed to load counts: $e',
              style: const TextStyle(color: AppColors.error),
            ),
            data: (snapshot) => LayoutBuilder(
              builder: (context, constraints) {
                final cols = constraints.maxWidth > 1050
                    ? 3
                    : constraints.maxWidth > 620
                    ? 2
                    : 1;
                const spacing = 12.0;
                final itemWidth =
                    (constraints.maxWidth - spacing * (cols - 1)) / cols;
                return Wrap(
                  spacing: spacing,
                  runSpacing: spacing,
                  children: _kTrackedCollections.map((meta) {
                    final count = snapshot.collectionCounts[meta.id] ?? 0;
                    return SizedBox(
                      width: itemWidth,
                      child: InkWell(
                        onTap: meta.route != null
                            ? () => context.go(meta.route!)
                            : null,
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AdminBento.surfaceMuted(isDark),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: AdminBento.border(isDark),
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(9),
                                decoration: BoxDecoration(
                                  color: AppColors.primary.withValues(
                                    alpha: 0.12,
                                  ),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(
                                  meta.icon,
                                  color: AppColors.primary,
                                  size: 19,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      isAr ? meta.labelAr : meta.labelEn,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                        color: AdminBento.textPrimary(isDark),
                                      ),
                                    ),
                                    Text(
                                      meta.id == 'users'
                                          ? (isAr
                                              ? 'حسابات مسجّلة (مستبعد: ${snapshot.excludedUsersDocs} ضيف/تجريبي/محذوف)'
                                              : 'Registered users (${snapshot.excludedUsersDocs} guest/demo/deleted excl.)')
                                          : meta.id == 'therapists'
                                              ? (isAr
                                                  ? 'ملفات دليل الأخصائيين (therapists)'
                                                  : 'Directory profiles (therapists)')
                                              : meta.id,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        color: AdminBento.textSecondary(isDark),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    '$count',
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w800,
                                      color: AdminBento.textPrimary(isDark),
                                    ),
                                  ),
                                  if (meta.route != null)
                                    Icon(
                                      isAr
                                          ? Icons.arrow_back_ios_new_rounded
                                          : Icons.arrow_forward_ios_rounded,
                                      size: 11,
                                      color: AppColors.primary,
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRolesPermissionsSection({
    required AsyncValue<DataOverviewSnapshot> overviewAsync,
    required bool isDark,
    required bool isAr,
  }) {
    final roleCounts = overviewAsync.valueOrNull?.roleCounts ?? const {};
    final roles = [
      (
        key: 'admin',
        title: isAr ? 'المشرف (Admin)' : 'Admin',
        color: AppColors.primary,
        icon: Icons.admin_panel_settings_outlined,
        count: roleCounts['admin'],
        perms: isAr
            ? [
                'إدارة المستخدمين والأخصائيين واعتماد الحسابات',
                'اعتماد المدفوعات وتعديل الاشتراكات وإعدادات النظام',
                'نشر المحتوى والتحديات والإشعارات والاطلاع على رحلة المستخدم',
              ]
            : [
                'Manage users, therapists, and account approvals',
                'Verify payments, assign subscriptions, and edit system settings',
                'Publish CMS content, notifications, and view User Journey analytics',
              ],
      ),
      (
        key: 'therapist',
        title: isAr ? 'الأخصائي (Therapist)' : 'Therapist',
        color: const Color(0xFF0D9488),
        icon: Icons.medical_services_outlined,
        count: roleCounts['therapist'],
        perms: isAr
            ? [
                'إدارة الجدول والأوقات المتاحة وقبول/إتمام الجلسات',
                'التواصل مع العملاء المعينين والاطلاع على ملخص التقييمات',
                'مقيد ببوابة الأخصائي فقط — بدون صلاحيات إدارية عامة',
              ]
            : [
                'Manage availability schedule and confirm/complete sessions',
                'Message assigned clients and view consented clinical summaries',
                'Scoped to Therapist Portal only — no global admin privileges',
              ],
      ),
      (
        key: 'user',
        title: isAr ? 'المستخدم (User)' : 'User / Patient',
        color: const Color(0xFF0EA5E9),
        icon: Icons.person_outline_rounded,
        count: roleCounts['user'],
        perms: isAr
            ? [
                'تسجيل المزاج، التحديات اليومية، والمذكرات المشفّرة محلياً',
                'حجز الجلسات، المحادثة مع مساعد سند، والمشاركة في المجتمع',
                'التحكم الكامل بخصوصية بياناته وموافقة الذكاء الاصطناعي',
              ]
            : [
                'Mood tracking, daily challenges, and locally encrypted journal',
                'Book therapist sessions, Musaid Sanad AI chat, and community',
                'Full control over privacy preferences and AI data consent',
              ],
      ),
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: AdminBento.cardDecoration(isDark),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isAr
                        ? 'مصفوفة الأدوار والصلاحيات'
                        : 'Roles & Permissions Matrix',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AdminBento.textPrimary(isDark),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    isAr
                        ? 'توزيع الحسابات حسب الدور وصلاحيات كل فئة داخل النظام'
                        : 'Account breakdown by role and access scope across Sanad',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AdminBento.textSecondary(isDark),
                    ),
                  ),
                ],
              ),
              OutlinedButton.icon(
                onPressed: () => context.go('/admin/users'),
                icon: const Icon(Icons.manage_accounts_outlined, size: 17),
                label: Text(
                  isAr
                      ? 'إدارة الأدوار من شاشة المستخدمين'
                      : 'Manage Roles in Users',
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              final cols = constraints.maxWidth > 960 ? 3 : 1;
              const spacing = 14.0;
              final itemWidth =
                  (constraints.maxWidth - spacing * (cols - 1)) / cols;
              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: roles.map((r) {
                  return SizedBox(
                    width: itemWidth,
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AdminBento.surfaceMuted(isDark),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AdminBento.border(isDark)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: r.color.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(r.icon, color: r.color, size: 18),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  r.title,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: AdminBento.textPrimary(isDark),
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: r.color.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(99),
                                ),
                                child: Text(
                                  r.count != null ? '${r.count}' : '…',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: r.color,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          ...r.perms.map(
                            (p) => Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(
                                    Icons.check_circle_outline_rounded,
                                    size: 15,
                                    color: r.color,
                                  ),
                                  const SizedBox(width: 7),
                                  Expanded(
                                    child: Text(
                                      p,
                                      style: TextStyle(
                                        fontSize: 12.2,
                                        height: 1.38,
                                        color: AdminBento.textSecondary(isDark),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildAuditLogSection({
    required AsyncValue<List<ActivityLog>> auditAsync,
    required bool isDark,
    required bool isAr,
  }) {
    final categories = <(String, String)>[
      ('all', isAr ? 'الكل' : 'All'),
      ('therapists', isAr ? 'الأخصائيون' : 'Therapists'),
      ('users', isAr ? 'المستخدمون' : 'Users'),
      ('billing', isAr ? 'المدفوعات والاشتراكات' : 'Billing & Plans'),
      ('sessions', isAr ? 'الجلسات' : 'Sessions'),
      ('engagement', isAr ? 'التفاعل والمجتمع' : 'Engagement'),
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: AdminBento.cardDecoration(isDark),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isAr ? 'سجل التدقيق والعمليات الإدارية' : 'Admin Audit Log',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: AdminBento.textPrimary(isDark),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            isAr
                ? 'آخر 100 عملية مسجلة في النظام مع بحث فوري وتصفية حسب النوع'
                : 'Latest 100 recorded operations with instant search and category filters',
            style: TextStyle(
              fontSize: 12.5,
              color: AdminBento.textSecondary(isDark),
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 12,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 300,
                child: TextField(
                  controller: _searchController,
                  onChanged: (v) =>
                      setState(() => _searchQuery = v.trim().toLowerCase()),
                  decoration: InputDecoration(
                    isDense: true,
                    prefixIcon: const Icon(Icons.search_rounded, size: 19),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.close_rounded, size: 17),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _searchQuery = '');
                            },
                          )
                        : null,
                    hintText: isAr
                        ? 'ابحث باسم المنفذ أو الوصف أو المعرف...'
                        : 'Search actor, description, or UID...',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide(color: AdminBento.border(isDark)),
                    ),
                  ),
                ),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: categories.map((c) {
                  final selected = _selectedCategory == c.$1;
                  return ChoiceChip(
                    label: Text(c.$2),
                    selected: selected,
                    onSelected: (_) =>
                        setState(() => _selectedCategory = c.$1),
                    selectedColor: AppColors.primary.withValues(alpha: 0.16),
                    labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color: selected
                          ? AppColors.primary
                          : AdminBento.textPrimary(isDark),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
          const SizedBox(height: 16),
          auditAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.symmetric(vertical: 28),
              child: Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              ),
            ),
            error: (e, _) => Text(
              isAr ? 'تعذر تحميل سجل التدقيق: $e' : 'Failed to load logs: $e',
              style: const TextStyle(color: AppColors.error),
            ),
            data: (logs) {
              final filtered = logs.where((log) {
                if (!_matchesCategory(log.type, _selectedCategory)) {
                  return false;
                }
                if (_searchQuery.isEmpty) return true;
                return log.userName.toLowerCase().contains(_searchQuery) ||
                    log.description.toLowerCase().contains(_searchQuery) ||
                    log.userId.toLowerCase().contains(_searchQuery) ||
                    (log.actorUid?.toLowerCase().contains(_searchQuery) ??
                        false);
              }).toList();

              if (filtered.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 28),
                  child: Center(
                    child: Text(
                      isAr
                          ? 'لا توجد عمليات مطابقة للبحث أو التصفية الحالية'
                          : 'No audit entries match the current filter',
                      style: TextStyle(color: AdminBento.textSecondary(isDark)),
                    ),
                  ),
                );
              }

              final df = DateFormat('yyyy-MM-dd HH:mm');
              return ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: filtered.length,
                separatorBuilder: (_, __) => Divider(
                  height: 1,
                  color: AdminBento.border(isDark),
                ),
                itemBuilder: (context, idx) {
                  final log = filtered[idx];
                  final badgeColor = _activityTypeColor(log.type);
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: badgeColor.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(log.icon, size: 17, color: badgeColor),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 8,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    log.userName,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: AdminBento.textPrimary(isDark),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: badgeColor.withValues(alpha: 0.13),
                                      borderRadius: BorderRadius.circular(99),
                                    ),
                                    child: Text(
                                      _activityTypeLabel(log.type, isAr),
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: badgeColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Text(
                                log.description,
                                style: TextStyle(
                                  fontSize: 12.8,
                                  color: AdminBento.textSecondary(isDark),
                                ),
                              ),
                              if ((log.actorUid ?? log.userId).isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Text(
                                    'UID: ${log.actorUid ?? log.userId}',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontFamily: 'monospace',
                                      color: AdminBento.textSecondary(
                                        isDark,
                                      ).withValues(alpha: 0.75),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          df.format(log.timestamp),
                          style: TextStyle(
                            fontSize: 11.5,
                            color: AdminBento.textSecondary(isDark),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              );
            },
          ),
        ],
      ),
    );
  }
}
