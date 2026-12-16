import 'package:cloud_firestore/cloud_firestore.dart';

enum NotificationType {
  booking,
  message,
  community,
  mood,
  system,
  therapist,
  payment,
  call,
  crisis,
}

class AppNotification {
  final String id;
  final String userId;
  final String title;
  final String body;
  final NotificationType type;
  final DateTime createdAt;
  final bool isRead;
  final Map<String, dynamic>? data;
  final String? actionRoute;
  /// When true, the `onNotificationCreated` Cloud Function dispatches an
  /// FCM push to every device registered for [userId]. Default false so
  /// older write paths (which already push via their own triggers) don't
  /// double-send.
  final bool pushFcm;
  final String? titleEn;
  final String? bodyEn;

  const AppNotification({
    required this.id,
    required this.userId,
    required this.title,
    required this.body,
    required this.type,
    required this.createdAt,
    this.isRead = false,
    this.data,
    this.actionRoute,
    this.pushFcm = false,
    this.titleEn,
    this.bodyEn,
  });

  factory AppNotification.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    final rawType = data['type']?.toString() ?? '';
    return AppNotification(
      id: doc.id,
      userId: data['user_id'] ?? '',
      title: data['title'] ?? '',
      body: data['body'] ?? '',
      type: _parseType(rawType),
      createdAt: (data['created_at'] as Timestamp?)?.toDate() ?? DateTime.now(),
      isRead: data['is_read'] ?? false,
      data: {
        if (data['data'] is Map) ...Map<String, dynamic>.from(data['data'] as Map),
        if (rawType.isNotEmpty) 'type': rawType,
      },
      actionRoute: (data['action_route'] ?? data['route'])?.toString(),
      pushFcm: data['push_fcm'] == true,
      titleEn: data['title_en'] as String?,
      bodyEn: data['body_en'] as String?,
    );
  }

  static NotificationType _parseType(String rawType) {
    if (rawType.startsWith('community_') || rawType == 'official_sanad_post') {
      return NotificationType.community;
    }
    return NotificationType.values.firstWhere(
      (t) => t.name == rawType,
      orElse: () => NotificationType.system,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'user_id': userId,
      'title': title,
      'body': body,
      if (titleEn != null) 'title_en': titleEn,
      if (bodyEn != null) 'body_en': bodyEn,
      'type': type.name,
      'created_at': Timestamp.fromDate(createdAt),
      'is_read': isRead,
      'data': data,
      'action_route': actionRoute,
      if (pushFcm) 'push_fcm': true,
    };
  }

  AppNotification copyWith({
    String? id,
    String? userId,
    String? title,
    String? body,
    NotificationType? type,
    DateTime? createdAt,
    bool? isRead,
    Map<String, dynamic>? data,
    String? actionRoute,
    bool? pushFcm,
    String? titleEn,
    String? bodyEn,
  }) {
    return AppNotification(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      title: title ?? this.title,
      body: body ?? this.body,
      type: type ?? this.type,
      createdAt: createdAt ?? this.createdAt,
      isRead: isRead ?? this.isRead,
      data: data ?? this.data,
      actionRoute: actionRoute ?? this.actionRoute,
      pushFcm: pushFcm ?? this.pushFcm,
      titleEn: titleEn ?? this.titleEn,
      bodyEn: bodyEn ?? this.bodyEn,
    );
  }

  String get resolvedRoute {
    if (actionRoute != null && actionRoute!.isNotEmpty) {
      return actionRoute!;
    }
    if (data != null) {
      final rawRoute = (data!['action_route'] ?? data!['route'])?.toString();
      if (rawRoute != null && rawRoute.isNotEmpty) {
        return rawRoute;
      }
      final rawType = data!['type']?.toString() ?? '';
      if (rawType == 'rate_session') {
        final bookingId =
            (data!['bookingId'] ?? data!['booking_id'])?.toString();
        if (bookingId != null && bookingId.isNotEmpty) {
          return '/leave-review?bookingId=$bookingId';
        }
        return '/bookings';
      }
      if (rawType == 'monthly_badge') return '/badges';
      if (rawType == 'challenge_ready') return '/';
      if (rawType == 'challenge_reward' || rawType == 'wallet_reward') {
        return '/wallet';
      }
      if (rawType.startsWith('community_') || rawType == 'official_sanad_post') {
        final postId = (data!['post_id'] ?? data!['postId'])?.toString();
        final isOfficial =
            rawType == 'official_sanad_post' ||
            rawType == 'community_official_post';
        if (postId != null && postId.isNotEmpty) {
          return '/community?postId=$postId${isOfficial ? '&tab=official' : ''}';
        }
        return isOfficial ? '/community?tab=official' : '/community';
      }
    }
    switch (type) {
      case NotificationType.booking:
        return '/bookings';
      case NotificationType.message:
        final chatId = data?['chat_id'] ?? data?['chatId'];
        return chatId != null ? '/chat/therapist/$chatId' : '/chat/support';
      case NotificationType.community:
        final postId = data?['post_id'] ?? data?['postId'];
        return postId != null && postId.toString().isNotEmpty
            ? '/community?postId=$postId'
            : '/community';
      case NotificationType.mood:
        return '/mood-tracker';
      case NotificationType.therapist:
        return '/therapists';
      case NotificationType.payment:
        final bookingId = data?['booking_id'] ?? data?['bookingId'];
        return bookingId != null ? '/bookings' : '/subscription';
      case NotificationType.call:
        final chatId = data?['chat_id'] ?? data?['chatId'];
        return chatId != null ? '/chat/therapist/$chatId' : '/call-history';
      case NotificationType.crisis:
        return '/admin/crisis-alerts';
      case NotificationType.system:
        return '/notifications';
    }
  }

  String get typeIcon {
    switch (type) {
      case NotificationType.booking:
        return '📅';
      case NotificationType.message:
        return '💬';
      case NotificationType.community:
        return '👥';
      case NotificationType.mood:
        return '😊';
      case NotificationType.therapist:
        return '👨‍⚕️';
      case NotificationType.payment:
        return '💳';
      case NotificationType.system:
        return '🔔';
      case NotificationType.call:
        return '📞';
      case NotificationType.crisis:
        return '🚨';
    }
  }

  String displayTitle(String languageCode) {
    if (languageCode == 'en' && titleEn != null && titleEn!.isNotEmpty) {
      return titleEn!;
    }
    return title;
  }

  String? get linkUrl {
    final raw = data?['link_url']?.toString().trim();
    if (raw != null && raw.isNotEmpty) return raw;
    return null;
  }

  String get linkLabel {
    final raw = data?['link_label']?.toString().trim();
    if (raw != null && raw.isNotEmpty) return raw;
    return 'اضغط هنا';
  }

  String displayBody(String languageCode) {
    if (languageCode == 'en') {
      if (bodyEn != null && bodyEn!.isNotEmpty) return bodyEn!;
      return body;
    }
    final trimmed = body.trim().toLowerCase();
    if (trimmed == 'payment was rejected' ||
        trimmed.startsWith('payment was rejected')) {
      return 'تم رفض عملية الدفع';
    }
    return body;
  }
}
