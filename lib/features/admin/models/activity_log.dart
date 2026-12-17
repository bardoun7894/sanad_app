import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

enum ActivityType {
  // End-user activity events
  sessionCompleted,
  bookingCreated,
  moodLogged,
  postCreated,
  userRegistered,
  reportGenerated,
  // Admin operational & security audit events
  userUpdated,
  userSuspended,
  userBlocked,
  userUnblocked,
  userDeleted,
  roleChanged,
  therapistApproved,
  therapistRejected,
  paymentVerified,
  subscriptionAssigned,
  subscriptionRevoked,
  bookingCancelled,
  settingsChanged,
  rbacUpdated,
  secretRevealed,
  apiKeysUpdated,
  campaignCreated,
  campaignCancelled,
  other,
}

const Set<ActivityType> kAdminActionActivityTypes = {
  ActivityType.userUpdated,
  ActivityType.userSuspended,
  ActivityType.userBlocked,
  ActivityType.userUnblocked,
  ActivityType.userDeleted,
  ActivityType.roleChanged,
  ActivityType.therapistApproved,
  ActivityType.therapistRejected,
  ActivityType.paymentVerified,
  ActivityType.subscriptionAssigned,
  ActivityType.subscriptionRevoked,
  ActivityType.bookingCancelled,
  ActivityType.settingsChanged,
  ActivityType.rbacUpdated,
  ActivityType.secretRevealed,
  ActivityType.apiKeysUpdated,
  ActivityType.campaignCreated,
  ActivityType.campaignCancelled,
};

class ActivityLog {
  final String id;
  final ActivityType type;
  final String userId;
  final String userName;
  final String description;
  final String? descriptionAr;
  final String? descriptionEn;
  final DateTime timestamp;
  final String? actorUid;
  final String? actorName;
  final String? actorRole;
  final String? targetId;
  final String logScope; // 'admin' | 'user'
  final Map<String, dynamic>? metadata;

  const ActivityLog({
    required this.id,
    required this.type,
    required this.userId,
    required this.userName,
    required this.description,
    this.descriptionAr,
    this.descriptionEn,
    required this.timestamp,
    this.actorUid,
    this.actorName,
    this.actorRole,
    this.targetId,
    this.logScope = 'user',
    this.metadata,
  });

  bool get isAdminAction {
    if (logScope == 'admin') return true;
    if (actorRole == 'admin' || actorRole == 'owner') return true;
    if (kAdminActionActivityTypes.contains(type)) return true;
    final lowerDesc = description.toLowerCase();
    if (lowerDesc.startsWith('cancelled booking') ||
        lowerDesc.startsWith('approved therapist') ||
        lowerDesc.startsWith('rejected therapist') ||
        lowerDesc.startsWith('verified payment') ||
        lowerDesc.startsWith('assigned subscription') ||
        lowerDesc.startsWith('revoked subscription') ||
        lowerDesc.startsWith('updated setting')) {
      return true;
    }
    return false;
  }

  String get displayActor =>
      (actorName != null && actorName!.trim().isNotEmpty)
          ? actorName!.trim()
          : (userName.trim().isNotEmpty && userName != 'Unknown'
                ? userName.trim()
                : (actorUid ?? userId));

  factory ActivityLog.fromFirestore(
    DocumentSnapshot doc, {
    String? forceScope,
  }) {
    final data = (doc.data() as Map<String, dynamic>?) ?? const {};
    return ActivityLog.fromMap(doc.id, data, forceScope: forceScope);
  }

  factory ActivityLog.fromMap(
    String id,
    Map<String, dynamic> data, {
    String? forceScope,
  }) {
    final type = _parseActivityType(data['type'] as String?);
    final rawScope = (forceScope ?? data['log_scope'] as String? ?? '').trim();
    final inferredScope = rawScope.isNotEmpty
        ? rawScope
        : (kAdminActionActivityTypes.contains(type) ? 'admin' : 'user');
    final rawMeta = data['metadata'];
    final metadata = rawMeta is Map
        ? Map<String, dynamic>.from(rawMeta)
        : null;

    return ActivityLog(
      id: id,
      type: type,
      userId: data['user_id'] as String? ?? '',
      userName: data['user_name'] as String? ?? 'غير معروف',
      description: data['description'] as String? ?? '',
      descriptionAr: data['description_ar'] as String?,
      descriptionEn: data['description_en'] as String?,
      timestamp: _parseTimestamp(data['timestamp'] ?? data['created_at']),
      actorUid: data['actor_uid'] as String?,
      actorName: data['actor_name'] as String?,
      actorRole: data['actor_role'] as String?,
      targetId: data['target_id'] as String?,
      logScope: inferredScope,
      metadata: metadata,
    );
  }

  /// Parse timestamp from Firestore which may be a Timestamp, String (ISO8601),
  /// int (milliseconds since epoch), or null.
  static DateTime _parseTimestamp(dynamic value) {
    if (value == null) return DateTime.now();
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) {
      return DateTime.tryParse(value) ?? DateTime.now();
    }
    if (value is int) {
      return DateTime.fromMillisecondsSinceEpoch(value);
    }
    return DateTime.now();
  }

  Map<String, dynamic> toFirestore() {
    return {
      'type': type.name,
      'log_scope': logScope,
      'user_id': userId,
      'user_name': userName,
      'description': description,
      if (descriptionAr != null) 'description_ar': descriptionAr,
      if (descriptionEn != null) 'description_en': descriptionEn,
      'timestamp': FieldValue.serverTimestamp(),
      if (actorUid != null) 'actor_uid': actorUid,
      if (actorName != null) 'actor_name': actorName,
      if (actorRole != null) 'actor_role': actorRole,
      if (targetId != null) 'target_id': targetId,
      if (metadata != null) 'metadata': metadata,
    };
  }

  static ActivityType _parseActivityType(String? typeString) {
    if (typeString == null || typeString.trim().isEmpty) {
      return ActivityType.other;
    }

    switch (typeString.trim()) {
      case 'sessionCompleted':
        return ActivityType.sessionCompleted;
      case 'bookingCreated':
        return ActivityType.bookingCreated;
      case 'bookingCancelled':
        return ActivityType.bookingCancelled;
      case 'moodLogged':
        return ActivityType.moodLogged;
      case 'postCreated':
        return ActivityType.postCreated;
      case 'userRegistered':
        return ActivityType.userRegistered;
      case 'reportGenerated':
        return ActivityType.reportGenerated;
      case 'userUpdated':
        return ActivityType.userUpdated;
      case 'userSuspended':
        return ActivityType.userSuspended;
      case 'userBlocked':
        return ActivityType.userBlocked;
      case 'userUnblocked':
        return ActivityType.userUnblocked;
      case 'userDeleted':
        return ActivityType.userDeleted;
      case 'roleChanged':
        return ActivityType.roleChanged;
      case 'therapistApproved':
        return ActivityType.therapistApproved;
      case 'therapistRejected':
        return ActivityType.therapistRejected;
      case 'paymentVerified':
        return ActivityType.paymentVerified;
      case 'subscriptionAssigned':
        return ActivityType.subscriptionAssigned;
      case 'subscriptionRevoked':
        return ActivityType.subscriptionRevoked;
      case 'settingsChanged':
        return ActivityType.settingsChanged;
      case 'rbacUpdated':
        return ActivityType.rbacUpdated;
      case 'secretRevealed':
        return ActivityType.secretRevealed;
      case 'apiKeysUpdated':
        return ActivityType.apiKeysUpdated;
      case 'campaignCreated':
        return ActivityType.campaignCreated;
      case 'campaignCancelled':
        return ActivityType.campaignCancelled;
      default:
        return ActivityType.other;
    }
  }

  /// Localized label for the action type pill.
  String localizedTypeLabel(bool isAr) {
    switch (type) {
      case ActivityType.sessionCompleted:
        return isAr ? 'اكتمال جلسة' : 'Session Completed';
      case ActivityType.bookingCreated:
        return isAr ? 'حجز جديد' : 'Booking Created';
      case ActivityType.bookingCancelled:
        return isAr ? 'إلغاء حجز' : 'Booking Cancelled';
      case ActivityType.moodLogged:
        return isAr ? 'تسجيل مزاج' : 'Mood Logged';
      case ActivityType.postCreated:
        return isAr ? 'منشور مجتمعي' : 'Community Post';
      case ActivityType.userRegistered:
        return isAr ? 'تسجيل مستخدم' : 'User Registered';
      case ActivityType.reportGenerated:
        return isAr ? 'توليد تقرير' : 'Report Generated';
      case ActivityType.userUpdated:
        return isAr ? 'تحديث مستخدم' : 'User Updated';
      case ActivityType.userSuspended:
        return isAr ? 'تعليق حساب' : 'User Suspended';
      case ActivityType.userBlocked:
        return isAr ? 'حظر مستخدم' : 'User Blocked';
      case ActivityType.userUnblocked:
        return isAr ? 'رفع الحظر' : 'User Unblocked';
      case ActivityType.userDeleted:
        return isAr ? 'حذف حساب' : 'User Deleted';
      case ActivityType.roleChanged:
        return isAr ? 'تغيير صلاحية' : 'Role Changed';
      case ActivityType.therapistApproved:
        return isAr ? 'اعتماد أخصائي' : 'Therapist Approved';
      case ActivityType.therapistRejected:
        return isAr ? 'رفض أخصائي' : 'Therapist Rejected';
      case ActivityType.paymentVerified:
        return isAr ? 'تأكيد دفع' : 'Payment Verified';
      case ActivityType.subscriptionAssigned:
        return isAr ? 'منح اشتراك' : 'Subscription Assigned';
      case ActivityType.subscriptionRevoked:
        return isAr ? 'إلغاء اشتراك' : 'Subscription Revoked';
      case ActivityType.settingsChanged:
        return isAr ? 'تعديل إعدادات' : 'Settings Changed';
      case ActivityType.rbacUpdated:
        return isAr ? 'تحديث الصلاحيات' : 'RBAC Updated';
      case ActivityType.secretRevealed:
        return isAr ? 'إظهار مفتاح سري' : 'Secret Revealed';
      case ActivityType.apiKeysUpdated:
        return isAr ? 'تحديث مفاتيح الربط' : 'API Keys Updated';
      case ActivityType.campaignCreated:
        return isAr ? 'إنشاء حملة إشعارات' : 'Campaign Created';
      case ActivityType.campaignCancelled:
        return isAr ? 'إلغاء حملة إشعارات' : 'Campaign Cancelled';
      case ActivityType.other:
        return isAr ? 'عملية أخرى' : 'Other Event';
    }
  }

  /// Returns an Arabic-localized description, translating legacy English
  /// templates cleanly at render time when `isAr` is true.
  String localizedDescription(bool isAr) {
    if (isAr && descriptionAr != null && descriptionAr!.trim().isNotEmpty) {
      return descriptionAr!.trim();
    }
    if (!isAr && descriptionEn != null && descriptionEn!.trim().isNotEmpty) {
      return descriptionEn!.trim();
    }
    final raw = description.trim();
    if (!isAr || raw.isEmpty) return raw;

    return translateLegacyActivityDescriptionToAr(raw, type: type, metadata: metadata);
  }

  /// Translates legacy persisted English activity descriptions into natural Arabic.
  static String translateLegacyActivityDescriptionToAr(
    String raw, {
    ActivityType? type,
    Map<String, dynamic>? metadata,
  }) {
    final trimmed = raw.trim();
    // Already contains Arabic characters -> return as-is.
    if (RegExp(r'[\u0600-\u06FF]').hasMatch(trimmed)) {
      return trimmed;
    }

    final completedMatch = RegExp(r'^completed a session with (.+)$', caseSensitive: false)
        .firstMatch(trimmed);
    if (completedMatch != null) {
      return 'أكمل جلسة مع ${completedMatch.group(1)}';
    }

    final bookedMatch = RegExp(r'^booked a session with (.+)$', caseSensitive: false)
        .firstMatch(trimmed);
    if (bookedMatch != null) {
      return 'حجز جلسة مع ${bookedMatch.group(1)}';
    }

    final moodMatch = RegExp(r'^logged mood:\s*(.+)$', caseSensitive: false)
        .firstMatch(trimmed);
    if (moodMatch != null) {
      return 'سجّل حالته المزاجية: ${_translateMood(moodMatch.group(1)!)}';
    }

    if (trimmed.toLowerCase() == 'created a community post') {
      return 'نشر مشاركة جديدة في المجتمع';
    }
    if (trimmed.toLowerCase() == 'joined sanad') {
      return 'انضم إلى سند ثيرابي';
    }

    final approvedMatch = RegExp(r'^approved therapist (.+)$', caseSensitive: false)
        .firstMatch(trimmed);
    if (approvedMatch != null) {
      return 'اعتمد الأخصائي ${approvedMatch.group(1)}';
    }

    final rejectedMatch = RegExp(r'^rejected therapist (.+)$', caseSensitive: false)
        .firstMatch(trimmed);
    if (rejectedMatch != null) {
      return 'رفض طلب الأخصائي ${rejectedMatch.group(1)}';
    }

    final verifiedPaymentMatch = RegExp(
      r'^verified payment of \$?([\d.,]+)\s*(USD|SAR)?\s*for (.+)$',
      caseSensitive: false,
    ).firstMatch(trimmed);
    if (verifiedPaymentMatch != null) {
      final amount = verifiedPaymentMatch.group(1);
      final currency = verifiedPaymentMatch.group(2) ?? 'USD';
      final target = verifiedPaymentMatch.group(3);
      return 'أكّد دفعة بقيمة $amount $currency لصالح $target';
    }

    final cancelledBookingMatch = RegExp(
      r'^cancelled booking\s*(.+)$',
      caseSensitive: false,
    ).firstMatch(trimmed);
    if (cancelledBookingMatch != null) {
      return 'ألغى الحجز ${cancelledBookingMatch.group(1)}';
    }

    final assignedSubMatch = RegExp(
      r'^assigned subscription\s*(.+)$',
      caseSensitive: false,
    ).firstMatch(trimmed);
    if (assignedSubMatch != null) {
      return 'منح اشتراكاً: ${assignedSubMatch.group(1)}';
    }

    final revokedSubMatch = RegExp(
      r'^revoked subscription\s*(.+)$',
      caseSensitive: false,
    ).firstMatch(trimmed);
    if (revokedSubMatch != null) {
      return 'ألغى اشتراك: ${revokedSubMatch.group(1)}';
    }

    final blockedMatch = RegExp(r'^blocked user\s*(.*)$', caseSensitive: false)
        .firstMatch(trimmed);
    if (blockedMatch != null) {
      final name = blockedMatch.group(1)?.trim() ?? '';
      return name.isEmpty ? 'حظر حساب مستخدم' : 'حظر المستخدم $name';
    }

    final unblockedMatch = RegExp(r'^unblocked user\s*(.*)$', caseSensitive: false)
        .firstMatch(trimmed);
    if (unblockedMatch != null) {
      final name = unblockedMatch.group(1)?.trim() ?? '';
      return name.isEmpty ? 'رفع الحظر عن مستخدم' : 'رفع الحظر عن المستخدم $name';
    }

    final deletedMatch = RegExp(r'^deleted user\s*(.*)$', caseSensitive: false)
        .firstMatch(trimmed);
    if (deletedMatch != null) {
      final name = deletedMatch.group(1)?.trim() ?? '';
      return name.isEmpty ? 'حذف حساب مستخدم' : 'حذف حساب المستخدم $name';
    }

    if (trimmed.toLowerCase().contains('generated') &&
        trimmed.toLowerCase().contains('report')) {
      return 'أنشأ تقريراً ذكياً للحالة';
    }

    return trimmed;
  }

  static String _translateMood(String mood) {
    switch (mood.trim().toLowerCase()) {
      case 'happy':
        return 'سعيد';
      case 'calm':
        return 'هادئ';
      case 'anxious':
        return 'قلق';
      case 'sad':
        return 'حزين';
      case 'angry':
        return 'غاضب';
      case 'tired':
        return 'متعب';
      default:
        return mood;
    }
  }

  IconData get icon {
    switch (type) {
      case ActivityType.sessionCompleted:
        return Icons.check_circle;
      case ActivityType.bookingCreated:
        return Icons.calendar_today;
      case ActivityType.bookingCancelled:
        return Icons.event_busy;
      case ActivityType.moodLogged:
        return Icons.mood;
      case ActivityType.postCreated:
        return Icons.forum;
      case ActivityType.userRegistered:
        return Icons.person_add;
      case ActivityType.reportGenerated:
        return Icons.summarize_outlined;
      case ActivityType.userUpdated:
        return Icons.edit;
      case ActivityType.userSuspended:
      case ActivityType.userBlocked:
        return Icons.block;
      case ActivityType.userUnblocked:
        return Icons.lock_open_rounded;
      case ActivityType.userDeleted:
        return Icons.delete;
      case ActivityType.roleChanged:
        return Icons.admin_panel_settings_outlined;
      case ActivityType.therapistApproved:
        return Icons.verified;
      case ActivityType.therapistRejected:
        return Icons.cancel_outlined;
      case ActivityType.paymentVerified:
        return Icons.payment;
      case ActivityType.subscriptionAssigned:
        return Icons.card_membership;
      case ActivityType.subscriptionRevoked:
        return Icons.cancel;
      case ActivityType.settingsChanged:
        return Icons.tune_rounded;
      case ActivityType.rbacUpdated:
        return Icons.security_rounded;
      case ActivityType.secretRevealed:
        return Icons.visibility_rounded;
      case ActivityType.apiKeysUpdated:
        return Icons.vpn_key_rounded;
      case ActivityType.campaignCreated:
        return Icons.campaign_rounded;
      case ActivityType.campaignCancelled:
        return Icons.notifications_off_rounded;
      case ActivityType.other:
        return Icons.history_rounded;
    }
  }

  String localizedTimeAgo(bool isAr) {
    final now = DateTime.now();
    final difference = now.difference(timestamp);

    if (isAr) {
      if (difference.inSeconds < 60) return 'الآن';
      if (difference.inMinutes < 60) return 'قبل ${difference.inMinutes} دقيقة';
      if (difference.inHours < 24) return 'قبل ${difference.inHours} ساعة';
      if (difference.inDays < 7) return 'قبل ${difference.inDays} يوم';
      final weeks = (difference.inDays / 7).floor();
      return 'قبل $weeks أسبوع';
    }

    if (difference.inSeconds < 60) {
      return 'just now';
    } else if (difference.inMinutes < 60) {
      return '${difference.inMinutes} ${difference.inMinutes == 1 ? 'min' : 'mins'} ago';
    } else if (difference.inHours < 24) {
      return '${difference.inHours} ${difference.inHours == 1 ? 'hour' : 'hours'} ago';
    } else if (difference.inDays < 7) {
      return '${difference.inDays} ${difference.inDays == 1 ? 'day' : 'days'} ago';
    } else {
      return '${(difference.inDays / 7).floor()} ${(difference.inDays / 7).floor() == 1 ? 'week' : 'weeks'} ago';
    }
  }

  String get timeAgo => localizedTimeAgo(false);
}
