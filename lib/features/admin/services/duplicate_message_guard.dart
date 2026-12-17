import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';

/// Result of checking whether a nearly identical message/notification was
/// recently sent to the same user.
class DuplicateMessageCheckResult {
  final bool isDuplicate;
  final DateTime? lastSentAt;
  final String? matchedText;
  final int matchCount;

  const DuplicateMessageCheckResult({
    required this.isDuplicate,
    this.lastSentAt,
    this.matchedText,
    this.matchCount = 0,
  });

  static const none = DuplicateMessageCheckResult(isDuplicate: false);
}

/// Prevents sending the exact same message or notification repeatedly to the
/// same user by checking recent history before dispatch.
class DuplicateMessageGuard {
  /// Normalizes Arabic/Latin text (whitespace, punctuation, common Alef/Taa forms)
  /// so minor formatting differences still trigger the duplicate warning.
  static String normalizeMessage(String input) {
    var s = input.trim().toLowerCase();
    s = s
        .replaceAll(RegExp(r'[أإآ]'), 'ا')
        .replaceAll('ة', 'ه')
        .replaceAll('ى', 'ي')
        .replaceAll(RegExp(r'[\u064B-\u065F\u0670]'), '') // Arabic diacritics
        .replaceAll(RegExp(r'\s+'), ' ');
    return s;
  }

  /// Pure duplicate matcher over a list of recent messages (unit-testable).
  static DuplicateMessageCheckResult detectInHistory({
    required String candidateText,
    required List<({String text, DateTime sentAt})> recentMessages,
    Duration window = const Duration(hours: 24),
    DateTime? now,
  }) {
    final normalizedCandidate = normalizeMessage(candidateText);
    if (normalizedCandidate.isEmpty) return DuplicateMessageCheckResult.none;

    final refNow = now ?? DateTime.now();
    DateTime? latestMatch;
    String? matchedRaw;
    var count = 0;

    for (final msg in recentMessages) {
      if (refNow.difference(msg.sentAt) > window) continue;
      if (normalizeMessage(msg.text) == normalizedCandidate) {
        count++;
        if (latestMatch == null || msg.sentAt.isAfter(latestMatch)) {
          latestMatch = msg.sentAt;
          matchedRaw = msg.text;
        }
      }
    }

    if (count == 0) return DuplicateMessageCheckResult.none;
    return DuplicateMessageCheckResult(
      isDuplicate: true,
      lastSentAt: latestMatch,
      matchedText: matchedRaw,
      matchCount: count,
    );
  }

  /// Checks Firestore `notifications` and `support_chats/{userId}/messages` for
  /// recent identical messages sent to [userId].
  static Future<DuplicateMessageCheckResult> checkForUser({
    required FirebaseFirestore firestore,
    required String userId,
    required String messageText,
    Duration window = const Duration(days: 7),
  }) async {
    if (userId.trim().isEmpty || messageText.trim().isEmpty) {
      return DuplicateMessageCheckResult.none;
    }

    final history = <({String text, DateTime sentAt})>[];
    final cutoff = DateTime.now().subtract(window);

    try {
      QuerySnapshot<Map<String, dynamic>> notifSnap;
      try {
        notifSnap = await firestore
            .collection('notifications')
            .where('user_id', isEqualTo: userId)
            .orderBy('created_at', descending: true)
            .limit(30)
            .get()
            .timeout(const Duration(seconds: 6));
      } catch (_) {
        // Fallback when composite index (user_id + created_at) is not present.
        notifSnap = await firestore
            .collection('notifications')
            .where('user_id', isEqualTo: userId)
            .limit(50)
            .get()
            .timeout(const Duration(seconds: 6));
      }
      for (final doc in notifSnap.docs) {
        final data = doc.data();
        final ts = data['created_at'] ?? data['timestamp'];
        final sentAt = ts is Timestamp ? ts.toDate() : DateTime.now();
        if (sentAt.isBefore(cutoff)) continue;
        final combined =
            '${data['title'] ?? ''} ${data['body'] ?? ''}'.trim();
        if (combined.isNotEmpty) {
          history.add((text: combined, sentAt: sentAt));
        }
        final bodyOnly = (data['body'] ?? '').toString().trim();
        if (bodyOnly.isNotEmpty) {
          history.add((text: bodyOnly, sentAt: sentAt));
        }
      }
    } catch (_) {
      // Non-fatal.
    }

    try {
      QuerySnapshot<Map<String, dynamic>> chatSnap;
      try {
        // AdminChatService writes `timestamp` on support_chats/{uid}/messages.
        chatSnap = await firestore
            .collection('support_chats')
            .doc(userId)
            .collection('messages')
            .orderBy('timestamp', descending: true)
            .limit(30)
            .get()
            .timeout(const Duration(seconds: 6));
      } catch (_) {
        chatSnap = await firestore
            .collection('support_chats')
            .doc(userId)
            .collection('messages')
            .limit(30)
            .get()
            .timeout(const Duration(seconds: 6));
      }
      for (final doc in chatSnap.docs) {
        final data = doc.data();
        // Only treat outbound admin/system messages as duplicates.
        final senderRole = (data['sender_role'] ?? '').toString().toLowerCase();
        final isAdminMsg =
            data['is_admin'] == true ||
            senderRole == 'admin' ||
            senderRole == 'system' ||
            (data['sender_id'] == 'admin') ||
            (data['is_admin'] == null && senderRole.isEmpty);
        if (!isAdminMsg) continue;

        final ts = data['timestamp'] ?? data['created_at'];
        final sentAt = ts is Timestamp ? ts.toDate() : DateTime.now();
        if (sentAt.isBefore(cutoff)) continue;
        final text = (data['content'] ?? data['text'] ?? '').toString().trim();
        if (text.isNotEmpty) {
          history.add((text: text, sentAt: sentAt));
        }
      }
    } catch (_) {
      // Non-fatal.
    }

    return detectInHistory(
      candidateText: messageText,
      recentMessages: history,
      window: window,
    );
  }

  /// Checks recent broadcast campaigns (`notification_campaigns`) to prevent
  /// accidentally dispatching the exact same broadcast twice in a row.
  static Future<DuplicateMessageCheckResult> checkBroadcast({
    required FirebaseFirestore firestore,
    required String title,
    required String body,
    String? audienceKey,
    Duration window = const Duration(days: 7),
  }) async {
    final candidate = '$title $body'.trim();
    if (candidate.isEmpty) return DuplicateMessageCheckResult.none;

    final history = <({String text, DateTime sentAt})>[];
    final cutoff = DateTime.now().subtract(window);

    try {
      final snap = await firestore
          .collection('notification_campaigns')
          .orderBy('created_at', descending: true)
          .limit(30)
          .get()
          .timeout(const Duration(seconds: 6));
      for (final doc in snap.docs) {
        final data = doc.data();
        final status = (data['status'] ?? '').toString().toLowerCase();
        if (status == 'cancelled' || status == 'failed') continue;
        if (audienceKey != null && audienceKey.isNotEmpty) {
          final existingAudience = (data['audience_type'] ?? data['target_group'] ?? '')
              .toString();
          if (existingAudience.isNotEmpty && existingAudience != audienceKey) {
            continue;
          }
        }
        final ts = data['sent_at'] ?? data['created_at'];
        final sentAt = ts is Timestamp ? ts.toDate() : DateTime.now();
        if (sentAt.isBefore(cutoff)) continue;
        final combined =
            '${data['title'] ?? ''} ${data['body'] ?? ''}'.trim();
        if (combined.isNotEmpty) {
          history.add((text: combined, sentAt: sentAt));
        }
      }
    } catch (_) {
      // Non-fatal.
    }

    return detectInHistory(
      candidateText: candidate,
      recentMessages: history,
      window: window,
    );
  }

  /// Displays a clear Arabic warning confirmation dialog before sending a
  /// duplicate message or broadcast. Returns `true` if admin overrides.
  static Future<bool> confirmDuplicateSend(
    BuildContext context, {
    required DuplicateMessageCheckResult result,
    String? recipientLabel,
  }) async {
    if (!result.isDuplicate) return true;
    String agoLabel = '';
    if (result.lastSentAt != null) {
      final diff = DateTime.now().difference(result.lastSentAt!);
      if (diff.inMinutes < 60) {
        agoLabel = ' (آخر إرسال قبل ${diff.inMinutes} دقيقة)';
      } else if (diff.inHours < 24) {
        agoLabel = ' (آخر إرسال قبل ${diff.inHours} ساعة)';
      } else {
        agoLabel = ' (آخر إرسال قبل ${diff.inDays} يوم)';
      }
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(
          Icons.warning_amber_rounded,
          color: AppColors.statusWarning,
          size: 36,
        ),
        title: const Text('تنبيه تكرار الرسالة'),
        content: Text(
          'تم إرسال رسالة مطابقة${recipientLabel != null ? ' ($recipientLabel)' : ' لنفس المستلم'} مسبقاً ${result.matchCount} مرة خلال الفترة الأخيرة$agoLabel.\n\nهل تريد المتابعة وإرسالها مرة أخرى؟',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء الإرسال'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.statusWarning,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('إرسال على أي حال'),
          ),
        ],
      ),
    );
    return confirmed == true;
  }
}
