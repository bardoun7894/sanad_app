import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/language_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/sanad_button.dart';
import '../../auth/providers/auth_provider.dart';
import '../../booking/screens/user_bookings_screen.dart'
    show bookingTherapistProvider;
import '../../profile/providers/profile_provider.dart';
import '../models/review.dart';
import '../providers/review_provider.dart';
import '../widgets/rating_stars.dart';

/// Post-session verified rating screen matching Mohaned's Spec 014 mockup
/// (`10-rate-after-session-app.png`):
/// - 1-tap 1-5 stars
/// - Optional short comment
/// - Radio selector: «إظهار اسمي الأول» vs «إخفاء اسمي»
/// - Submit + Skip + once-per-completed-session verification notice
class LeaveReviewScreen extends ConsumerStatefulWidget {
  final String bookingId;
  final String therapistId;
  final String therapistName;
  final String? therapistPhoto;
  final int? initialRating;

  const LeaveReviewScreen({
    super.key,
    required this.bookingId,
    required this.therapistId,
    required this.therapistName,
    this.therapistPhoto,
    this.initialRating,
  });

  @override
  ConsumerState<LeaveReviewScreen> createState() => _LeaveReviewScreenState();
}

class _LeaveReviewScreenState extends ConsumerState<LeaveReviewScreen> {
  late int _selectedRating = widget.initialRating ?? 0;
  final _commentController = TextEditingController();
  bool _isAnonymous = false;
  bool _hasExistingReview = false;
  bool _loadingBooking = false;

  late String _therapistId = widget.therapistId;
  late String _therapistName = widget.therapistName;
  late String? _therapistPhoto = widget.therapistPhoto;

  @override
  void initState() {
    super.initState();
    _hydrateFromBookingIfNeeded();
    _checkExistingReview();
  }

  Future<void> _hydrateFromBookingIfNeeded() async {
    if (_therapistId.isNotEmpty || widget.bookingId.isEmpty) return;
    setState(() => _loadingBooking = true);
    try {
      final doc = await FirebaseFirestore.instance
          .collection('bookings')
          .doc(widget.bookingId)
          .get();
      final data = doc.data();
      if (data != null && mounted) {
        setState(() {
          _therapistId =
              (data['therapist_id'] ?? data['therapistId'])?.toString() ?? '';
          _therapistName =
              (data['therapist_name'] ?? data['therapistName'])?.toString() ??
              _therapistName;
          _therapistPhoto =
              (data['therapist_photo'] ?? data['therapistPhoto'])?.toString() ??
              _therapistPhoto;
        });
      }
    } catch (_) {
      // Fall back gracefully if offline
    } finally {
      if (mounted) setState(() => _loadingBooking = false);
    }
  }

  Future<void> _checkExistingReview() async {
    final existing = await ref
        .read(reviewProvider.notifier)
        .getBookingReview(widget.bookingId);

    if (existing != null && mounted) {
      setState(() {
        _hasExistingReview = true;
        _selectedRating = existing.starCount;
        _commentController.text = existing.comment ?? '';
        _isAnonymous = existing.isAnonymous;
      });
    }
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _submitReview() async {
    final isAr = ref.read(languageProvider).language == AppLanguage.arabic;

    if (_hasExistingReview) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAr
                ? 'تم تقييم هذه الجلسة مسبقاً — التقييم مرة واحدة لكل جلسة مكتملة'
                : 'This session has already been rated — one review per completed session',
          ),
        ),
      );
      return;
    }

    if (_therapistId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAr
                ? 'تعذر تحميل بيانات الجلسة — يرجى المحاولة من شاشة حجوزاتي'
                : 'Could not load session details — please open from My Bookings',
          ),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    if (_selectedRating == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAr ? 'الرجاء اختيار عدد النجوم أولاً' : 'Please select a star rating',
          ),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    final authState = ref.read(authProvider);
    final userId = authState.user?.uid;
    if (userId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAr ? 'يرجى تسجيل الدخول لإرسال التقييم' : 'Please log in to leave a review',
          ),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    final profileName = ref.read(profileProvider).user?.name;
    final fullName = profileName ?? authState.user?.displayName;
    final firstName = Review.extractFirstName(fullName);

    final success = await ref.read(reviewProvider.notifier).submitReview(
      therapistId: _therapistId,
      userId: userId,
      bookingId: widget.bookingId,
      rating: _selectedRating.toDouble(),
      comment: _commentController.text.trim().isNotEmpty
          ? _commentController.text.trim()
          : null,
      isAnonymous: _isAnonymous,
      authorDisplayName: _isAnonymous ? null : firstName,
    );

    if (success && mounted) {
      ref.invalidate(bookingReviewProvider(widget.bookingId));
      ref.invalidate(reviewedBookingIdsProvider(userId));
      ref.invalidate(bookingTherapistProvider(_therapistId));
      ref.invalidate(therapistReviewsProvider(_therapistId));

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAr ? 'شكراً لتقييمك الصادق 🌿' : 'Thank you for your verified review 🌿',
          ),
          backgroundColor: AppColors.success,
        ),
      );
      context.pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final reviewState = ref.watch(reviewProvider);
    final s = ref.watch(stringsProvider);
    final isAr = ref.watch(languageProvider).language == AppLanguage.arabic;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final authUser = ref.watch(authProvider).user;
    final profileName = ref.watch(profileProvider).user?.name;
    final firstName =
        Review.extractFirstName(profileName ?? authUser?.displayName) ??
        (isAr ? 'اسمي الأول' : 'My first name');

    return Scaffold(
      appBar: AppBar(
        title: Text(isAr ? 'تقييم الجلسة' : s.leaveReview),
        elevation: 0,
        backgroundColor: Colors.transparent,
      ),
      body: _loadingBooking
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(22, 12, 22, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Therapist Portrait + Name
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: AppColors.primary.withValues(alpha: 0.3),
                  width: 2,
                ),
              ),
              child: CircleAvatar(
                radius: 44,
                backgroundColor: AppColors.primary.withValues(alpha: 0.1),
                backgroundImage: _therapistPhoto != null &&
                        _therapistPhoto!.isNotEmpty
                    ? NetworkImage(_therapistPhoto!)
                    : null,
                child: _therapistPhoto == null ||
                        _therapistPhoto!.isEmpty
                    ? const Icon(
                        Icons.person,
                        size: 44,
                        color: AppColors.primary,
                      )
                    : null,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              _therapistName,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              isAr
                  ? 'كيف كانت تجربتك في الجلسة؟'
                  : s.howWasYourSession,
              style: TextStyle(
                fontSize: 15,
                color: isDark ? Colors.white70 : AppColors.textSecondary,
              ),
            ),

            if (_hasExistingReview) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF10B981).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.verified_rounded,
                      color: Color(0xFF059669),
                      size: 18,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      isAr
                          ? 'تم إرسال تقييمك لهذه الجلسة بنجاح'
                          : 'Your verified rating for this session is saved',
                      style: const TextStyle(
                        color: Color(0xFF059669),
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 24),

            // 1-Tap Stars Card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF172630) : Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isDark
                      ? const Color(0xFF28434A)
                      : const Color(0xFFE2E8F0),
                ),
              ),
              child: Column(
                children: [
                  Text(
                    isAr ? 'اضغط لتحديد التقييم' : s.tapToRate,
                    style: TextStyle(
                      fontSize: 13,
                      color: isDark ? Colors.white60 : AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  IgnorePointer(
                    ignoring: _hasExistingReview,
                    child: RatingStars.interactive(
                      rating: _selectedRating.toDouble(),
                      onRatingChanged: (rating) {
                        setState(() => _selectedRating = rating);
                      },
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _getRatingLabel(_selectedRating, s),
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: _selectedRating > 0
                          ? AppColors.primary
                          : Colors.grey,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // Optional comment input
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                isAr ? 'تعليقك (اختياري)' : s.additionalComments,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: isDark ? Colors.white : AppColors.textPrimary,
                ),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              key: const ValueKey('review_comment_field'),
              controller: _commentController,
              enabled: !_hasExistingReview,
              maxLines: 4,
              maxLength: 500,
              decoration: InputDecoration(
                hintText: isAr
                    ? 'اكتب رأيك باختصار لمساعدة غيرك في الاختيار...'
                    : s.shareYourExperience,
                hintStyle: TextStyle(
                  color: isDark ? Colors.white54 : Colors.grey,
                ),
                filled: true,
                fillColor: isDark
                    ? AppColors.surfaceDark
                    : AppColors.surfaceLight,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(
                    color: isDark
                        ? AppColors.borderDark
                        : AppColors.borderLight,
                  ),
                ),
              ),
            ),

            const SizedBox(height: 12),

            // Privacy choice: Show first name vs Hide my name (Spec 014)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF172630) : const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isDark
                      ? const Color(0xFF28434A)
                      : const Color(0xFFE2E8F0),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isAr ? 'كيف يظهر اسمك مع التقييم؟' : 'How should your name appear?',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5,
                      color: isDark ? Colors.white : const Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(height: 8),
                  RadioGroup<bool>(
                    groupValue: _isAnonymous,
                    onChanged: _hasExistingReview
                        ? (_) {}
                        : (val) {
                            if (val != null) {
                              setState(() => _isAnonymous = val);
                            }
                          },
                    child: Column(
                      children: [
                        RadioListTile<bool>(
                          key: const ValueKey('review_show_first_name_radio'),
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          value: false,
                          title: Text(
                            isAr
                                ? 'إظهار اسمي الأول ($firstName)'
                                : 'Show my first name ($firstName)',
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        RadioListTile<bool>(
                          key: const ValueKey('review_hide_name_radio'),
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          value: true,
                          title: Text(
                            isAr
                                ? 'إخفاء اسمي (يظهر «اسم مخفي»)'
                                : 'Hide my name (shown as "Anonymous")',
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // Once-per-completed-session trust line
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.verified_user_outlined,
                  size: 14,
                  color: isDark ? Colors.white54 : const Color(0xFF64748B),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    isAr
                        ? 'التقييم مرة واحدة لكل جلسة مكتملة فقط لضمان المصداقية'
                        : 'One verified rating per completed session only',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: isDark ? Colors.white54 : const Color(0xFF64748B),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 20),

            if (reviewState.errorMessage != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.error.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline, color: AppColors.error),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        reviewState.errorMessage!,
                        style: const TextStyle(color: AppColors.error),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],

            if (!_hasExistingReview)
              SanadButton(
                onPressed: reviewState.isSubmitting ? null : _submitReview,
                text: isAr ? 'إرسال التقييم' : s.submitReview,
                isLoading: reviewState.isSubmitting,
              ),

            const SizedBox(height: 12),

            TextButton(
              onPressed: () => context.pop(false),
              child: Text(
                _hasExistingReview
                    ? (isAr ? 'رجوع' : 'Back')
                    : (isAr ? 'تخطي الآن' : s.skipForNow),
                style: TextStyle(
                  color: isDark ? Colors.white60 : AppColors.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _getRatingLabel(int rating, dynamic s) {
    switch (rating) {
      case 1:
        return s.ratingPoor;
      case 2:
        return s.ratingFair;
      case 3:
        return s.ratingGood;
      case 4:
        return s.ratingVeryGood;
      case 5:
        return s.ratingExcellent;
      default:
        return '';
    }
  }
}
