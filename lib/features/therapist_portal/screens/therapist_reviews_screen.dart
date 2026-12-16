import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/language_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../auth/providers/auth_provider.dart';
import '../../reviews/models/review.dart';
import '../../reviews/providers/review_provider.dart';
import '../../reviews/repositories/review_repository.dart';
import '../../reviews/widgets/rating_stars.dart';
import '../../reviews/widgets/review_card.dart';
import '../providers/therapist_dashboard_provider.dart';

/// Therapist Portal screen showing verified post-session reviews for the
/// signed-in specialist/coach and letting them publish a respectful public reply
/// (Spec 014). Never allows altering or deleting star ratings.
class TherapistReviewsScreen extends ConsumerWidget {
  const TherapistReviewsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isAr = ref.watch(languageProvider).language == AppLanguage.arabic;
    final dashboardState = ref.watch(therapistDashboardProvider);
    final authUid = ref.watch(authProvider).user?.uid ?? '';
    final therapistId = dashboardState.profile?.id.isNotEmpty == true
        ? dashboardState.profile!.id
        : authUid;

    final reviewsAsync = ref.watch(therapistReviewsProvider(therapistId));

    return Scaffold(
      backgroundColor:
          isDark ? AppColors.backgroundDark : AppColors.backgroundLight,
      appBar: AppBar(
        title: Text(isAr ? 'التقييمات والمراجعات' : 'Ratings & Reviews'),
        elevation: 0,
        backgroundColor: Colors.transparent,
      ),
      body: therapistId.isEmpty
          ? Center(
              child: Text(
                isAr ? 'تعذر تحميل حساب المعالج' : 'Could not load specialist account',
              ),
            )
          : reviewsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    isAr
                        ? 'تعذر تحميل التقييمات: $err'
                        : 'Could not load reviews: $err',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
              data: (reviews) => _buildContent(
                context,
                ref,
                reviews: reviews,
                isAr: isAr,
                isDark: isDark,
              ),
            ),
    );
  }

  Widget _buildContent(
    BuildContext context,
    WidgetRef ref, {
    required List<Review> reviews,
    required bool isAr,
    required bool isDark,
  }) {
    final count = reviews.length;
    final hasEnough = count >= kMinReviewsForPublicRating;
    final avg = count == 0
        ? 0.0
        : reviews.fold<double>(0, (sum, r) => sum + r.rating) / count;

    final dist = <int, int>{5: 0, 4: 0, 3: 0, 2: 0, 1: 0};
    for (final r in reviews) {
      dist[r.starCount] = (dist[r.starCount] ?? 0) + 1;
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      children: [
        // Rating Summary Card (honoring 5-review minimum transparency rule)
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF172630) : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isDark ? const Color(0xFF28434A) : const Color(0xFFE2E8F0),
            ),
          ),
          child: hasEnough
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              avg.toStringAsFixed(1),
                              style: TextStyle(
                                fontSize: 34,
                                fontWeight: FontWeight.w900,
                                color: isDark
                                    ? Colors.white
                                    : const Color(0xFF0F172A),
                              ),
                            ),
                            RatingStars(rating: avg, size: 18),
                            const SizedBox(height: 4),
                            Text(
                              isAr
                                  ? 'من $count تقييم موثّق'
                                  : 'From $count verified reviews',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: isDark
                                    ? Colors.white70
                                    : AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(width: 20),
                        Expanded(
                          child: Column(
                            children: [5, 4, 3, 2, 1].map((star) {
                              final c = dist[star] ?? 0;
                              final pct = count == 0 ? 0.0 : c / count;
                              return Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 2,
                                ),
                                child: Row(
                                  children: [
                                    Text(
                                      '$star',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(99),
                                        child: LinearProgressIndicator(
                                          value: pct,
                                          minHeight: 7,
                                          backgroundColor: isDark
                                              ? const Color(0xFF283845)
                                              : const Color(0xFFE2E8F0),
                                          valueColor:
                                              const AlwaysStoppedAnimation(
                                                Color(0xFFF59E0B),
                                              ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    SizedBox(
                                      width: 22,
                                      child: Text(
                                        '$c',
                                        textAlign: TextAlign.end,
                                        style: const TextStyle(fontSize: 11.5),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ],
                    ),
                  ],
                )
              : Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: const Color(0xFF0EA5A4).withValues(alpha: 0.14),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.verified_outlined,
                        color: Color(0xFF0EA5A4),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isAr ? 'جديد في سند' : 'New on Sanad',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                              color: isDark
                                  ? Colors.white
                                  : const Color(0xFF0F172A),
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            isAr
                                ? 'يظهر متوسط النجوم للعامة بعد إكمال $kMinReviewsForPublicRating تقييمات موثّقة ($count / $kMinReviewsForPublicRating حتى الآن).'
                                : 'Your public star average appears once you reach $kMinReviewsForPublicRating verified reviews ($count / $kMinReviewsForPublicRating so far).',
                            style: TextStyle(
                              fontSize: 12.5,
                              height: 1.4,
                              color: isDark
                                  ? Colors.white70
                                  : AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
        ),

        const SizedBox(height: 18),

        if (reviews.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 48),
            child: Column(
              children: [
                Icon(
                  Icons.rate_review_outlined,
                  size: 48,
                  color: isDark ? Colors.white38 : Colors.grey[400],
                ),
                const SizedBox(height: 12),
                Text(
                  isAr
                      ? 'لا توجد تقييمات بعد — ستظهر هنا بعد اكتمال الجلسات.'
                      : 'No reviews yet — verified ratings will appear after completed sessions.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: isDark ? Colors.white60 : AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          )
        else
          ...reviews.map((review) {
            final hasReply =
                review.therapistReply != null &&
                review.therapistReply!.trim().isNotEmpty;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ReviewCard(review: review),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: TextButton.icon(
                    key: ValueKey('therapist_reply_btn_${review.id}'),
                    onPressed: () => _openReplyDialog(
                      context,
                      ref,
                      review: review,
                      isAr: isAr,
                    ),
                    icon: Icon(
                      hasReply ? Icons.edit_outlined : Icons.reply_rounded,
                      size: 17,
                    ),
                    label: Text(
                      hasReply
                          ? (isAr ? 'تعديل الرد' : 'Edit reply')
                          : (isAr ? 'الرد على التقييم' : 'Reply to review'),
                    ),
                  ),
                ),
                const SizedBox(height: 4),
              ],
            );
          }),
      ],
    );
  }

  Future<void> _openReplyDialog(
    BuildContext context,
    WidgetRef ref, {
    required Review review,
    required bool isAr,
  }) async {
    final controller = TextEditingController(text: review.therapistReply ?? '');
    final submitted = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          isAr ? 'الرد العام على التقييم' : 'Public reply to review',
        ),
        content: TextField(
          controller: controller,
          maxLines: 4,
          maxLength: 400,
          decoration: InputDecoration(
            hintText: isAr
                ? 'اكتب رداً مهنياً ومختصراً يحترم خصوصية العميل...'
                : 'Write a brief, respectful reply preserving client privacy...',
            border: const OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(isAr ? 'إلغاء' : 'Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: Text(isAr ? 'نشر الرد' : 'Publish reply'),
          ),
        ],
      ),
    );
    controller.dispose();

    if (submitted == null || submitted.isEmpty) return;

    try {
      await ref.read(reviewRepositoryProvider).replyToReview(
        reviewId: review.id,
        reply: submitted,
      );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAr ? 'تم نشر ردك بنجاح ✅' : 'Your reply was published ✅',
          ),
          backgroundColor: AppColors.success,
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAr ? 'تعذر حفظ الرد: $e' : 'Could not save reply: $e',
          ),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }
}
