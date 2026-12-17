import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/activity_log.dart';
import '../models/rbac_permissions.dart';
import 'activity_log_provider.dart';

/// Streams the editable RBAC permissions matrix from `system_settings/rbac_permissions`.
final rbacPermissionsProvider = StreamProvider<RbacPermissionsMatrix>((ref) {
  if (Firebase.apps.isEmpty) {
    return Stream.value(RbacPermissionsMatrix.defaults());
  }
  return FirebaseFirestore.instance
      .collection('system_settings')
      .doc('rbac_permissions')
      .snapshots()
      .map((snap) => RbacPermissionsMatrix.fromMap(snap.data()))
      .handleError((_) => RbacPermissionsMatrix.defaults());
});

class RbacPermissionsService {
  final FirebaseFirestore _firestore;
  final ActivityLogService _auditLog;

  RbacPermissionsService({
    FirebaseFirestore? firestore,
    ActivityLogService? auditLog,
  }) : _firestore = firestore ?? FirebaseFirestore.instance,
       _auditLog = auditLog ?? ActivityLogService(firestore: firestore);

  Future<void> saveMatrix(
    RbacPermissionsMatrix matrix, {
    String? summaryAr,
    String? summaryEn,
    Map<String, dynamic>? diffMeta,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    final uid = user?.uid ?? 'owner';
    final name = user?.displayName?.trim().isNotEmpty == true
        ? user!.displayName!.trim()
        : (user?.email ?? 'المالك');

    await _firestore
        .collection('system_settings')
        .doc('rbac_permissions')
        .set(
          matrix.toFirestore(updatedByUid: uid, updatedByName: name),
          SetOptions(merge: true),
        );

    await _auditLog.logAdminAction(
      type: ActivityType.rbacUpdated,
      actorUid: uid,
      actorName: name,
      actorRole: 'owner',
      targetId: 'system_settings/rbac_permissions',
      descriptionAr: summaryAr ?? 'حدّث مصفوفة الصلاحيات للأدوار الإدارية',
      descriptionEn: summaryEn ?? 'Updated role-based access permissions matrix',
      metadata: diffMeta,
    );
  }
}

final rbacPermissionsServiceProvider = Provider<RbacPermissionsService>((ref) {
  return RbacPermissionsService();
});
