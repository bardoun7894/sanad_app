import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/l10n/language_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/responsive.dart';
import '../providers/admin_users_provider.dart';
import '../providers/users_telemetry_provider.dart';
import '../widgets/admin_bento_ui.dart';
import '../../subscription/models/subscription_product.dart';
import '../services/admin_chat_service.dart';
import '../services/duplicate_message_guard.dart';
import '../utils/users_csv.dart';
import '../utils/csv_download_web.dart'
    if (dart.library.io) '../utils/csv_download_stub.dart';

// Filter state provider
final usersFilterProvider = StateProvider<UsersFilter>((ref) => UsersFilter());

class UsersFilter {
  final String searchQuery;
  final String? roleFilter;
  final String? statusFilter;
  final String? riskFilter;
  // 'named' = real signups (has a name), 'unknown' = no name / incomplete.
  final String? profileFilter;

  UsersFilter({
    this.searchQuery = '',
    this.roleFilter,
    this.statusFilter,
    this.riskFilter,
    this.profileFilter,
  });

  UsersFilter copyWith({
    String? searchQuery,
    String? roleFilter,
    String? statusFilter,
    String? riskFilter,
    String? profileFilter,
    bool clearRole = false,
    bool clearStatus = false,
    bool clearRisk = false,
    bool clearProfile = false,
  }) {
    return UsersFilter(
      searchQuery: searchQuery ?? this.searchQuery,
      roleFilter: clearRole ? null : (roleFilter ?? this.roleFilter),
      statusFilter: clearStatus ? null : (statusFilter ?? this.statusFilter),
      riskFilter: clearRisk ? null : (riskFilter ?? this.riskFilter),
      profileFilter:
          clearProfile ? null : (profileFilter ?? this.profileFilter),
    );
  }
}

/// A user is a "guest / unknown" — an anonymous session or an empty/orphan
/// doc with no real identity. Phone signups (name + phone, no email) and
/// email/Google signups are NOT guests, so we only flag a doc that is
/// explicitly anonymous OR has none of name / email / phone.
bool isUnknownUser(AdminUser user) {
  final noName = user.fullName == null || user.fullName!.trim().isEmpty;
  final noEmail = user.email.trim().isEmpty || user.email == 'No Email';
  final noPhone = user.effectivePhoneNumber == null;
  final isAnonymous = (user.authProvider ?? '').toLowerCase() == 'anonymous';
  return isAnonymous || (noName && noEmail && noPhone);
}

/// Pure filtering helper for the admin Users list.
///
/// The `'incomplete'` profile filter checks the three core profile fields
/// (name, phone number, email) via [isIncompleteProfile] rather than the raw
/// onboarding wizard flag so users who have all three fields are never listed
/// as incomplete.
List<AdminUser> filterAdminUsers(List<AdminUser> users, UsersFilter filter) {
  return users.where((user) {
    // Search filter
    if (filter.searchQuery.isNotEmpty) {
      final query = filter.searchQuery.toLowerCase();
      final nameMatch = user.fullName?.toLowerCase().contains(query) ?? false;
      final emailMatch = user.email.toLowerCase().contains(query);
      final phoneMatch =
          (user.phoneNumber?.toLowerCase().contains(query) ?? false) ||
          (user.whatsappNumber?.toLowerCase().contains(query) ?? false);
      if (!nameMatch && !emailMatch && !phoneMatch) return false;
    }

    // Role filter
    if (filter.roleFilter != null && user.role != filter.roleFilter) {
      return false;
    }

    // Status filter
    if (filter.statusFilter != null) {
      if (filter.statusFilter == 'premium' && !user.isPremium) return false;
      if (filter.statusFilter == 'free' && user.isPremium) return false;
    }

    // Profile filter: named (registered), unknown (guests),
    // incomplete (missing any of: name, phone, email).
    if (filter.profileFilter != null) {
      final unknown = isUnknownUser(user);
      if (filter.profileFilter == 'named' && unknown) return false;
      if (filter.profileFilter == 'unknown' && !unknown) return false;
      if (filter.profileFilter == 'incomplete' && !isIncompleteProfile(user)) {
        return false;
      }
    }

    return true;
  }).toList();
}

class UsersListScreen extends ConsumerStatefulWidget {
  const UsersListScreen({super.key});

  @override
  ConsumerState<UsersListScreen> createState() => _UsersListScreenState();
}

class _UsersListScreenState extends ConsumerState<UsersListScreen> {
  final _searchController = TextEditingController();
  final Set<String> _selectedUserIds = <String>{};
  bool _runningBulkAction = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(adminUsersProvider.notifier).loadUsers();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  /// Exports the CURRENTLY DISPLAYED (filtered) users as a UTF-8 CSV file.
  /// Web-only download (admin dashboard is a Flutter-web target); on other
  /// platforms [downloadCsvOnWeb] is a no-op.
  void _exportUsersCsv(
    List<AdminUser> users, {
    Map<String, UserTelemetry> telemetry = const {},
  }) {
    final csv = buildUsersCsv(
      users,
      goldCoinsByUid: {
        for (final e in telemetry.entries) e.key: e.value.goldCoins,
      },
      lastActiveByUid: {
        for (final e in telemetry.entries) e.key: e.value.lastActiveAt,
      },
    );
    final now = DateTime.now();
    final stamp =
        '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    downloadCsvOnWeb(csv, 'sanad-users-$stamp.csv');
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${AppStrings.adminExport}: ${users.length}')),
      );
    }
  }

  Future<void> _showBulkNotifyDialog(
    List<AdminUser> selectedUsers,
    bool isAr,
  ) async {
    final titleCtrl = TextEditingController();
    final bodyCtrl = TextEditingController();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? AppColors.adminSurface : Colors.white,
        title: Text(
          isAr
              ? 'إرسال إشعار جماعي (${selectedUsers.length})'
              : 'Send Bulk Notification (${selectedUsers.length})',
        ),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: InputDecoration(
                  labelText: isAr ? 'عنوان الإشعار' : 'Notification Title',
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: bodyCtrl,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: isAr ? 'نص الإشعار' : 'Notification Body',
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(isAr ? 'إلغاء' : 'Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              if (titleCtrl.text.trim().isEmpty ||
                  bodyCtrl.text.trim().isEmpty) {
                return;
              }
              Navigator.pop(ctx, true);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
            ),
            child: Text(isAr ? 'إرسال' : 'Send'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final combinedText = '${titleCtrl.text.trim()} ${bodyCtrl.text.trim()}';
    if (selectedUsers.isNotEmpty) {
      final db = FirebaseFirestore.instance;
      // Check first selected user (up to 3 sampled) to catch repeated bulk sends to the same cohort.
      DuplicateMessageCheckResult dupCheck = DuplicateMessageCheckResult.none;
      for (final sample in selectedUsers.take(3)) {
        final res = await DuplicateMessageGuard.checkForUser(
          firestore: db,
          userId: sample.id,
          messageText: combinedText,
        );
        if (res.isDuplicate) {
          dupCheck = res;
          break;
        }
      }
      if (!mounted) return;
      if (dupCheck.isDuplicate) {
        final proceed = await DuplicateMessageGuard.confirmDuplicateSend(
          context,
          result: dupCheck,
          recipientLabel: '${selectedUsers.length} مستخدم محدد',
        );
        if (!proceed || !mounted) return;
      }
    }

    setState(() => _runningBulkAction = true);
    try {
      final db = FirebaseFirestore.instance;
      const chunkSize = 400;
      for (var i = 0; i < selectedUsers.length; i += chunkSize) {
        final chunk = selectedUsers.sublist(
          i,
          (i + chunkSize).clamp(0, selectedUsers.length),
        );
        final batch = db.batch();
        for (final u in chunk) {
          final refDoc = db.collection('notifications').doc();
          batch.set(refDoc, {
            'user_id': u.id,
            'title': titleCtrl.text.trim(),
            'body': bodyCtrl.text.trim(),
            'type': 'system',
            'is_read': false,
            'created_at': FieldValue.serverTimestamp(),
            'source': 'admin_bulk_users',
          });
        }
        await batch.commit();
      }
      if (!mounted) return;
      setState(() {
        _runningBulkAction = false;
        _selectedUserIds.clear();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.statusSuccess,
          content: Text(
            isAr
                ? 'تم إرسال الإشعار إلى ${selectedUsers.length} مستخدم'
                : 'Sent notification to ${selectedUsers.length} users',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _runningBulkAction = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.statusDanger,
          content: Text('$e'),
        ),
      );
    }
  }

  Future<void> _showBulkRoleDialog(
    List<AdminUser> selectedUsers,
    bool isAr,
  ) async {
    String targetRole = 'user';
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: isDark ? AppColors.adminSurface : Colors.white,
          title: Text(
            isAr
                ? 'تغيير الدور جماعياً (${selectedUsers.length})'
                : 'Bulk Change Role (${selectedUsers.length})',
          ),
          content: DropdownButtonFormField<String>(
            initialValue: targetRole,
            decoration: InputDecoration(
              labelText: isAr ? 'الدور الجديد' : 'New Role',
              border: const OutlineInputBorder(),
            ),
            items: [
              DropdownMenuItem(
                value: 'user',
                child: Text(isAr ? 'مستخدم' : 'User'),
              ),
              DropdownMenuItem(
                value: 'therapist',
                child: Text(isAr ? 'أخصائي' : 'Therapist'),
              ),
              DropdownMenuItem(
                value: 'admin',
                child: Text(isAr ? 'مشرف' : 'Admin'),
              ),
            ],
            onChanged: (v) {
              if (v != null) setDialogState(() => targetRole = v);
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(isAr ? 'إلغاء' : 'Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
              ),
              child: Text(isAr ? 'تأكيد' : 'Confirm'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _runningBulkAction = true);
    try {
      final notifier = ref.read(adminUsersProvider.notifier);
      for (final u in selectedUsers) {
        await notifier.updateUserRole(u.id, targetRole);
      }
      if (!mounted) return;
      setState(() {
        _runningBulkAction = false;
        _selectedUserIds.clear();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.statusSuccess,
          content: Text(
            isAr
                ? 'تم تحديث دور ${selectedUsers.length} مستخدم'
                : 'Updated role for ${selectedUsers.length} users',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _runningBulkAction = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.statusDanger,
          content: Text('$e'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(adminUsersProvider);
    final filter = ref.watch(usersFilterProvider);
    final isAr = ref.watch(languageProvider).language == AppLanguage.arabic;
    final telemetryMap =
        ref.watch(usersTelemetryProvider).valueOrNull ?? const <String, UserTelemetry>{};
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final incompleteCount = state.users.where(isIncompleteProfile).length;

    // Filter users based on search and filters
    final filteredUsers = filterAdminUsers(state.users, filter);

    final selectedUsers = filteredUsers
        .where((u) => _selectedUserIds.contains(u.id))
        .toList();

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Padding(
        padding: AdminResponsive.pagePadding(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            _buildHeader(
              isDark,
              isAr,
              state.users.length,
              filteredUsers.length,
              filteredUsers,
              telemetryMap,
              incompleteCount,
              filter,
            ),
            const SizedBox(height: 20),

            // Search and Filter Bar
            _buildSearchAndFilters(isDark, isAr, filter),
            const SizedBox(height: 12),

            // Filter Chips
            _buildFilterChips(isDark, isAr, filter),
            if (filter.profileFilter == 'incomplete') ...[
              const SizedBox(height: 10),
              _buildIncompleteProfileBanner(
                isDark: isDark,
                isAr: isAr,
                incompleteUsers: filteredUsers,
              ),
            ],
            if (selectedUsers.isNotEmpty) ...[
              const SizedBox(height: 12),
              _buildBulkActionsBar(
                isDark: isDark,
                isAr: isAr,
                selectedUsers: selectedUsers,
                telemetry: telemetryMap,
              ),
            ],
            const SizedBox(height: 12),

            // Error View
            if (state.error != null) _buildErrorBanner(state.error!),

            // Users Table
            Expanded(
              child: state.isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : filteredUsers.isEmpty
                  ? _buildEmptyState(isDark)
                  : _buildUsersTable(isDark, isAr, filteredUsers, telemetryMap),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildIncompleteProfileBanner({
    required bool isDark,
    required bool isAr,
    required List<AdminUser> incompleteUsers,
  }) {
    final noResponseCount = incompleteUsers
        .where((u) => u.hasProfileReminderNoResponseAlert)
        .length;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.statusWarning.withValues(alpha: isDark ? 0.14 : 0.09),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppColors.statusWarning.withValues(alpha: 0.35),
        ),
      ),
      child: Wrap(
        spacing: 12,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          const Icon(
            Icons.info_outline_rounded,
            size: 16,
            color: AppColors.statusWarning,
          ),
          Text(
            isAr
                ? 'التعريف الموحد: الملف غير مكتمل إذا فقد أياً من: الاسم، البريد الإلكتروني، أو رقم الهاتف.'
                : 'Canonical definition: incomplete when missing any of Name, Email, or Phone.',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: isDark ? Colors.white : AppColors.textPrimary,
            ),
          ),
          if (noResponseCount > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: AppColors.statusDanger.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: AppColors.statusDanger.withValues(alpha: 0.4),
                ),
              ),
              child: Text(
                isAr
                    ? 'تنبيه: $noResponseCount مستخدم بلغ ٤+ تذكيرات دون إكمال'
                    : 'Alert: $noResponseCount user(s) reached 4+ reminders without completing',
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.statusDanger,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildBulkActionsBar({
    required bool isDark,
    required bool isAr,
    required List<AdminUser> selectedUsers,
    required Map<String, UserTelemetry> telemetry,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: isDark ? 0.2 : 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.35)),
      ),
      child: Wrap(
        spacing: 10,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Icon(Icons.checklist_rounded, color: AppColors.primary, size: 18),
          Text(
            isAr
                ? 'تم تحديد ${selectedUsers.length} مستخدم'
                : '${selectedUsers.length} selected',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: isDark ? Colors.white : AppColors.textPrimary,
            ),
          ),
          OutlinedButton.icon(
            onPressed: _runningBulkAction
                ? null
                : () => _exportUsersCsv(selectedUsers, telemetry: telemetry),
            icon: const Icon(Icons.download_rounded, size: 16),
            label: Text(isAr ? 'تصدير المحددين' : 'Export Selected'),
          ),
          OutlinedButton.icon(
            onPressed: _runningBulkAction
                ? null
                : () => _showBulkNotifyDialog(selectedUsers, isAr),
            icon: const Icon(Icons.notifications_active_outlined, size: 16),
            label: Text(isAr ? 'إرسال إشعار جماعي' : 'Bulk Notify'),
          ),
          OutlinedButton.icon(
            onPressed: _runningBulkAction
                ? null
                : () => _showBulkRoleDialog(selectedUsers, isAr),
            icon: const Icon(Icons.admin_panel_settings_outlined, size: 16),
            label: Text(isAr ? 'تغيير الدور' : 'Bulk Role'),
          ),
          TextButton(
            onPressed: _runningBulkAction
                ? null
                : () => setState(() => _selectedUserIds.clear()),
            child: Text(isAr ? 'إلغاء التحديد' : 'Clear'),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(
    bool isDark,
    bool isAr,
    int totalCount,
    int filteredCount,
    List<AdminUser> filteredUsers,
    Map<String, UserTelemetry> telemetry,
    int incompleteCount,
    UsersFilter filter,
  ) {
    final isMobile = AdminResponsive.isMobile(context);

    final titleAndStats = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          AppStrings.adminUsers,
          style: TextStyle(
            fontSize: isMobile ? 22 : 28,
            fontWeight: FontWeight.bold,
            color: isDark ? Colors.white : AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          isAr
              ? '$filteredCount من $totalCount مستخدم مسجّل (يستثني الضيوف والتجريبيين والمحذوفين)'
              : '$filteredCount of $totalCount registered users (excl. guests/demo/deleted)',
          style: TextStyle(
            fontSize: 13,
            color: isDark
                ? AppColors.adminTextSecondary
                : AppColors.textSecondary,
          ),
        ),
      ],
    );

    final isIncompleteActive = filter.profileFilter == 'incomplete';
    final actions = Wrap(
      spacing: 12,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        FilterChip(
          selected: isIncompleteActive,
          avatar: Icon(
            Icons.person_off_outlined,
            size: 16,
            color: isIncompleteActive
                ? Colors.white
                : AppColors.statusWarning,
          ),
          label: Text(
            isAr
                ? 'الملفات الناقصة ($incompleteCount)'
                : 'Incomplete ($incompleteCount)',
          ),
          selectedColor: AppColors.statusWarning,
          labelStyle: TextStyle(
            color: isIncompleteActive
                ? Colors.white
                : (isDark ? Colors.white : AppColors.textPrimary),
            fontWeight: FontWeight.w600,
          ),
          onSelected: (selected) {
            ref.read(usersFilterProvider.notifier).state = selected
                ? filter.copyWith(profileFilter: 'incomplete')
                : filter.copyWith(clearProfile: true);
          },
        ),
        _ActionButton(
          icon: Icons.file_download_outlined,
          label: AppStrings.adminExport,
          isDark: isDark,
          onPressed: filteredUsers.isEmpty
              ? null
              : () => _exportUsersCsv(filteredUsers, telemetry: telemetry),
          isDisabled: filteredUsers.isEmpty,
        ),
        _ActionButton(
          icon: Icons.refresh_rounded,
          label: AppStrings.adminRefresh,
          isDark: isDark,
          onPressed: () {
            ref.read(adminUsersProvider.notifier).loadUsers();
            ref.invalidate(usersTelemetryProvider);
          },
        ),
      ],
    );

    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          titleAndStats,
          const SizedBox(height: 12),
          actions,
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(child: titleAndStats),
        actions,
      ],
    );
  }

  Widget _buildSearchAndFilters(bool isDark, bool isAr, UsersFilter filter) {
    final isMobile = AdminResponsive.isMobile(context);

    if (isMobile) {
      return Column(
        children: [
          Container(
            height: 44,
            decoration: BoxDecoration(
              color: isDark
                  ? AppColors.adminGlass.withValues(alpha: 0.3)
                  : Colors.white,
              borderRadius: BorderRadius.circular(AppTheme.radiusMd),
              border: Border.all(
                color: isDark ? AppColors.adminBorder : AppColors.border,
              ),
            ),
            child: TextField(
              controller: _searchController,
              onChanged: (value) {
                ref.read(usersFilterProvider.notifier).state = filter.copyWith(
                  searchQuery: value,
                );
              },
              style: TextStyle(
                color: isDark ? Colors.white : AppColors.textPrimary,
                fontSize: 14,
              ),
              decoration: InputDecoration(
                hintText: isAr
                    ? 'بحث بالاسم أو البريد أو رقم الهاتف...'
                    : 'Search users by name, email, or phone...',
                hintStyle: TextStyle(
                  color: isDark
                      ? AppColors.adminTextSecondary
                      : AppColors.textMuted,
                  fontSize: 14,
                ),
                prefixIcon: Icon(
                  Icons.search_rounded,
                  color: isDark
                      ? AppColors.adminTextSecondary
                      : AppColors.textMuted,
                  size: 20,
                ),
                suffixIcon: filter.searchQuery.isNotEmpty
                    ? IconButton(
                        icon: Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: isDark
                              ? AppColors.adminTextSecondary
                              : AppColors.textMuted,
                        ),
                        onPressed: () {
                          _searchController.clear();
                          ref.read(usersFilterProvider.notifier).state = filter
                              .copyWith(searchQuery: '');
                        },
                      )
                    : null,
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _FilterDropdown(
                  label: isAr ? 'الدور' : 'Role',
                  value: filter.roleFilter,
                  isDark: isDark,
                  items: [
                    DropdownMenuItem(
                      value: null,
                      child: Text(isAr ? 'كل الأدوار' : 'All Roles'),
                    ),
                    DropdownMenuItem(
                      value: 'user',
                      child: Text(isAr ? 'مستخدم' : 'User'),
                    ),
                    DropdownMenuItem(
                      value: 'therapist',
                      child: Text(isAr ? 'أخصائي' : 'Therapist'),
                    ),
                    DropdownMenuItem(
                      value: 'admin',
                      child: Text(isAr ? 'مشرف' : 'Admin'),
                    ),
                  ],
                  onChanged: (value) {
                    ref.read(usersFilterProvider.notifier).state = value == null
                        ? filter.copyWith(clearRole: true)
                        : filter.copyWith(roleFilter: value);
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _FilterDropdown(
                  label: isAr ? 'الاشتراك' : 'Status',
                  value: filter.statusFilter,
                  isDark: isDark,
                  items: [
                    DropdownMenuItem(
                      value: null,
                      child: Text(isAr ? 'الكل' : 'All Status'),
                    ),
                    DropdownMenuItem(
                      value: 'premium',
                      child: Text(isAr ? 'بريميوم' : 'Premium'),
                    ),
                    DropdownMenuItem(
                      value: 'free',
                      child: Text(isAr ? 'مجاني' : 'Free'),
                    ),
                  ],
                  onChanged: (value) {
                    ref.read(usersFilterProvider.notifier).state = value == null
                        ? filter.copyWith(clearStatus: true)
                        : filter.copyWith(statusFilter: value);
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _FilterDropdown(
                  label: isAr ? 'الملف' : 'Profile',
                  value: filter.profileFilter,
                  isDark: isDark,
                  items: [
                    DropdownMenuItem(
                      value: null,
                      child: Text(isAr ? 'كل الملفات' : 'All Profiles'),
                    ),
                    DropdownMenuItem(
                      value: 'named',
                      child: Text(isAr ? 'مسجّلون' : 'Registered'),
                    ),
                    DropdownMenuItem(
                      value: 'incomplete',
                      child: Text(isAr ? 'ملفات ناقصة' : 'Incomplete'),
                    ),
                    DropdownMenuItem(
                      value: 'unknown',
                      child: Text(isAr ? 'ضيوف' : 'Guests'),
                    ),
                  ],
                  onChanged: (value) {
                    ref.read(usersFilterProvider.notifier).state = value == null
                        ? filter.copyWith(clearProfile: true)
                        : filter.copyWith(profileFilter: value);
                  },
                ),
              ),
            ],
          ),
        ],
      );
    }

    return Row(
      children: [
        Expanded(
          flex: 2,
          child: Container(
            height: 44,
            decoration: BoxDecoration(
              color: isDark
                  ? AppColors.adminGlass.withValues(alpha: 0.3)
                  : Colors.white,
              borderRadius: BorderRadius.circular(AppTheme.radiusMd),
              border: Border.all(
                color: isDark ? AppColors.adminBorder : AppColors.border,
              ),
            ),
            child: TextField(
              controller: _searchController,
              onChanged: (value) {
                ref.read(usersFilterProvider.notifier).state = filter.copyWith(
                  searchQuery: value,
                );
              },
              style: TextStyle(
                color: isDark ? Colors.white : AppColors.textPrimary,
                fontSize: 14,
              ),
              decoration: InputDecoration(
                hintText: isAr
                    ? 'بحث بالاسم أو البريد أو رقم الهاتف...'
                    : 'Search users by name, email, or phone...',
                hintStyle: TextStyle(
                  color: isDark
                      ? AppColors.adminTextSecondary
                      : AppColors.textMuted,
                  fontSize: 14,
                ),
                prefixIcon: Icon(
                  Icons.search_rounded,
                  color: isDark
                      ? AppColors.adminTextSecondary
                      : AppColors.textMuted,
                  size: 20,
                ),
                suffixIcon: filter.searchQuery.isNotEmpty
                    ? IconButton(
                        icon: Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: isDark
                              ? AppColors.adminTextSecondary
                              : AppColors.textMuted,
                        ),
                        onPressed: () {
                          _searchController.clear();
                          ref.read(usersFilterProvider.notifier).state = filter
                              .copyWith(searchQuery: '');
                        },
                      )
                    : null,
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 16),
        _FilterDropdown(
          label: isAr ? 'الدور' : 'Role',
          value: filter.roleFilter,
          isDark: isDark,
          items: [
            DropdownMenuItem(
              value: null,
              child: Text(isAr ? 'كل الأدوار' : 'All Roles'),
            ),
            DropdownMenuItem(
              value: 'user',
              child: Text(isAr ? 'مستخدم' : 'User'),
            ),
            DropdownMenuItem(
              value: 'therapist',
              child: Text(isAr ? 'أخصائي' : 'Therapist'),
            ),
            DropdownMenuItem(
              value: 'admin',
              child: Text(isAr ? 'مشرف' : 'Admin'),
            ),
          ],
          onChanged: (value) {
            ref.read(usersFilterProvider.notifier).state = value == null
                ? filter.copyWith(clearRole: true)
                : filter.copyWith(roleFilter: value);
          },
        ),
        const SizedBox(width: 12),
        _FilterDropdown(
          label: isAr ? 'الاشتراك' : 'Status',
          value: filter.statusFilter,
          isDark: isDark,
          items: [
            DropdownMenuItem(
              value: null,
              child: Text(isAr ? 'الكل' : 'All Status'),
            ),
            DropdownMenuItem(
              value: 'premium',
              child: Text(isAr ? 'بريميوم' : 'Premium'),
            ),
            DropdownMenuItem(
              value: 'free',
              child: Text(isAr ? 'مجاني' : 'Free'),
            ),
          ],
          onChanged: (value) {
            ref.read(usersFilterProvider.notifier).state = value == null
                ? filter.copyWith(clearStatus: true)
                : filter.copyWith(statusFilter: value);
          },
        ),
        const SizedBox(width: 12),
        _FilterDropdown(
          label: isAr ? 'الملف' : 'Profile',
          value: filter.profileFilter,
          isDark: isDark,
          items: [
            DropdownMenuItem(
              value: null,
              child: Text(isAr ? 'كل الملفات' : 'All Profiles'),
            ),
            DropdownMenuItem(
              value: 'named',
              child: Text(isAr ? 'مسجّلون' : 'Registered'),
            ),
            DropdownMenuItem(
              value: 'incomplete',
              child: Text(isAr ? 'ملفات ناقصة' : 'Incomplete'),
            ),
            DropdownMenuItem(
              value: 'unknown',
              child: Text(isAr ? 'ضيوف' : 'Guests'),
            ),
          ],
          onChanged: (value) {
            ref.read(usersFilterProvider.notifier).state = value == null
                ? filter.copyWith(clearProfile: true)
                : filter.copyWith(profileFilter: value);
          },
        ),
      ],
    );
  }

  Widget _buildFilterChips(bool isDark, bool isAr, UsersFilter filter) {
    final hasFilters =
        filter.roleFilter != null ||
        filter.statusFilter != null ||
        filter.riskFilter != null ||
        filter.profileFilter != null ||
        filter.searchQuery.isNotEmpty;

    if (!hasFilters) return const SizedBox.shrink();

    String profileLabel(String code) {
      switch (code) {
        case 'named':
          return isAr ? 'مسجّلون' : 'Registered';
        case 'incomplete':
          return isAr ? 'ملفات ناقصة' : 'Incomplete';
        default:
          return isAr ? 'ضيوف' : 'Guests';
      }
    }

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        if (filter.searchQuery.isNotEmpty)
          _FilterChip(
            label: '${isAr ? 'بحث' : 'Search'}: "${filter.searchQuery}"',
            isDark: isDark,
            onRemove: () {
              _searchController.clear();
              ref.read(usersFilterProvider.notifier).state = filter.copyWith(
                searchQuery: '',
              );
            },
          ),
        if (filter.roleFilter != null)
          _FilterChip(
            label: '${isAr ? 'الدور' : 'Role'}: ${filter.roleFilter}',
            isDark: isDark,
            onRemove: () {
              ref.read(usersFilterProvider.notifier).state = filter.copyWith(
                clearRole: true,
              );
            },
          ),
        if (filter.statusFilter != null)
          _FilterChip(
            label: '${isAr ? 'الاشتراك' : 'Status'}: ${filter.statusFilter}',
            isDark: isDark,
            onRemove: () {
              ref.read(usersFilterProvider.notifier).state = filter.copyWith(
                clearStatus: true,
              );
            },
          ),
        if (filter.profileFilter != null)
          _FilterChip(
            label: '${isAr ? 'الملف' : 'Profile'}: ${profileLabel(filter.profileFilter!)}',
            isDark: isDark,
            onRemove: () {
              ref.read(usersFilterProvider.notifier).state = filter.copyWith(
                clearProfile: true,
              );
            },
          ),
        TextButton.icon(
          onPressed: () {
            _searchController.clear();
            ref.read(usersFilterProvider.notifier).state = UsersFilter();
          },
          icon: const Icon(Icons.clear_all_rounded, size: 16),
          label: Text(isAr ? 'مسح الفلاتر' : 'Clear all'),
          style: TextButton.styleFrom(
            foregroundColor: AppColors.primary,
            padding: const EdgeInsets.symmetric(horizontal: 12),
          ),
        ),
      ],
    );
  }

  Widget _buildErrorBanner(String error) {
    return Container(
      padding: const EdgeInsets.all(16),
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: AppColors.statusDanger.withValues(alpha: 0.1),
        border: Border.all(
          color: AppColors.statusDanger.withValues(alpha: 0.3),
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: AppColors.statusDanger),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Error: $error',
              style: const TextStyle(color: AppColors.statusDanger),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(bool isDark) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.people_outline_rounded,
            size: 64,
            color: isDark ? AppColors.adminTextSecondary : AppColors.textMuted,
          ),
          const SizedBox(height: 16),
          Text(
            AppStrings.adminNoUsersFound,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: isDark ? Colors.white : AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            AppStrings.adminAdjustFilters,
            style: TextStyle(
              fontSize: 14,
              color: isDark
                  ? AppColors.adminTextSecondary
                  : AppColors.textMuted,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUsersTable(
    bool isDark,
    bool isAr,
    List<AdminUser> users,
    Map<String, UserTelemetry> telemetryMap,
  ) {
    final allSelected =
        users.isNotEmpty && users.every((u) => _selectedUserIds.contains(u.id));
    return LayoutBuilder(
      builder: (context, constraints) {
        final isNarrow = constraints.maxWidth < 700;
        final tableMinWidth = constraints.maxWidth < 960
            ? (isNarrow ? constraints.maxWidth : 960.0)
            : constraints.maxWidth;
        return Container(
          decoration: AdminBento.cardDecoration(isDark),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              // Table Header
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SizedBox(
                  width: tableMinWidth,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: AdminBento.surfaceMuted(isDark),
                    ),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 36,
                          child: Checkbox(
                            value: allSelected,
                            onChanged: (checked) {
                              setState(() {
                                if (checked == true) {
                                  _selectedUserIds.addAll(users.map((u) => u.id));
                                } else {
                                  _selectedUserIds.removeAll(users.map((u) => u.id));
                                }
                              });
                            },
                            activeColor: AppColors.primary,
                          ),
                        ),
                        _TableHeader(
                          isAr ? 'المستخدم' : 'Patient',
                          flex: isNarrow ? 2 : 3,
                          isDark: isDark,
                        ),
                        if (!isNarrow)
                          _TableHeader(
                            isAr ? 'آخر مزاج' : 'Last Mood',
                            flex: 1,
                            isDark: isDark,
                          ),
                        _TableHeader(
                          isAr ? 'العملات الذهبية' : 'Gold Coins',
                          flex: 1,
                          isDark: isDark,
                        ),
                        if (!isNarrow)
                          _TableHeader(
                            isAr ? 'آخر نشاط' : 'Last Activity',
                            flex: 1,
                            isDark: isDark,
                          ),
                        _TableHeader(
                          isAr ? 'الاشتراك' : 'Status',
                          flex: 1,
                          isDark: isDark,
                        ),
                        _TableHeader(
                          isAr ? 'الدور' : 'Role',
                          flex: 1,
                          isDark: isDark,
                        ),
                        if (!isNarrow)
                          _TableHeader(
                            isAr ? 'التسجيل' : 'Joined',
                            flex: 1,
                            isDark: isDark,
                          ),
                        _TableHeader(
                          isAr ? 'إجراءات' : 'Actions',
                          flex: 1,
                          isDark: isDark,
                          centered: true,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Divider(
                height: 1,
                color: AdminBento.border(isDark),
              ),

              // Table Body
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(
                    width: tableMinWidth,
                    child: ListView.separated(
                      itemCount: users.length,
                      separatorBuilder: (context, index) => Divider(
                        height: 1,
                        color: AdminBento.border(isDark),
                      ),
                      itemBuilder: (context, index) {
                        final user = users[index];
                        final telemetry = telemetryMap[user.id];
                        return _UserRow(
                          user: user,
                          isDark: isDark,
                          isAr: isAr,
                          isSelected: _selectedUserIds.contains(user.id),
                          goldCoins: telemetry?.goldCoins ?? 0,
                          lastActiveAt:
                              telemetry?.lastActiveAt ?? user.updatedAt ?? user.createdAt,
                          onToggleSelect: (selected) {
                            setState(() {
                              if (selected) {
                                _selectedUserIds.add(user.id);
                              } else {
                                _selectedUserIds.remove(user.id);
                              }
                            });
                          },
                          onTap: () => context.push('/admin/users/${user.id}'),
                          onRoleChange: (newRole) => _showRoleConfirmDialog(
                            context,
                            ref,
                            user,
                            newRole,
                          ),
                          onTogglePremium: () =>
                              _showPremiumConfirmDialog(context, ref, user),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // Export feature removed - button is disabled with tooltip

  void _showRoleConfirmDialog(
    BuildContext context,
    WidgetRef ref,
    AdminUser user,
    String newRole,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: isDark ? AppColors.adminSurface : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          'Change User Role',
          style: TextStyle(
            color: isDark ? Colors.white : AppColors.textPrimary,
          ),
        ),
        content: Text(
          'Are you sure you want to change ${user.displayName}\'s role to "$newRole"?',
          style: TextStyle(
            color: isDark
                ? AppColors.adminTextSecondary
                : AppColors.textSecondary,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Cancel',
              style: TextStyle(
                color: isDark
                    ? AppColors.adminTextSecondary
                    : AppColors.textSecondary,
              ),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            onPressed: () {
              ref
                  .read(adminUsersProvider.notifier)
                  .updateUserRole(user.id, newRole);
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Role updated to $newRole'),
                  backgroundColor: AppColors.statusSuccess,
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
  }

  void _showPremiumConfirmDialog(
    BuildContext context,
    WidgetRef ref,
    AdminUser user,
  ) {
    if (user.isPremium) {
      // Show revoke dialog
      _showRevokeSubscriptionDialog(context, ref, user);
    } else {
      // Show subscription assignment dialog
      _showAssignSubscriptionDialog(context, ref, user);
    }
  }

  void _showAssignSubscriptionDialog(
    BuildContext context,
    WidgetRef ref,
    AdminUser user,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    SubscriptionProduct? selectedPlan;
    int customDays = 30;
    bool useCustomDuration = false;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          backgroundColor: isDark ? AppColors.adminSurface : Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Row(
            children: [
              Icon(
                Icons.workspace_premium_rounded,
                color: AppColors.statusSuccess,
              ),
              const SizedBox(width: 8),
              Text(
                'Assign Subscription',
                style: TextStyle(
                  color: isDark ? Colors.white : AppColors.textPrimary,
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 400,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Assign a subscription plan to ${user.displayName ?? user.email}',
                  style: TextStyle(
                    color: isDark
                        ? AppColors.adminTextSecondary
                        : AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'Select Plan:',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: isDark ? Colors.white : AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                // Plan selection
                ...SubscriptionProduct.allProducts.map(
                  (plan) => _PlanOption(
                    plan: plan,
                    isSelected: selectedPlan?.id == plan.id,
                    isDark: isDark,
                    onTap: () => setState(() => selectedPlan = plan),
                  ),
                ),
                const SizedBox(height: 16),
                // Custom duration toggle
                Row(
                  children: [
                    Checkbox(
                      value: useCustomDuration,
                      onChanged: (value) =>
                          setState(() => useCustomDuration = value ?? false),
                      activeColor: AppColors.primary,
                    ),
                    Text(
                      'Custom Duration',
                      style: TextStyle(
                        color: isDark ? Colors.white : AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
                if (useCustomDuration) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: 'Days',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            filled: true,
                            fillColor: isDark
                                ? AppColors.adminGlass.withValues(alpha: 0.3)
                                : Colors.grey[100],
                          ),
                          onChanged: (value) {
                            customDays = int.tryParse(value) ?? 30;
                          },
                          style: TextStyle(
                            color: isDark
                                ? Colors.white
                                : AppColors.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      // Quick duration buttons
                      _DurationChip(
                        label: '7d',
                        days: 7,
                        isDark: isDark,
                        onTap: () => setState(() => customDays = 7),
                      ),
                      const SizedBox(width: 8),
                      _DurationChip(
                        label: '30d',
                        days: 30,
                        isDark: isDark,
                        onTap: () => setState(() => customDays = 30),
                      ),
                      const SizedBox(width: 8),
                      _DurationChip(
                        label: '90d',
                        days: 90,
                        isDark: isDark,
                        onTap: () => setState(() => customDays = 90),
                      ),
                      const SizedBox(width: 8),
                      _DurationChip(
                        label: '365d',
                        days: 365,
                        isDark: isDark,
                        onTap: () => setState(() => customDays = 365),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                'Cancel',
                style: TextStyle(
                  color: isDark
                      ? AppColors.adminTextSecondary
                      : AppColors.textSecondary,
                ),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.statusSuccess,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              onPressed: selectedPlan == null
                  ? null
                  : () async {
                      Navigator.pop(context);
                      final duration = useCustomDuration
                          ? customDays
                          : selectedPlan!.billingPeriodDays;
                      final success = await ref
                          .read(adminUsersProvider.notifier)
                          .assignSubscription(
                            userId: user.id,
                            planId: selectedPlan!.id,
                            planTitle: selectedPlan!.title,
                            durationDays: duration,
                            amount: selectedPlan!.price,
                            currency: selectedPlan!.currencyCode,
                          );

                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              success
                                  ? 'Subscription assigned: ${selectedPlan!.title} for $duration days'
                                  : 'Failed to assign subscription',
                            ),
                            backgroundColor: success
                                ? AppColors.statusSuccess
                                : AppColors.statusDanger,
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                      }
                    },
              child: const Text('Assign'),
            ),
          ],
        ),
      ),
    );
  }

  void _showRevokeSubscriptionDialog(
    BuildContext context,
    WidgetRef ref,
    AdminUser user,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: isDark ? AppColors.adminSurface : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Icons.cancel_outlined, color: AppColors.statusWarning),
            const SizedBox(width: 8),
            Text(
              'Revoke Subscription',
              style: TextStyle(
                color: isDark ? Colors.white : AppColors.textPrimary,
              ),
            ),
          ],
        ),
        content: Text(
          'Are you sure you want to revoke the subscription from ${user.displayName ?? user.email}?\n\nThey will lose access to all premium features immediately.',
          style: TextStyle(
            color: isDark
                ? AppColors.adminTextSecondary
                : AppColors.textSecondary,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Cancel',
              style: TextStyle(
                color: isDark
                    ? AppColors.adminTextSecondary
                    : AppColors.textSecondary,
              ),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.statusWarning,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            onPressed: () async {
              Navigator.pop(context);
              final success = await ref
                  .read(adminUsersProvider.notifier)
                  .revokeSubscription(user.id);

              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      success
                          ? 'Subscription revoked'
                          : 'Failed to revoke subscription',
                    ),
                    backgroundColor: success
                        ? AppColors.statusSuccess
                        : AppColors.statusDanger,
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              }
            },
            child: const Text('Revoke'),
          ),
        ],
      ),
    );
  }
}

// Plan Option Widget
class _PlanOption extends StatelessWidget {
  final SubscriptionProduct plan;
  final bool isSelected;
  final bool isDark;
  final VoidCallback onTap;

  const _PlanOption({
    required this.plan,
    required this.isSelected,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.primary.withValues(alpha: 0.1)
              : (isDark
                    ? AppColors.adminGlass.withValues(alpha: 0.2)
                    : Colors.grey[50]),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected
                ? AppColors.primary
                : (isDark ? AppColors.adminBorder : AppColors.border),
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Radio<bool>(
              value: true,
              groupValue: isSelected,
              onChanged: (_) => onTap(),
              activeColor: AppColors.primary,
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        plan.title,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: isDark ? Colors.white : AppColors.textPrimary,
                        ),
                      ),
                      if (plan.isFeatured) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.statusSuccess,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: const Text(
                            'RECOMMENDED',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  Text(
                    '${plan.price} ${plan.currencyCode} / ${plan.billingPeriodDays} days',
                    style: TextStyle(
                      fontSize: 12,
                      color: isDark
                          ? AppColors.adminTextSecondary
                          : AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Duration Chip Widget
class _DurationChip extends StatelessWidget {
  final String label;
  final int days;
  final bool isDark;
  final VoidCallback onTap;

  const _DurationChip({
    required this.label,
    required this.days,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: AppColors.primary.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: AppColors.primary,
          ),
        ),
      ),
    );
  }
}

// Table Header Widget
class _TableHeader extends StatelessWidget {
  final String label;
  final int flex;
  final bool isDark;
  final bool centered;

  const _TableHeader(
    this.label, {
    required this.flex,
    required this.isDark,
    this.centered = false,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      flex: flex,
      child: Text(
        label,
        textAlign: centered ? TextAlign.center : TextAlign.left,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: isDark
              ? AppColors.adminTextSecondary
              : AppColors.textSecondary,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}

// User Row Widget
class _UserRow extends StatelessWidget {
  final AdminUser user;
  final bool isDark;
  final bool isAr;
  final bool isSelected;
  final int goldCoins;
  final DateTime? lastActiveAt;
  final ValueChanged<bool> onToggleSelect;
  final VoidCallback onTap;
  final Function(String) onRoleChange;
  final VoidCallback onTogglePremium;

  const _UserRow({
    required this.user,
    required this.isDark,
    required this.isAr,
    required this.isSelected,
    required this.goldCoins,
    required this.lastActiveAt,
    required this.onToggleSelect,
    required this.onTap,
    required this.onRoleChange,
    required this.onTogglePremium,
  });

  static String _moodEmoji(String mood) {
    switch (mood.toLowerCase()) {
      case 'happy':
        return '😊';
      case 'sad':
        return '😢';
      case 'anxious':
        return '😰';
      case 'calm':
        return '😌';
      case 'angry':
        return '😠';
      case 'tired':
        return '😴';
      case 'energetic':
        return '⚡';
      default:
        return '😐';
    }
  }

  @override
  Widget build(BuildContext context) {
    final isNarrow = MediaQuery.of(context).size.width < 700;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        hoverColor: AppColors.primary.withValues(alpha: 0.05),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              SizedBox(
                width: 36,
                child: Checkbox(
                  value: isSelected,
                  onChanged: (v) => onToggleSelect(v ?? false),
                  activeColor: AppColors.primary,
                ),
              ),
              // Patient Info
              Expanded(
                flex: isNarrow ? 2 : 3,
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 18,
                      backgroundColor: AppColors.primary.withValues(
                        alpha: 0.15,
                      ),
                      child: Text(
                        (user.fullName != null && user.fullName!.isNotEmpty)
                            ? user.fullName![0].toUpperCase()
                            : '?',
                        style: const TextStyle(
                          color: AppColors.primary,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Builder(
                        builder: (context) {
                          final hasEmail =
                              user.email.trim().isNotEmpty &&
                              user.email.toLowerCase() != 'no email';
                          final displayPhone = user.effectivePhoneNumber;
                          final hasPhone = displayPhone != null;
                          // Phone-only signups have no name yet. Show the phone
                          // (or WhatsApp) as the identifier instead of the
                          // "مستخدم بدون اسم" placeholder, and suppress the
                          // duplicate phone line below when it's used as the name.
                          final displayLabel = user.fullName ??
                              (hasPhone ? displayPhone : 'مستخدم بدون اسم');
                          final phoneUsedAsName =
                              user.fullName == null && hasPhone;
                          final secondaryColor = isDark
                              ? AppColors.adminTextSecondary
                              : AppColors.textSecondary;
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Dual name (first + last), as the user entered it.
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      displayLabel,
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: isDark
                                            ? Colors.white
                                            : AppColors.textPrimary,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  if (user.fullName != null && user.fullName!.isNotEmpty)
                                    Padding(
                                      padding: const EdgeInsets.only(left: 4),
                                      child: GestureDetector(
                                        onTap: () {
                                          Clipboard.setData(ClipboardData(text: user.fullName!));
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            const SnackBar(content: Text('Copied'), duration: Duration(seconds: 1)),
                                          );
                                        },
                                        child: Icon(
                                          Icons.copy_rounded,
                                          size: 12,
                                          color: isDark ? Colors.white38 : Colors.black38,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              // Phone — mandatory registration field.
                              // Hidden when already shown as the name above.
                              if (hasPhone && !phoneUsedAsName) ...[
                                const SizedBox(height: 2),
                                Row(
                                  children: [
                                    Icon(
                                      Icons.phone_outlined,
                                      size: 11,
                                      color: secondaryColor,
                                    ),
                                    const SizedBox(width: 4),
                                    Flexible(
                                      child: Text(
                                        displayPhone,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: secondaryColor,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    const SizedBox(width: 2),
                                    GestureDetector(
                                      onTap: () {
                                        Clipboard.setData(ClipboardData(text: displayPhone));
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          const SnackBar(content: Text('Copied'), duration: Duration(seconds: 1)),
                                        );
                                      },
                                      child: Padding(
                                        padding: const EdgeInsets.only(top: 1),
                                        child: Icon(
                                          Icons.copy_rounded,
                                          size: 11,
                                          color: secondaryColor.withValues(alpha: 0.6),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                              // Email — only when the user actually has one.
                              if (hasEmail) ...[
                                const SizedBox(height: 2),
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        user.email,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: secondaryColor,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    const SizedBox(width: 2),
                                    GestureDetector(
                                      onTap: () {
                                        Clipboard.setData(ClipboardData(text: user.email));
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          const SnackBar(content: Text('Copied'), duration: Duration(seconds: 1)),
                                        );
                                      },
                                      child: Padding(
                                        padding: const EdgeInsets.only(top: 1),
                                        child: Icon(
                                          Icons.copy_rounded,
                                          size: 11,
                                          color: secondaryColor.withValues(alpha: 0.6),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                              if (isIncompleteProfile(user)) ...[
                                const SizedBox(height: 5),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.statusWarning
                                            .withValues(alpha: 0.14),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        isAr
                                            ? 'ناقص: ${user.missingBasicProfileFields.map((f) => localizedMissingProfileField(f, true)).join('، ')}'
                                            : 'Missing: ${user.missingBasicProfileFields.map((f) => localizedMissingProfileField(f, false)).join(', ')}',
                                        style: const TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xFFB45309),
                                        ),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: (user.hasProfileReminderNoResponseAlert
                                                ? AppColors.statusDanger
                                                : AppColors.statusInfo)
                                            .withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        () {
                                          final last = user.lastProfileReminderAt;
                                          final lastStr = last != null
                                              ? ' · ${last.year}/${last.month.toString().padLeft(2, '0')}/${last.day.toString().padLeft(2, '0')}'
                                              : '';
                                          return isAr
                                              ? 'تذكيرات: ${user.profileReminderCount}$lastStr'
                                              : 'Reminders: ${user.profileReminderCount}$lastStr';
                                        }(),
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w600,
                                          color: user.hasProfileReminderNoResponseAlert
                                              ? AppColors.statusDanger
                                              : AppColors.statusInfo,
                                        ),
                                      ),
                                    ),
                                    if (user.hasProfileReminderNoResponseAlert)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppColors.statusDanger
                                              .withValues(alpha: 0.15),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          isAr
                                              ? 'تنبيه: ٤+ تذكيرات بلا استجابة'
                                              : 'Alert: 4+ no response',
                                          style: const TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.statusDanger,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                            ],
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),

              // Last Mood
              if (!isNarrow)
                Expanded(
                  flex: 1,
                  child: FutureBuilder<QuerySnapshot>(
                    future: FirebaseFirestore.instance
                        .collection('mood_entries')
                        .where('user_id', isEqualTo: user.id)
                        .orderBy('created_at', descending: true)
                        .limit(1)
                        .get(),
                    builder: (context, snap) {
                      if (!snap.hasData || snap.data!.docs.isEmpty) {
                        return Text(
                          '—',
                          style: TextStyle(
                            fontSize: 14,
                            color: isDark ? Colors.white38 : Colors.black26,
                          ),
                        );
                      }
                      final data =
                          snap.data!.docs.first.data() as Map<String, dynamic>;
                      final mood = (data['mood'] ?? 'neutral').toString();
                      return Row(
                        children: [
                          Text(
                            _moodEmoji(mood),
                            style: const TextStyle(fontSize: 16),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            mood,
                            style: TextStyle(
                              fontSize: 11,
                              color: isDark
                                  ? Colors.white70
                                  : AppColors.textSecondary,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),

              // Gold Coins
              Expanded(
                flex: 1,
                child: Builder(
                  builder: (context) {
                    final milestone = coinMilestoneLabel(goldCoins, isAr: isAr);
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.monetization_on_rounded,
                              size: 15,
                              color: Color(0xFFD97706),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '$goldCoins',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: isDark
                                    ? Colors.white
                                    : AppColors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                        if (milestone != null) ...[
                          const SizedBox(height: 2),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFD97706).withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              milestone,
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFFD97706),
                              ),
                            ),
                          ),
                        ],
                      ],
                    );
                  },
                ),
              ),

              // Last Activity
              if (!isNarrow)
                Expanded(
                  flex: 1,
                  child: Text(
                    formatRelativeActivity(lastActiveAt, isAr: isAr),
                    style: TextStyle(
                      fontSize: 12.5,
                      color: isDark
                          ? AppColors.adminTextSecondary
                          : AppColors.textSecondary,
                    ),
                  ),
                ),

              // Status
              Expanded(
                flex: 1,
                child: _StatusBadge(isPremium: user.isPremium, isDark: isDark),
              ),

              // Role
              Expanded(
                flex: 1,
                child: _RoleBadge(role: user.role, isDark: isDark),
              ),

              // Joined Date
              if (!isNarrow)
                Expanded(
                  flex: 1,
                  child: Text(
                    user.createdAt != null
                        ? '${user.createdAt!.day}/${user.createdAt!.month}/${user.createdAt!.year}'
                        : 'N/A',
                    style: TextStyle(
                      fontSize: 13,
                      color: isDark
                          ? AppColors.adminTextSecondary
                          : AppColors.textSecondary,
                    ),
                  ),
                ),

              // Actions
              Expanded(
                flex: 1,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: 28,
                      height: 28,
                      child: IconButton(
                        padding: EdgeInsets.zero,
                        iconSize: 16,
                        constraints: const BoxConstraints(),
                        icon: Icon(
                          Icons.visibility_outlined,
                          size: 16,
                          color: isDark
                              ? AppColors.adminTextSecondary
                              : AppColors.textSecondary,
                        ),
                        onPressed: onTap,
                        tooltip: 'View Profile',
                      ),
                    ),
                    SizedBox(
                      width: 28,
                      height: 28,
                      child: PopupMenuButton<String>(
                        padding: EdgeInsets.zero,
                        iconSize: 16,
                        icon: Icon(
                          Icons.more_vert_rounded,
                          size: 16,
                          color: isDark
                              ? AppColors.adminTextSecondary
                              : AppColors.textSecondary,
                        ),
                        tooltip: 'More Actions',
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        color: isDark ? AppColors.adminSurface : Colors.white,
                        onSelected: (value) {
                          if (value == 'message') {
                            final thread = ChatThread(
                              userId: user.id,
                              userEmail: user.email,
                              userName: user.displayName ?? 'User',
                              lastMessage: '',
                              lastMessageTime: DateTime.now(),
                            );
                            context.push(
                              '/admin/chat/detail/${user.id}',
                              extra: thread,
                            );
                          } else if (value.startsWith('role_')) {
                            onRoleChange(value.substring(5));
                          } else if (value == 'toggle_premium') {
                            onTogglePremium();
                          }
                        },
                        itemBuilder: (context) => [
                          PopupMenuItem(
                            value: 'message',
                            child: Row(
                              children: [
                                Icon(
                                  Icons.chat_bubble_outline_rounded,
                                  size: 18,
                                  color: isDark
                                      ? AppColors.adminTextSecondary
                                      : AppColors.textSecondary,
                                ),
                                const SizedBox(width: 8),
                                const Text('Message User'),
                              ],
                            ),
                          ),
                          PopupMenuItem(
                            value: 'toggle_premium',
                            child: Row(
                              children: [
                                Icon(
                                  user.isPremium
                                      ? Icons.star_outline
                                      : Icons.workspace_premium_rounded,
                                  size: 18,
                                  color: user.isPremium
                                      ? AppColors.statusWarning
                                      : AppColors.statusSuccess,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  user.isPremium
                                      ? 'Revoke Premium'
                                      : 'Grant Premium',
                                ),
                              ],
                            ),
                          ),
                          const PopupMenuDivider(),
                          const PopupMenuItem(
                            value: 'role_user',
                            child: Row(
                              children: [
                                Icon(Icons.person_outline, size: 18),
                                SizedBox(width: 8),
                                Text('Set as User'),
                              ],
                            ),
                          ),
                          const PopupMenuItem(
                            value: 'role_therapist',
                            child: Row(
                              children: [
                                Icon(Icons.medical_services_outlined, size: 18),
                                SizedBox(width: 8),
                                Text('Set as Therapist'),
                              ],
                            ),
                          ),
                          const PopupMenuItem(
                            value: 'role_admin',
                            child: Row(
                              children: [
                                Icon(
                                  Icons.admin_panel_settings_outlined,
                                  size: 18,
                                ),
                                SizedBox(width: 8),
                                Text('Set as Admin'),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Risk Badge Widget
// Status Badge Widget
class _StatusBadge extends StatelessWidget {
  final bool isPremium;
  final bool isDark;

  const _StatusBadge({required this.isPremium, required this.isDark});

  @override
  Widget build(BuildContext context) {
    final color = isPremium ? AppColors.statusSuccess : AppColors.textMuted;
    final label = isPremium ? 'PREMIUM' : 'FREE';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

// Role Badge Widget
class _RoleBadge extends StatelessWidget {
  final String role;
  final bool isDark;

  const _RoleBadge({required this.role, required this.isDark});

  Color get _color {
    switch (role.toLowerCase()) {
      case 'admin':
        return AppColors.statusDanger;
      case 'therapist':
        return AppColors.statusInfo;
      default:
        return AppColors.textSecondary;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Text(
      role.toUpperCase(),
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        color: _color,
      ),
    );
  }
}

// Action Button Widget
class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isDark;
  final VoidCallback? onPressed;
  final bool isDisabled;

  const _ActionButton({
    required this.icon,
    required this.label,
    required this.isDark,
    this.onPressed,
    this.isDisabled = false,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AdminBento.surface(isDark),
      borderRadius: BorderRadius.circular(AdminBento.controlRadius),
      child: InkWell(
        onTap: isDisabled ? null : onPressed,
        borderRadius: BorderRadius.circular(AdminBento.controlRadius),
        child: Opacity(
          opacity: isDisabled ? 0.5 : 1.0,
          child: Container(
            height: AdminBento.controlHeight,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AdminBento.controlRadius),
              border: Border.all(color: AdminBento.borderStrong(isDark)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: 16,
                  color: AdminBento.textSecondary(isDark),
                ),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AdminBento.textPrimary(isDark),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// Filter Dropdown Widget
class _FilterDropdown extends StatelessWidget {
  final String label;
  final String? value;
  final bool isDark;
  final List<DropdownMenuItem<String?>> items;
  final Function(String?) onChanged;

  const _FilterDropdown({
    required this.label,
    required this.value,
    required this.isDark,
    required this.items,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: AdminBento.surface(isDark),
        borderRadius: BorderRadius.circular(AdminBento.controlRadius),
        border: Border.all(color: AdminBento.borderStrong(isDark)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String?>(
          value: value,
          hint: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              color: isDark
                  ? AppColors.adminTextSecondary
                  : AppColors.textMuted,
            ),
          ),
          icon: Icon(
            Icons.keyboard_arrow_down_rounded,
            color: isDark ? AppColors.adminTextSecondary : AppColors.textMuted,
          ),
          dropdownColor: isDark ? AppColors.adminSurface : Colors.white,
          style: TextStyle(
            fontSize: 13,
            color: isDark ? Colors.white : AppColors.textPrimary,
          ),
          items: items,
          onChanged: onChanged,
        ),
      ),
    );
  }
}

// Filter Chip Widget
class _FilterChip extends StatelessWidget {
  final String label;
  final bool isDark;
  final VoidCallback onRemove;

  const _FilterChip({
    required this.label,
    required this.isDark,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(width: 6),
          GestureDetector(
            onTap: onRemove,
            child: const Icon(
              Icons.close_rounded,
              size: 14,
              color: AppColors.primary,
            ),
          ),
        ],
      ),
    );
  }
}
