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
    Duration window = const Duration(hours: 24),
  }) async {
    if (userId.trim().isEmpty || messageText.trim().isEmpty) {
      return DuplicateMessageCheckResult.none;
    }

    final history = <({String text, DateTime sentAt})>[];
    final cutoff = DateTime.now().subtract(window);

    try {
      final notifSnap = await firestore
          .collection('notifications')
          .where('user_id', isEqualTo: userId)
          .orderBy('created_at', descending: true)
          .limit(30)
          .get()
          .timeout(const Duration(seconds: 6));
      for (final doc in notifSnap.docs) {
        final data = doc.data();
        final ts = data['created_at'];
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
      // Fallback safely if index is missing.
    }

    try {
      final chatSnap = await firestore
          .collection('support_chats')
          .doc(userId)
          .collection('messages')
          .orderBy('created_at', descending: true)
          .limit(20)
          .get()
          .timeout(const Duration(seconds: 6));
      for (final doc in chatSnap.docs) {
        final data = doc.data();
        final ts = data['created_at'] ?? data['timestamp'];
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

  /// Displays a clear Arabic warning confirmation dialog before sending a
  /// duplicate message to the same user. Returns `true` if admin overrides.
  static Future<bool> confirmDuplicateSend(
    BuildContext context, {
    required DuplicateMessageCheckResult result,
    String? recipientLabel,
  }) async {
    if (!result.isDuplicate) return true;
    final hoursAgo = result.lastSentAt == null
        ? ''
        : ' (آخر إرسال قبل ${DateTime.now().difference(result.lastSentAt!).inMinutes < 60 ? '${DateTime.now().difference(result.lastSentAt!).inMinutes} دقيقة' : '${DateTime.now().difference(result.lastSentAt!).inHours} ساعة'})';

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
          'تم إرسال رسالة مطابقة لنفس المستخدم${recipientLabel != null ? ' ($recipientLabel)' : ''} مسبقاً ${result.matchCount} مرة خلال آخر ٢٤ ساعة$hoursAgo.\n\nهل تريد المتابعة وإرسالها مرة أخرى؟',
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
