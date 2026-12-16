import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_colors.dart';
import '../../reviews/models/review.dart';
import '../../reviews/repositories/review_repository.dart';

/// Stream of recent therapist reviews for admin moderation.
final adminTherapistReviewsProvider = StreamProvider<List<Review>>((ref) {
  final repo = ref.watch(reviewRepositoryProvider);
  return repo.getRecentReviews(limit: 150);
});

/// Map of therapistId -> therapist display name for readable review moderation rows.
final adminTherapistNamesProvider = FutureProvider<Map<String, String>>((ref) async {
  final snap = await FirebaseFirestore.instance
      .collection('therapists')
      .limit(200)
      .get()
      .timeout(const Duration(seconds: 10));
  final map = <String, String>{};
  for (final doc in snap.docs) {
    final data = doc.data();
    final name = (data['name'] ?? data['full_name'] ?? data['display_name'] ?? '')
        .toString()
        .trim();
    if (name.isNotEmpty) {
      map[doc.id] = name;
    }
  }
  return map;
});

/// Admin moderation tab for therapist reviews and comments (Spec 014 compliant).
///
/// Star ratings are immutable (never deleted). Admins can filter reviews, inspect
/// comments and therapist replies, hide offensive comments with a mandatory
/// logged reason, and restore hidden comments.
class TherapistReviewsModerationTab extends ConsumerStatefulWidget {
  const TherapistReviewsModerationTab({super.key});

  @override
  ConsumerState<TherapistReviewsModerationTab> createState() =>
      _TherapistReviewsModerationTabState();
}

class _TherapistReviewsModerationTabState
    extends ConsumerState<TherapistReviewsModerationTab> {
  String _filter = 'all'; // all | visible | hidden | low_rating
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final reviewsAsync = ref.watch(adminTherapistReviewsProvider);
    final therapistNames =
        ref.watch(adminTherapistNamesProvider).valueOrNull ?? const {};

    return reviewsAsync.when(
      loading: () => const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      ),
      error: (err, _) => Center(
        child: Text(
          'تعذر تحميل تقييمات الأخصائيين: $err',
          style: const TextStyle(color: AppColors.statusDanger),
        ),
      ),
      data: (reviews) {
        final totalCount = reviews.length;
        final hiddenCount = reviews.where((r) => r.commentHidden).length;
        final lowRatingCount = reviews.where((r) => r.rating <= 3.0).length;
        final avgRating = totalCount == 0
            ? 0.0
            : reviews.fold<double>(0.0, (a, r) => a + r.rating) / totalCount;

        final filtered = reviews.where((r) {
          switch (_filter) {
            case 'visible':
              if (r.commentHidden || !r.hasComment) return false;
              break;
            case 'hidden':
              if (!r.commentHidden) return false;
              break;
            case 'low_rating':
              if (r.rating > 3.0) return false;
              break;
          }
          if (_search.trim().isNotEmpty) {
            final q = _search.trim().toLowerCase();
            final tName = (therapistNames[r.therapistId] ?? r.therapistId)
                .toLowerCase();
            final comment = (r.comment ?? '').toLowerCase();
            final author = (r.authorDisplayName ?? '').toLowerCase();
            if (!tName.contains(q) &&
                !comment.contains(q) &&
                !author.contains(q)) {
              return false;
            }
          }
          return true;
        }).toList();

        return Column(
          children: [
            // Summary bar + filters
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      _StatPill(
                        label: 'إجمالي التقييمات',
                        value: '$totalCount',
                        color: AppColors.primary,
                      ),
                      _StatPill(
                        label: 'متوسط التقييم',
                        value: '${avgRating.toStringAsFixed(2)} ★',
                        color: Colors.amber.shade700,
                      ),
                      _StatPill(
                        label: 'تعليقات مخفية',
                        value: '$hiddenCount',
                        color: AppColors.statusWarning,
                      ),
                      _StatPill(
                        label: 'تقييم منخفض (≤٣)',
                        value: '$lowRatingCount',
                        color: AppColors.statusDanger,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          decoration: InputDecoration(
                            hintText: 'ابحث باسم الأخصائي أو نص التعليق...',
                            prefixIcon: const Icon(Icons.search_rounded),
                            isDense: true,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          onChanged: (v) => setState(() => _search = v),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Wrap(
                        spacing: 6,
                        children: [
                          ChoiceChip(
                            label: const Text('الكل'),
                            selected: _filter == 'all',
                            onSelected: (_) => setState(() => _filter = 'all'),
                          ),
                          ChoiceChip(
                            label: const Text('ظاهرة'),
                            selected: _filter == 'visible',
                            onSelected: (_) =>
                                setState(() => _filter = 'visible'),
                          ),
                          ChoiceChip(
                            label: const Text('مخفية'),
                            selected: _filter == 'hidden',
                            onSelected: (_) =>
                                setState(() => _filter = 'hidden'),
                          ),
                          ChoiceChip(
                            label: const Text('تقييم ≤ ٣'),
                            selected: _filter == 'low_rating',
                            onSelected: (_) =>
                                setState(() => _filter = 'low_rating'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Reviews list
            Expanded(
              child: filtered.isEmpty
                  ? Center(
                      child: Text(
                        'لا توجد تقييمات أخصائيين مطابقة للفلتر الحالي',
                        style: TextStyle(
                          color: isDark
                              ? AppColors.adminTextSecondary
                              : AppColors.textSecondary,
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                      itemCount: filtered.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final review = filtered[index];
                        final therapistName =
                            therapistNames[review.therapistId] ??
                                'أخصائي (${review.therapistId.substring(0, review.therapistId.length > 6 ? 6 : review.therapistId.length)})';
                        return _ReviewModerationCard(
                          review: review,
                          therapistName: therapistName,
                          isDark: isDark,
                          onHideComment: () => _hideComment(context, review),
                          onRestoreComment: () =>
                              _restoreComment(context, review),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _hideComment(BuildContext context, Review review) async {
    final reasonCtrl = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('إخفاء تعليق التقييم'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'سيتم إخفاء نص التعليق عن الظهور العام مع الاحتفاظ بدرجة التقييم (النجوم) حفاظاً على مصداقية المنصة. يرجى ذكر سبب الإخفاء للتوثيق:',
              style: TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: reasonCtrl,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'سبب الإخفاء (مطلوب)',
                hintText: 'مثال: لغة غير لائقة / معلومات شخصية / محتوى مخالف',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.statusWarning,
            ),
            onPressed: () {
              final text = reasonCtrl.text.trim();
              if (text.isEmpty) return;
              Navigator.pop(ctx, text);
            },
            child: const Text('تأكيد الإخفاء'),
          ),
        ],
      ),
    );
    reasonCtrl.dispose();

    if (reason == null || reason.isEmpty) return;
    final adminId = FirebaseAuth.instance.currentUser?.uid ?? 'admin';
    try {
      await ref.read(reviewRepositoryProvider).hideReviewComment(
            reviewId: review.id,
            adminId: adminId,
            reason: reason,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم إخفاء التعليق وتوثيق السبب')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر إخفاء التعليق: $e')),
        );
      }
    }
  }

  Future<void> _restoreComment(BuildContext context, Review review) async {
    final adminId = FirebaseAuth.instance.currentUser?.uid ?? 'admin';
    try {
      await ref.read(reviewRepositoryProvider).restoreReviewComment(
            reviewId: review.id,
            adminId: adminId,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تمت استعادة التعليق للظهور العام')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر استعادة التعليق: $e')),
        );
      }
    }
  }
}

class _ReviewModerationCard extends StatelessWidget {
  final Review review;
  final String therapistName;
  final bool isDark;
  final VoidCallback onHideComment;
  final VoidCallback onRestoreComment;

  const _ReviewModerationCard({
    required this.review,
    required this.therapistName,
    required this.isDark,
    required this.onHideComment,
    required this.onRestoreComment,
  });

  @override
  Widget build(BuildContext context) {
    final dateText = DateFormat('yyyy-MM-dd HH:mm').format(review.createdAt);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.adminGlass : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: review.commentHidden
              ? AppColors.statusWarning.withValues(alpha: 0.6)
              : (isDark ? AppColors.adminBorder : AppColors.borderLight),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // Star badge
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: (review.rating <= 3.0
                          ? AppColors.statusDanger
                          : Colors.amber)
                      .withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.star_rounded,
                      size: 16,
                      color: review.rating <= 3.0
                          ? AppColors.statusDanger
                          : Colors.amber.shade700,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      review.rating.toStringAsFixed(1),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'الأخصائي: $therapistName',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: isDark ? Colors.white : AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      'المراجع: ${review.visibleAuthorLabel(isArabic: true)} • $dateText',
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
              if (review.commentHidden)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.statusWarning.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'التعليق مخفي',
                    style: TextStyle(
                      color: AppColors.statusWarning,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (review.hasComment)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.04)
                    : Colors.grey.shade50,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                review.comment!,
                style: TextStyle(
                  color: isDark ? Colors.white70 : AppColors.textPrimary,
                  decoration: review.commentHidden
                      ? TextDecoration.lineThrough
                      : TextDecoration.none,
                ),
              ),
            )
          else
            Text(
              'تقييم بالنجوم فقط بدون تعليق نصي.',
              style: TextStyle(
                fontSize: 12,
                fontStyle: FontStyle.italic,
                color: isDark
                    ? AppColors.adminTextSecondary
                    : AppColors.textSecondary,
              ),
            ),
          if (review.commentHidden && (review.hiddenReason ?? '').isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'سبب الإخفاء: ${review.hiddenReason}',
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.statusWarning,
              ),
            ),
          ],
          if (review.hasTherapistReply) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                'رد الأخصائي: ${review.therapistReply}',
                style: const TextStyle(fontSize: 12),
              ),
            ),
          ],
          if (review.hasComment) ...[
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (!review.commentHidden)
                  OutlinedButton.icon(
                    onPressed: onHideComment,
                    icon: const Icon(Icons.visibility_off_outlined, size: 16),
                    label: const Text('إخفاء التعليق'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.statusWarning,
                    ),
                  )
                else
                  FilledButton.icon(
                    onPressed: onRestoreComment,
                    icon: const Icon(Icons.restore_rounded, size: 16),
                    label: const Text('استعادة التعليق'),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.statusSuccess,
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _StatPill({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$label: ',
            style: const TextStyle(fontSize: 12),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
