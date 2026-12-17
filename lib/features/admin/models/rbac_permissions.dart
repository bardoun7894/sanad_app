import 'package:cloud_firestore/cloud_firestore.dart';

/// Canonical RBAC permission keys configurable per role in `system_settings/rbac_permissions`.
class RbacPermissionSpec {
  final String key;
  final String labelAr;
  final String labelEn;
  final bool ownerOnly;

  const RbacPermissionSpec({
    required this.key,
    required this.labelAr,
    required this.labelEn,
    this.ownerOnly = false,
  });
}

const List<RbacPermissionSpec> kRbacPermissionSpecs = [
  RbacPermissionSpec(
    key: 'manage_users',
    labelAr: 'إدارة المستخدمين وحساباتهم',
    labelEn: 'Manage Users & Accounts',
  ),
  RbacPermissionSpec(
    key: 'manage_therapists',
    labelAr: 'اعتماد وإدارة الأخصائيين',
    labelEn: 'Approve & Manage Therapists',
  ),
  RbacPermissionSpec(
    key: 'manage_bookings',
    labelAr: 'إدارة المواعيد والحجوزات',
    labelEn: 'Manage Bookings',
  ),
  RbacPermissionSpec(
    key: 'manage_content',
    labelAr: 'نشر وتعديل المحتوى والاقتباسات',
    labelEn: 'Manage CMS Content & Quotes',
  ),
  RbacPermissionSpec(
    key: 'manage_community',
    labelAr: 'إشراف المجتمع والبلاغات',
    labelEn: 'Moderate Community & Reports',
  ),
  RbacPermissionSpec(
    key: 'send_notifications',
    labelAr: 'إرسال حملات الإشعارات',
    labelEn: 'Send Notification Campaigns',
  ),
  RbacPermissionSpec(
    key: 'view_analytics',
    labelAr: 'عرض التحليلات والتقارير',
    labelEn: 'View Analytics & Reports',
  ),
  RbacPermissionSpec(
    key: 'manage_billing',
    labelAr: 'إدارة المدفوعات والاشتراكات',
    labelEn: 'Manage Billing & Subscriptions',
  ),
  RbacPermissionSpec(
    key: 'manage_settings',
    labelAr: 'تعديل إعدادات النظام والميزات',
    labelEn: 'Edit System Settings & Flags',
  ),
  RbacPermissionSpec(
    key: 'view_audit_logs',
    labelAr: 'الاطلاع على سجل التدقيق وتصديره',
    labelEn: 'View & Export Audit Logs',
  ),
  RbacPermissionSpec(
    key: 'reveal_secrets',
    labelAr: 'إظهار وتعديل مفاتيح API السرية (المالك فقط)',
    labelEn: 'Reveal & Edit API Secrets (Owner Only)',
    ownerOnly: true,
  ),
];

const List<({String key, String labelAr, String labelEn, bool locked})>
    kRbacRoles = [
      (key: 'owner', labelAr: 'المالك', labelEn: 'Owner', locked: true),
      (key: 'admin', labelAr: 'مشرف إداري', labelEn: 'Admin', locked: false),
      (key: 'therapist', labelAr: 'أخصائي', labelEn: 'Therapist', locked: false),
      (key: 'user', labelAr: 'مستخدم', labelEn: 'User', locked: false),
    ];

class RbacPermissionsMatrix {
  final Map<String, Map<String, bool>> roles;
  final DateTime? updatedAt;
  final String? updatedByName;

  const RbacPermissionsMatrix({
    required this.roles,
    this.updatedAt,
    this.updatedByName,
  });

  static RbacPermissionsMatrix defaults() {
    final ownerMap = <String, bool>{
      for (final p in kRbacPermissionSpecs) p.key: true,
    };
    final adminMap = <String, bool>{
      for (final p in kRbacPermissionSpecs) p.key: !p.ownerOnly,
    };
    final therapistMap = <String, bool>{
      for (final p in kRbacPermissionSpecs)
        p.key: p.key == 'manage_bookings',
    };
    final userMap = <String, bool>{
      for (final p in kRbacPermissionSpecs) p.key: false,
    };
    return RbacPermissionsMatrix(
      roles: {
        'owner': ownerMap,
        'admin': adminMap,
        'therapist': therapistMap,
        'user': userMap,
      },
    );
  }

  factory RbacPermissionsMatrix.fromMap(Map<String, dynamic>? data) {
    final base = defaults();
    if (data == null || data['roles'] is! Map) return base;

    final rawRoles = Map<String, dynamic>.from(data['roles'] as Map);
    final merged = <String, Map<String, bool>>{};

    for (final role in kRbacRoles) {
      final defaultRoleMap = Map<String, bool>.from(base.roles[role.key]!);
      if (role.locked) {
        // Owner permissions are strictly immutable (always true).
        merged[role.key] = defaultRoleMap;
        continue;
      }
      final stored = rawRoles[role.key];
      if (stored is Map) {
        for (final spec in kRbacPermissionSpecs) {
          if (spec.ownerOnly) {
            defaultRoleMap[spec.key] = false;
          } else if (stored[spec.key] is bool) {
            defaultRoleMap[spec.key] = stored[spec.key] as bool;
          }
        }
      }
      merged[role.key] = defaultRoleMap;
    }

    DateTime? updatedAt;
    final ts = data['updated_at'];
    if (ts is Timestamp) updatedAt = ts.toDate();
    if (ts is String) updatedAt = DateTime.tryParse(ts);

    return RbacPermissionsMatrix(
      roles: merged,
      updatedAt: updatedAt,
      updatedByName: data['updated_by_name'] as String?,
    );
  }

  bool hasPermission(String roleKey, String permissionKey) {
    if (roleKey == 'owner') return true;
    final spec = kRbacPermissionSpecs
        .where((s) => s.key == permissionKey)
        .firstOrNull;
    if (spec != null && spec.ownerOnly) return false;
    return roles[roleKey]?[permissionKey] == true;
  }

  RbacPermissionsMatrix withPermission({
    required String roleKey,
    required String permissionKey,
    required bool enabled,
  }) {
    if (roleKey == 'owner') return this;
    final spec = kRbacPermissionSpecs
        .where((s) => s.key == permissionKey)
        .firstOrNull;
    if (spec != null && spec.ownerOnly) return this;

    final nextRoles = <String, Map<String, bool>>{
      for (final e in roles.entries) e.key: Map<String, bool>.from(e.value),
    };
    nextRoles.putIfAbsent(roleKey, () => <String, bool>{});
    nextRoles[roleKey]![permissionKey] = enabled;

    return RbacPermissionsMatrix(
      roles: nextRoles,
      updatedAt: DateTime.now(),
      updatedByName: updatedByName,
    );
  }

  Map<String, dynamic> toFirestore({
    required String updatedByUid,
    required String updatedByName,
  }) {
    return {
      'roles': roles,
      'updated_by': updatedByUid,
      'updated_by_name': updatedByName,
      'updated_at': FieldValue.serverTimestamp(),
      'version': 1,
    };
  }
}
