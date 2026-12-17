import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/l10n/language_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../auth/providers/auth_provider.dart';
import '../models/rbac_permissions.dart';
import '../providers/rbac_permissions_provider.dart';

/// Interactive editable per-role RBAC permission matrix backed by
/// `system_settings/rbac_permissions`. Editable exclusively by Owner accounts.
class RbacPermissionsMatrixCard extends ConsumerStatefulWidget {
  final Map<String, int> roleUserCounts;

  const RbacPermissionsMatrixCard({
    super.key,
    this.roleUserCounts = const <String, int>{},
  });

  @override
  ConsumerState<RbacPermissionsMatrixCard> createState() =>
      _RbacPermissionsMatrixCardState();
}

class _RbacPermissionsMatrixCardState
    extends ConsumerState<RbacPermissionsMatrixCard> {
  RbacPermissionsMatrix? _draft;
  bool _saving = false;
  bool _dirty = false;

  void _togglePermission(
    RbacPermissionsMatrix base,
    String roleKey,
    String permissionKey,
    bool value,
  ) {
    final current = _draft ?? base;
    setState(() {
      _draft = current.withPermission(
        roleKey: roleKey,
        permissionKey: permissionKey,
        enabled: value,
      );
      _dirty = true;
    });
  }

  Future<void> _saveChanges(bool isAr) async {
    final draft = _draft;
    if (draft == null || _saving) return;
    setState(() => _saving = true);
    try {
      await ref.read(rbacPermissionsServiceProvider).saveMatrix(draft);
      if (mounted) {
        setState(() {
          _dirty = false;
          _draft = null;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isAr
                  ? 'تم حفظ صلاحيات الأدوار وتسجيل التعديل في سجل التدقيق.'
                  : 'Role permissions saved and recorded in audit log.',
            ),
            backgroundColor: AppColors.statusSuccess,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isAr
                  ? 'تعذر حفظ الصلاحيات (يتطلب صلاحية المالك): $e'
                  : 'Failed to save permissions (Owner only): $e',
            ),
            backgroundColor: AppColors.statusDanger,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _resetToDefaults(bool isAr) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isAr ? 'استعادة الصلاحيات الافتراضية' : 'Reset Default Permissions'),
        content: Text(
          isAr
              ? 'هل تريد إعادة تعيين جميع صلاحيات الأدوار (المشرف، الأخصائي، المستخدم) إلى الإعدادات الافتراضية؟'
              : 'Reset all role permissions back to factory defaults?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(isAr ? 'إلغاء' : 'Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(isAr ? 'استعادة' : 'Reset'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() {
      _draft = RbacPermissionsMatrix.defaults();
      _dirty = true;
    });
    await _saveChanges(isAr);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isAr = ref.watch(languageProvider).language == AppLanguage.arabic;
    final isOwner = ref.watch(isOwnerAdminProvider);
    final matrixAsync = ref.watch(rbacPermissionsProvider);
    final liveMatrix = matrixAsync.valueOrNull ?? RbacPermissionsMatrix.defaults();
    final matrix = _draft ?? liveMatrix;

    final textPrimary = isDark ? Colors.white : AppColors.textPrimary;
    final textSecondary = isDark
        ? AppColors.adminTextSecondary
        : AppColors.textSecondary;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? AppColors.adminSurface : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? AppColors.adminBorder : AppColors.borderLight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 10,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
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
                      Icons.admin_panel_settings_rounded,
                      color: AppColors.primary,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isAr
                            ? 'مصفوفة صلاحيات الأدوار القابلة للتحرير (RBAC)'
                            : 'Editable Role Permissions Matrix (RBAC)',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        isOwner
                            ? (isAr
                                  ? 'يمكنك تعديل صلاحيات كل دور بدقة وحفظها مباشرة على الخادم.'
                                  : 'Edit per-role permissions and persist directly to Firestore.')
                            : (isAr
                                  ? 'عرض فقط — تعديل الصلاحيات متاح لحساب المالك حصراً.'
                                  : 'Read-only — only the Owner account can modify RBAC permissions.'),
                        style: TextStyle(fontSize: 12, color: textSecondary),
                      ),
                    ],
                  ),
                ],
              ),
              if (isOwner)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _saving ? null : () => _resetToDefaults(isAr),
                      icon: const Icon(Icons.restore_rounded, size: 16),
                      label: Text(isAr ? 'افتراضي' : 'Reset'),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.icon(
                      onPressed: (!_dirty || _saving)
                          ? null
                          : () => _saveChanges(isAr),
                      icon: _saving
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.save_rounded, size: 16),
                      label: Text(isAr ? 'حفظ الصلاحيات' : 'Save Permissions'),
                    ),
                  ],
                ),
            ],
          ),
          if (!isOwner) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.statusWarning.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: AppColors.statusWarning.withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.lock_outline_rounded,
                    size: 16,
                    color: AppColors.statusWarning,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isAr
                          ? 'مفاتيح التعديل مقفلة لحماية الصلاحيات — تواصل مع المالك لتعديل أدوار الفريق.'
                          : 'Editing switches are locked to the Owner account for security.',
                      style: TextStyle(fontSize: 12, color: textPrimary),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              headingRowColor: WidgetStatePropertyAll(
                isDark ? AppColors.adminGlass : const Color(0xFFF8FAFC),
              ),
              columns: [
                DataColumn(
                  label: Text(
                    isAr ? 'الصلاحية' : 'Permission',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: textPrimary,
                    ),
                  ),
                ),
                ...kRbacRoles.map((role) {
                  final count = widget.roleUserCounts[role.key];
                  final title = isAr ? role.labelAr : role.labelEn;
                  return DataColumn(
                    label: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          count != null ? '$title ($count)' : title,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: textPrimary,
                          ),
                        ),
                        if (role.locked) ...[
                          const SizedBox(width: 4),
                          Icon(Icons.lock_rounded, size: 13, color: textSecondary),
                        ],
                      ],
                    ),
                  );
                }),
              ],
              rows: kRbacPermissionSpecs.map((spec) {
                return DataRow(
                  cells: [
                    DataCell(
                      Text(
                        isAr ? spec.labelAr : spec.labelEn,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: textPrimary,
                        ),
                      ),
                    ),
                    ...kRbacRoles.map((role) {
                      final enabled = matrix.hasPermission(role.key, spec.key);
                      final editable =
                          isOwner && !role.locked && !spec.ownerOnly && !_saving;
                      return DataCell(
                        Switch(
                          value: enabled,
                          activeThumbColor: AppColors.primary,
                          onChanged: editable
                              ? (val) => _togglePermission(
                                  liveMatrix,
                                  role.key,
                                  spec.key,
                                  val,
                                )
                              : null,
                        ),
                      );
                    }),
                  ],
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}
