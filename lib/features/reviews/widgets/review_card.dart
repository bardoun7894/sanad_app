import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/l10n/language_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../auth/providers/auth_provider.dart';
import '../models/review.dart';
import 'rating_stars.dart';

/// Card displaying a single verified post-session review (Spec 014):
/// - Displays first name only OR «اسم مخفي» / "Anonymous" based on user choice.
/// - Displays verified session badge & star rating (stars are never hidden).
/// - Displays public comment unless admin hid it for policy violation
///   (shows neutral placeholder to users, full text + reason to admins).
/// - Displays optional therapist public reply when present.
class ReviewCard extends ConsumerWidget {
  final Review review;
  final String? userName;
  final String? userPhotoUrl;
  final bool showTherapistName;
  final String? therapistName;
  final VoidCallback? onTap;

  const ReviewCard({
    super.key,
    required this.review,
    this.userName,
    this.userPhotoUrl,
    this.showTherapistName = false,
    this.therapistName,
    this.onTap,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isAr = ref.watch(languageProvider).language == AppLanguage.arabic;
    final isAdmin = ref.watch(authProvider).isAdmin;
    DateFormat dateFormat;
    try {
      dateFormat = DateFormat.yMMMd(isAr ? 'ar' : 'en');
    } catch (_) {
      dateFormat = DateFormat.yMMMd();
    }

    final authorLabel = userName != null && !review.isAnonymous
        ? (Review.extractFirstName(userName) ??
              review.visibleAuthorLabel(isArabic: isAr))
        : review.visibleAuthorLabel(isArabic: isAr);

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 0),
      elevation: 0,
      color: isDark ? const Color(0xFF172630) : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: isDark ? const Color(0xFF28434A) : const Color(0xFFE2E8F0),
          width: 1,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header row: avatar, author name (first name or hidden), date, stars
              Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: AppColors.primary.withValues(alpha: 0.12),
                    backgroundImage:
                        !review.isAnonymous && userPhotoUrl != null
                        ? NetworkImage(userPhotoUrl!)
                        : null,
                    child: review.isAnonymous || userPhotoUrl == null
                        ? Icon(
                            review.isAnonymous
                                ? Icons.visibility_off_outlined
                                : Icons.person_outline_rounded,
                            color: AppColors.primary,
                            size: 18,
                          )
                        : null,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                authorLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5,
                                  color: isDark
                                      ? Colors.white
                                      : const Color(0xFF0F172A),
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFF10B981)
                                    .withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                isAr ? 'جلسة موثّقة' : 'Verified',
                                style: const TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF059669),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          dateFormat.format(review.createdAt),
                          style: TextStyle(
                            fontSize: 11.5,
                            color: isDark
                                ? Colors.white60
                                : AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  RatingStars.small(rating: review.rating),
                ],
              ),

              if (showTherapistName && therapistName != null) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(
                      Icons.medical_services_outlined,
                      size: 13,
                      color: isDark ? Colors.white60 : AppColors.textSecondary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      therapistName!,
                      style: TextStyle(
                        fontSize: 12,
                        color: isDark
                            ? Colors.white60
                            : AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ],

              // Public comment or moderated placeholder (stars always remain visible)
              if (review.commentHidden) ...[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.04)
                        : const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isAr
                            ? 'تم إخفاء نص التعليق لمخالفته سياسة المجتمع (التقييم بالنجوم محفوظ).'
                            : 'This comment was hidden for policy reasons (star rating preserved).',
                        style: TextStyle(
                          fontSize: 12,
                          fontStyle: FontStyle.italic,
                          color: isDark
                              ? Colors.white60
                              : const Color(0xFF64748B),
                        ),
                      ),
                      if (isAdmin && review.hasComment) ...[
                        const SizedBox(height: 6),
                        Text(
                          '[Admin view] ${review.comment!}',
                          style: TextStyle(
                            fontSize: 12,
                            color: isDark ? Colors.amber[200] : Colors.brown,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ] else if (review.hasVisiblePublicComment) ...[
                const SizedBox(height: 10),
                Text(
                  review.comment!,
                  style: TextStyle(
                    fontSize: 13.5,
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.9)
                        : const Color(0xFF1E293B),
                    height: 1.5,
                  ),
                ),
              ],

              // Optional therapist public reply
              if (review.hasTherapistReply) ...[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(
                      alpha: isDark ? 0.14 : 0.06,
                    ),
                    borderRadius: BorderRadius.circular(12),
                    border: Border(
                      right: BorderSide(
                        color: AppColors.primary.withValues(alpha: 0.5),
                        width: 3,
                      ),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isAr ? 'رد المختص' : 'Specialist reply',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        review.therapistReply!,
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.45,
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.88)
                              : const Color(0xFF334155),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
