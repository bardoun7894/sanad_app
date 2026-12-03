import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/coaching_wording.dart';
import '../../../core/l10n/language_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../therapist_chat/providers/therapist_chat_access_provider.dart';

/// Direct one-tap shortcut to chat with the user's assigned specialist.
class HomeAssignedTherapistCta extends ConsumerWidget {
  final String therapistId;
  final String cachedName;
  final String userId;
  final bool isDark;

  const HomeAssignedTherapistCta({
    super.key,
    required this.therapistId,
    required this.cachedName,
    required this.userId,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = ref.watch(languageProvider).language == AppLanguage.arabic;
    final chatAccess = ref
            .watch(therapistChatAccessProvider(therapistId))
            .valueOrNull ??
        TherapistChatAccess.full;

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('bookings')
          .where('client_id', isEqualTo: userId)
          .snapshots(),
      builder: (context, paidSnap) {
        if (!paidSnap.hasData) return const SizedBox.shrink();

        final now = DateTime.now();
        DateTime? nextSession;
        for (final doc in paidSnap.data!.docs) {
          final data = doc.data();
          if (data['therapist_id'] != therapistId) continue;
          if (data['payment_status'] != 'paid') continue;
          final ts = data['scheduled_time'];
          if (ts is Timestamp) {
            final dt = ts.toDate();
            if (dt.isAfter(now)) {
              if (nextSession == null || dt.isBefore(nextSession)) {
                nextSession = dt;
              }
            }
          }
        }

        if (chatAccess == TherapistChatAccess.none) {
          return const SizedBox.shrink();
        }

        return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance
              .collection('therapists')
              .doc(therapistId)
              .snapshots(),
          builder: (context, snap) {
            String name = cachedName;
            String photo = '';
            if (snap.hasData && snap.data!.exists) {
              final d = snap.data!.data() ?? const {};
              final live =
                  (d['name'] ?? d['display_name'] ?? d['full_name'] ?? '')
                      .toString();
              if (live.isNotEmpty) name = live;
              photo = (d['photo_url'] ?? d['avatar_url'] ?? '').toString();
            }
            if (name.isEmpty) {
              name = isArabic
                  ? 'أخصائيك النفسي'
                  : CoachingWording.any('Your therapist');
            }

            final subtitle = nextSession != null
                ? _formatNextSession(nextSession, isArabic: isArabic)
                : (isArabic ? 'اضغط لمتابعة المحادثة' : 'Tap to continue chat');

            return Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () {
                  if (chatAccess == TherapistChatAccess.none) {
                    final s = ref.read(stringsProvider);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(s.chatLockedPayPrompt)),
                    );
                    return;
                  }
                  context.push('/chat/therapist/${therapistId}_$userId');
                },
                child: Ink(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: AlignmentDirectional.topStart,
                      end: AlignmentDirectional.bottomEnd,
                      colors: isDark
                          ? const [Color(0xFF172C38), Color(0xFF101F29)]
                          : const [Color(0xFFFFFFFF), Color(0xFFEEF8FA)],
                    ),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: AppColors.primary.withValues(
                        alpha: isDark ? 0.34 : 0.22,
                      ),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF0C5A67).withValues(
                          alpha: isDark ? 0.28 : 0.07,
                        ),
                        blurRadius: 14,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: isDark
                                ? const [Color(0xFF203B4A), Color(0xFF132631)]
                                : const [Color(0xFFE3F3F6), Color(0xFFCDE9EE)],
                          ),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppColors.primary.withValues(alpha: 0.25),
                          ),
                        ),
                        child: ClipOval(
                          child: photo.isNotEmpty
                              ? Image.network(
                                  photo,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => _initials(name),
                                )
                              : _initials(name),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              style: AppTypography.labelLarge.copyWith(
                                fontWeight: FontWeight.w800,
                                color: isDark
                                    ? Colors.white
                                    : const Color(0xFF0C222D),
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              subtitle,
                              style: AppTypography.bodySmall.copyWith(
                                color: isDark
                                    ? const Color(0xFFA6BCC8)
                                    : const Color(0xFF4B6472),
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        width: 38,
                        height: 38,
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            colors: [Color(0xFF1594AC), Color(0xFF0E768A)],
                          ),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.chat_bubble_rounded,
                          color: Colors.white,
                          size: 18,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _initials(String name) => Center(
        child: Text(
          name.characters.isNotEmpty ? name.characters.first.toUpperCase() : '?',
          style: const TextStyle(
            color: AppColors.primary,
            fontWeight: FontWeight.w800,
          ),
        ),
      );

  static String _formatNextSession(DateTime dt, {required bool isArabic}) {
    final diff = dt.difference(DateTime.now());
    if (diff.inDays >= 1) {
      return isArabic
          ? 'الجلسة القادمة خلال ${diff.inDays} يوم'
          : 'Next session in ${diff.inDays}d';
    }
    if (diff.inHours >= 1) {
      return isArabic
          ? 'الجلسة القادمة خلال ${diff.inHours} ساعة'
          : 'Next session in ${diff.inHours}h';
    }
    if (diff.inMinutes >= 1) {
      return isArabic
          ? 'تبدأ خلال ${diff.inMinutes} دقيقة'
          : 'Starting in ${diff.inMinutes}m';
    }
    return isArabic ? 'تبدأ قريباً' : 'Starting soon';
  }
}
