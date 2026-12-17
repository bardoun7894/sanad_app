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
import '../widgets/rbac_permissions_matrix_card.dart';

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
    id: 'admin_audit_logs',
    labelAr: 'سجل التدقيق الإداري',
    labelEn: 'Admin Audit Logs',
    icon: Icons.admin_panel_settings_outlined,
  ),
  _CollectionMeta(
    id: 'activity_logs',
    labelAr: 'سجل نشاط المستخدمين',
    labelEn: 'User Activity Logs',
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
    if (role == 'admin' || role == 'owner') {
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

/// Builds a CSV export string for either the Admin Audit Log or User Activity Log.
String buildAuditLogCsv(List<ActivityLog> logs, {bool isAr = true}) {
  String esc(String value) {
    final clean = value.replaceAll('\r\n', ' ').replaceAll('\n', ' ');
    if (clean.contains(',') || clean.contains('"')) {
      return '"${clean.replaceAll('"', '""')}"';
    }
    return clean;
  }

  final buf = StringBuffer()
    ..writeln(
      'timestamp,scope,type,actor_name,actor_uid,target_or_user_id,description',
    );
  for (final log in logs) {
    buf.writeln(
      [
        esc(log.timestamp.toIso8601String()),
        esc(log.logScope),
        esc(log.localizedTypeLabel(isAr)),
        esc(log.actorName ?? log.userName),
        esc(log.actorUid ?? ''),
        esc(log.targetId?.isNotEmpty == true ? log.targetId! : log.userId),
        esc(log.localizedDescription(isAr)),
      ].join(','),
    );
  }
  return buf.toString();
}

enum _AuditDateRange { all, today, last7Days, last30Days, custom }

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
  String _selectedActor = 'all';
  _AuditDateRange _dateRange = _AuditDateRange.all;
  DateTimeRange? _customRange;
  bool _showAdminAuditTab = true;
  bool _exporting = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool _matchesCategory(ActivityType type, String category) {
    switch (category) {
      case 'security':
        return type == ActivityType.settingsChanged ||
            type == ActivityType.rbacUpdated ||
            type == ActivityType.secretRevealed ||
            type == ActivityType.apiKeysUpdated ||
            type == ActivityType.roleChanged;
      case 'users':
        return type == ActivityType.userRegistered ||
            type == ActivityType.userUpdated ||
            type == ActivityType.userSuspended ||
            type == ActivityType.userBlocked ||
            type == ActivityType.userUnblocked ||
            type == ActivityType.userDeleted;
      case 'therapists':
        return type == ActivityType.therapistApproved ||
            type == ActivityType.therapistRejected;
      case 'billing':
        return type == ActivityType.paymentVerified ||
            type == ActivityType.subscriptionAssigned ||
            type == ActivityType.subscriptionRevoked;
      case 'content':
        return type == ActivityType.campaignCreated ||
            type == ActivityType.campaignCancelled ||
            type == ActivityType.reportGenerated;
      case 'sessions':
        return type == ActivityType.bookingCreated ||
            type == ActivityType.bookingCancelled ||
            type == ActivityType.sessionCompleted;
      case 'engagement':
        return type == ActivityType.moodLogged ||
            type == ActivityType.postCreated;
      case 'all':
      default:
        return true;
    }
  }

  bool _matchesDateRange(DateTime ts) {
    final now = DateTime.now();
    switch (_dateRange) {
      case _AuditDateRange.all:
        return true;
      case _AuditDateRange.today:
        return ts.year == now.year &&
            ts.month == now.month &&
            ts.day == now.day;
      case _AuditDateRange.last7Days:
        return ts.isAfter(now.subtract(const Duration(days: 7)));
      case _AuditDateRange.last30Days:
        return ts.isAfter(now.subtract(const Duration(days: 30)));
      case _AuditDateRange.custom:
        if (_customRange == null) return true;
        final start = DateTime(
          _customRange!.start.year,
          _customRange!.start.month,
          _customRange!.start.day,
        );
        final end = DateTime(
          _customRange!.end.year,
          _customRange!.end.month,
          _customRange!.end.day,
          23,
          59,
          59,
        );
        return !ts.isBefore(start) && !ts.isAfter(end);
    }
  }

  List<ActivityLog> _applyAuditFilters(List<ActivityLog> logs, bool isAr) {
    final filtered = logs.where((log) {
      if (!_matchesCategory(log.type, _selectedCategory)) return false;
      if (!_matchesDateRange(log.timestamp)) return false;
      final actorLabel = (log.actorName?.isNotEmpty == true
              ? log.actorName!
              : log.userName)
          .trim();
      if (_selectedActor != 'all' && actorLabel != _selectedActor) {
        return false;
      }
      if (_searchQuery.isEmpty) return true;
      final localizedDesc = log.localizedDescription(isAr).toLowerCase();
      final typeLabel = log.localizedTypeLabel(isAr).toLowerCase();
      return actorLabel.toLowerCase().contains(_searchQuery) ||
          log.description.toLowerCase().contains(_searchQuery) ||
          localizedDesc.contains(_searchQuery) ||
          typeLabel.contains(_searchQuery) ||
          log.userId.toLowerCase().contains(_searchQuery) ||
          (log.targetId?.toLowerCase().contains(_searchQuery) ?? false) ||
          (log.actorUid?.toLowerCase().contains(_searchQuery) ?? false);
    }).toList()
      ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return filtered;
  }

  Color _activityTypeColor(ActivityType type) {
    switch (type) {
      case ActivityType.therapistApproved:
      case ActivityType.paymentVerified:
      case ActivityType.subscriptionAssigned:
      case ActivityType.sessionCompleted:
      case ActivityType.userUnblocked:
      case ActivityType.campaignCreated:
        return AppColors.statusSuccess;
      case ActivityType.userSuspended:
      case ActivityType.userBlocked:
      case ActivityType.userDeleted:
      case ActivityType.therapistRejected:
      case ActivityType.subscriptionRevoked:
      case ActivityType.bookingCancelled:
      case ActivityType.campaignCancelled:
      case ActivityType.secretRevealed:
        return AppColors.statusDanger;
      case ActivityType.settingsChanged:
      case ActivityType.rbacUpdated:
      case ActivityType.apiKeysUpdated:
      case ActivityType.roleChanged:
        return AppColors.statusWarning;
      case ActivityType.bookingCreated:
      case ActivityType.userRegistered:
      case ActivityType.reportGenerated:
        return AppColors.primary;
      case ActivityType.userUpdated:
      case ActivityType.moodLogged:
      case ActivityType.postCreated:
      case ActivityType.other:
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
    final csv = buildAuditLogCsv(logs, isAr: isAr);
    final stamp = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final filename = _showAdminAuditTab
        ? 'sanad-admin-audit-log-$stamp.csv'
        : 'sanad-user-activity-log-$stamp.csv';
    await _exportTextFile(
      content: csv,
      filename: filename,
      isAr: isAr,
      successLabelAr: _showAdminAuditTab
          ? 'تم تصدير سجل التدقيق الإداري (${logs.length} عملية)'
          : 'تم تصدير سجل نشاط المستخدمين (${logs.length} سجل)',
      successLabelEn: _showAdminAuditTab
          ? 'Exported Admin Audit Log (${logs.length} entries)'
          : 'Exported User Activity Log (${logs.length} entries)',
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isAr = ref.watch(languageProvider).language == AppLanguage.arabic;
    final isMobile = AdminResponsive.isMobile(context);

    final overviewAsync = ref.watch(adminDataOverviewProvider);
    final adminAuditAsync = ref.watch(adminAuditLogsProvider(150));
    final userActivityAsync = ref.watch(endUserActivityLogsProvider(150));

    final activeAsync =
        _showAdminAuditTab ? adminAuditAsync : userActivityAsync;
    final activeFilteredLogs = _applyAuditFilters(
      activeAsync.valueOrNull ?? const [],
      isAr,
    );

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
              filteredLogs: activeFilteredLogs,
            ),
            const SizedBox(height: 22),

            // 1. Live Firestore Collections & Export Tools
            _buildCollectionsSection(
              overviewAsync: overviewAsync,
              isDark: isDark,
              isAr: isAr,
            ),
            const SizedBox(height: 22),

            // 2. Interactive Editable Roles & Permissions Matrix (Spec 018 #11)
            RbacPermissionsMatrixCard(
              roleUserCounts: overviewAsync.valueOrNull?.roleCounts ?? const {},
            ),
            const SizedBox(height: 22),

            // 3. Separated Chronological Admin Audit Log vs User Activity Log
            _buildAuditLogSection(
              adminAuditAsync: adminAuditAsync,
              userActivityAsync: userActivityAsync,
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
    required List<ActivityLog> filteredLogs,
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
                    ? 'إحصائيات مباشرة لمجموعات Firestore، تصدير البيانات بصيغ CSV وJSON، مصفوفة صلاحيات قابلة للتعديل، وسجل تدقيق إداري منفصل زمنياً.'
                    : 'Live Firestore collection metrics, CSV/JSON data exports, editable RBAC matrix, and separated chronological audit trail.',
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
                ref.invalidate(adminAuditLogsProvider(150));
                ref.invalidate(endUserActivityLogsProvider(150));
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
              onPressed: _exporting || filteredLogs.isEmpty
                  ? null
                  : () => _exportAuditCsv(filteredLogs, isAr),
              icon: const Icon(Icons.download_rounded, size: 17),
              label: Text(
                _showAdminAuditTab
                    ? (isAr
                        ? 'تصدير السجل الإداري (${filteredLogs.length})'
                        : 'Export Admin Audit (${filteredLogs.length})')
                    : (isAr
                        ? 'تصدير نشاط المستخدمين (${filteredLogs.length})'
                        : 'Export User Activity (${filteredLogs.length})'),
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

  Widget _buildAuditLogSection({
    required AsyncValue<List<ActivityLog>> adminAuditAsync,
    required AsyncValue<List<ActivityLog>> userActivityAsync,
    required bool isDark,
    required bool isAr,
  }) {
    final activeAsync =
        _showAdminAuditTab ? adminAuditAsync : userActivityAsync;
    final adminCount = adminAuditAsync.valueOrNull?.length ?? 0;
    final userCount = userActivityAsync.valueOrNull?.length ?? 0;

    final categories = _showAdminAuditTab
        ? <(String, String)>[
            ('all', isAr ? 'الكل' : 'All'),
            ('security', isAr ? 'الأمان والإعدادات' : 'Security & Settings'),
            ('therapists', isAr ? 'الأخصائيون' : 'Therapists'),
            ('users', isAr ? 'المستخدمون' : 'Users'),
            ('billing', isAr ? 'المدفوعات والاشتراكات' : 'Billing & Plans'),
            ('content', isAr ? 'المحتوى والإشعارات' : 'Content & Push'),
          ]
        : <(String, String)>[
            ('all', isAr ? 'الكل' : 'All'),
            ('users', isAr ? 'التسجيلات' : 'Registrations'),
            ('sessions', isAr ? 'الجلسات والحجوزات' : 'Sessions & Bookings'),
            ('engagement', isAr ? 'المزاج والمجتمع' : 'Mood & Community'),
          ];

    final rawLogs = activeAsync.valueOrNull ?? const <ActivityLog>[];
    final actors = <String>{
      for (final log in rawLogs)
        if ((log.actorName?.isNotEmpty == true ? log.actorName! : log.userName)
            .trim()
            .isNotEmpty)
          (log.actorName?.isNotEmpty == true ? log.actorName! : log.userName)
              .trim(),
    }.toList()
      ..sort();
    final effectiveSelectedActor =
        (_selectedActor == 'all' || actors.contains(_selectedActor))
            ? _selectedActor
            : 'all';
    final filtered = _applyAuditFilters(rawLogs, isAr);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: AdminBento.cardDecoration(isDark),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 10,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isAr
                        ? 'سجل التدقيق الإداري ونشاط المستخدمين'
                        : 'Admin Audit Log & User Activity',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AdminBento.textPrimary(isDark),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    isAr
                        ? 'فصل كامل ومرتب زمنياً (الأحدث أولاً) بين عمليات الإدارة وتفاعلات المستخدمين مع تصفية متقدمة وتصدير CSV.'
                        : 'Separated chronological feeds (newest first) for Admin Audit actions vs End-User activity with filters and CSV export.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AdminBento.textSecondary(isDark),
                    ),
                  ),
                ],
              ),
              SegmentedButton<bool>(
                segments: [
                  ButtonSegment<bool>(
                    value: true,
                    icon: const Icon(
                      Icons.admin_panel_settings_outlined,
                      size: 16,
                    ),
                    label: Text(
                      isAr
                          ? 'سجل التدقيق الإداري ($adminCount)'
                          : 'Admin Audit ($adminCount)',
                    ),
                  ),
                  ButtonSegment<bool>(
                    value: false,
                    icon: const Icon(Icons.people_outline_rounded, size: 16),
                    label: Text(
                      isAr
                          ? 'نشاط المستخدمين ($userCount)'
                          : 'User Activity ($userCount)',
                    ),
                  ),
                ],
                selected: {_showAdminAuditTab},
                onSelectionChanged: (selection) {
                  if (selection.isEmpty) return;
                  setState(() {
                    _showAdminAuditTab = selection.first;
                    _selectedCategory = 'all';
                    _selectedActor = 'all';
                  });
                },
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Search + Actor + Date Range bar
          Wrap(
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 280,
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
                        ? 'ابحث بالمنفذ أو نوع العملية أو المعرف...'
                        : 'Search actor, action, description, or ID...',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide(color: AdminBento.border(isDark)),
                    ),
                  ),
                ),
              ),
              if (actors.isNotEmpty)
                SizedBox(
                  width: 210,
                  child: DropdownButtonFormField<String>(
                    initialValue: effectiveSelectedActor,
                    isExpanded: true,
                    decoration: InputDecoration(
                      isDense: true,
                      labelText: isAr ? 'المنفّذ / الحساب' : 'Actor',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 10,
                      ),
                    ),
                    items: [
                      DropdownMenuItem(
                        value: 'all',
                        child: Text(isAr ? 'كل الحسابات' : 'All Actors'),
                      ),
                      ...actors.map(
                        (a) => DropdownMenuItem(
                          value: a,
                          child: Text(a, overflow: TextOverflow.ellipsis),
                        ),
                      ),
                    ],
                    onChanged: (val) =>
                        setState(() => _selectedActor = val ?? 'all'),
                  ),
                ),
              DropdownButtonHideUnderline(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AdminBento.border(isDark)),
                  ),
                  child: DropdownButton<_AuditDateRange>(
                    value: _dateRange,
                    items: [
                      DropdownMenuItem(
                        value: _AuditDateRange.all,
                        child: Text(isAr ? 'كل الأوقات' : 'All Time'),
                      ),
                      DropdownMenuItem(
                        value: _AuditDateRange.today,
                        child: Text(isAr ? 'اليوم' : 'Today'),
                      ),
                      DropdownMenuItem(
                        value: _AuditDateRange.last7Days,
                        child: Text(isAr ? 'آخر 7 أيام' : 'Last 7 Days'),
                      ),
                      DropdownMenuItem(
                        value: _AuditDateRange.last30Days,
                        child: Text(isAr ? 'آخر 30 يوماً' : 'Last 30 Days'),
                      ),
                      DropdownMenuItem(
                        value: _AuditDateRange.custom,
                        child: Text(
                          _customRange == null
                              ? (isAr ? 'نطاق مخصص...' : 'Custom Range...')
                              : '${DateFormat('MM/dd').format(_customRange!.start)} - ${DateFormat('MM/dd').format(_customRange!.end)}',
                        ),
                      ),
                    ],
                    onChanged: (val) async {
                      if (val == null) return;
                      if (val == _AuditDateRange.custom) {
                        final picked = await showDateRangePicker(
                          context: context,
                          firstDate: DateTime(2024),
                          lastDate: DateTime.now().add(const Duration(days: 1)),
                          initialDateRange: _customRange,
                        );
                        if (picked != null && mounted) {
                          setState(() {
                            _customRange = picked;
                            _dateRange = _AuditDateRange.custom;
                          });
                        }
                      } else {
                        setState(() => _dateRange = val);
                      }
                    },
                  ),
                ),
              ),
              OutlinedButton.icon(
                onPressed: _exporting || filtered.isEmpty
                    ? null
                    : () => _exportAuditCsv(filtered, isAr),
                icon: const Icon(Icons.download_rounded, size: 16),
                label: Text(
                  isAr
                      ? 'تصدير النتائج (${filtered.length})'
                      : 'Export Filtered (${filtered.length})',
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Category chips
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: categories.map((c) {
              final selected = _selectedCategory == c.$1;
              return ChoiceChip(
                label: Text(c.$2),
                selected: selected,
                onSelected: (_) => setState(() => _selectedCategory = c.$1),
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
          const SizedBox(height: 16),

          activeAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.symmetric(vertical: 28),
              child: Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              ),
            ),
            error: (e, _) => Text(
              isAr ? 'تعذر تحميل السجل: $e' : 'Failed to load logs: $e',
              style: const TextStyle(color: AppColors.error),
            ),
            data: (_) {
              if (filtered.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 28),
                  child: Center(
                    child: Text(
                      isAr
                          ? 'لا توجد عمليات مطابقة للبحث أو التصفية الحالية'
                          : 'No log entries match the current filter',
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
                  final displayActor = log.actorName?.isNotEmpty == true
                      ? log.actorName!
                      : log.userName;
                  final refId = (log.targetId?.isNotEmpty == true)
                      ? log.targetId!
                      : (log.actorUid ?? log.userId);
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
                                    displayActor,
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
                                      log.localizedTypeLabel(isAr),
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: badgeColor,
                                      ),
                                    ),
                                  ),
                                  if (log.actorRole != null &&
                                      log.actorRole!.isNotEmpty)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AdminBento.surfaceMuted(isDark),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        log.actorRole == 'owner'
                                            ? (isAr ? 'مالك' : 'Owner')
                                            : (isAr ? 'مشرف' : 'Admin'),
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w600,
                                          color: AdminBento.textSecondary(
                                            isDark,
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Text(
                                log.localizedDescription(isAr),
                                style: TextStyle(
                                  fontSize: 12.8,
                                  color: AdminBento.textSecondary(isDark),
                                ),
                              ),
                              if (refId.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Text(
                                    isAr ? 'المرجع: $refId' : 'Ref: $refId',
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
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              df.format(log.timestamp),
                              style: TextStyle(
                                fontSize: 11.5,
                                color: AdminBento.textSecondary(isDark),
                              ),
                            ),
                            Text(
                              log.localizedTimeAgo(isAr),
                              style: TextStyle(
                                fontSize: 10.5,
                                color: AdminBento.textSecondary(isDark)
                                    .withValues(alpha: 0.7),
                              ),
                            ),
                          ],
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
