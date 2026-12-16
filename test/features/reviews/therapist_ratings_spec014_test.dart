import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sanad_app/core/l10n/language_provider.dart';
import 'package:sanad_app/core/services/notification_routing.dart';
import 'package:sanad_app/features/auth/providers/auth_provider.dart';
import 'package:sanad_app/features/notifications/models/app_notification.dart';
import 'package:sanad_app/features/reviews/models/review.dart';
import 'package:sanad_app/features/reviews/repositories/review_repository.dart';
import 'package:sanad_app/features/reviews/widgets/review_card.dart';
import 'package:sanad_app/features/therapists/models/therapist.dart' hide Review;
import 'package:sanad_app/features/therapists/widgets/therapist_card_compact.dart';
import 'package:sanad_app/routes/app_routes.dart';

class _TestLanguageNotifier extends StateNotifier<LanguageState>
    implements LanguageNotifier {
  _TestLanguageNotifier(super.state);

  @override
  noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _TestAuthNotifier extends StateNotifier<AuthState>
    implements AuthNotifier {
  _TestAuthNotifier(super.state);

  @override
  noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Therapist _makeTherapist({
  required double rating,
  required int reviewCount,
}) {
  return Therapist(
    id: 'therapist-1',
    name: 'د. سارة أحمد',
    nameAr: 'د. سارة أحمد',
    nameEn: 'Dr. Sara Ahmed',
    title: 'أخصائية نفسية',
    titleAr: 'أخصائية نفسية',
    titleEn: 'Clinical Psychologist',
    bio: 'خبرة في العلاج السلوكي المعرفي',
    specialties: const [Specialty.anxiety],
    sessionTypes: [SessionType.values.first],
    rating: rating,
    reviewCount: reviewCount,
    yearsExperience: 7,
    sessionPrice: 25,
    languages: const ['العربية'],
    qualifications: const ['ماجستير علم نفس إكلينيكي'],
  );
}

void main() {
  group('Spec 014 — Review Model & Privacy Rules', () {
    test('extractFirstName returns only the first token', () {
      expect(Review.extractFirstName('محمد البردوني'), 'محمد');
      expect(Review.extractFirstName('  Sara   Hassan  '), 'Sara');
      expect(Review.extractFirstName(''), isNull);
      expect(Review.extractFirstName(null), isNull);
    });

    test('visibleAuthorLabel respects isAnonymous toggle', () {
      final named = Review(
        id: 'b1',
        therapistId: 't1',
        userId: 'u1',
        bookingId: 'b1',
        rating: 5,
        isAnonymous: false,
        authorDisplayName: 'أحمد',
        createdAt: DateTime(2026, 12, 16),
      );
      expect(named.visibleAuthorLabel(isArabic: true), 'أحمد');

      final anon = named.copyWith(isAnonymous: true);
      expect(anon.visibleAuthorLabel(isArabic: true), 'اسم مخفي');
      expect(anon.visibleAuthorLabel(isArabic: false), 'Anonymous');
    });

    test('5-review minimum threshold hides numeric score below 5 reviews', () {
      expect(kMinReviewsForPublicRating, 5);
      expect(_makeTherapist(rating: 5.0, reviewCount: 0).hasEnoughReviewsForRating, isFalse);
      expect(_makeTherapist(rating: 4.9, reviewCount: 4).hasEnoughReviewsForRating, isFalse);
      expect(_makeTherapist(rating: 4.9, reviewCount: 5).hasEnoughReviewsForRating, isTrue);
    });

    test('ReviewRepository enforces completed booking, once-per-booking, no self-rating, and never deletes stars', () async {
      final fakeDb = FakeFirebaseFirestore();
      final repo = ReviewRepository(firestore: fakeDb);

      await fakeDb.collection('therapists').doc('t1').set({
        'rating': 0.0,
        'review_count': 0,
      });
      await fakeDb.collection('bookings').doc('b_pending').set({
        'client_id': 'u1',
        'therapist_id': 't1',
        'status': 'confirmed',
      });
      await fakeDb.collection('bookings').doc('b_done').set({
        'client_id': 'u1',
        'therapist_id': 't1',
        'status': 'completed',
      });

      // 1. Delete is permanently blocked
      await expectLater(repo.deleteReview('b_done'), throwsUnsupportedError);

      // 2. Self-rating is blocked
      await expectLater(
        repo.createReview(
          Review(
            id: 'b_done',
            therapistId: 't1',
            userId: 't1',
            bookingId: 'b_done',
            rating: 5,
            createdAt: DateTime(2026, 12, 16),
          ),
        ),
        throwsException,
      );

      // 3. Uncompleted booking is blocked
      await expectLater(
        repo.createReview(
          Review(
            id: 'b_pending',
            therapistId: 't1',
            userId: 'u1',
            bookingId: 'b_pending',
            rating: 5,
            createdAt: DateTime(2026, 12, 16),
          ),
        ),
        throwsException,
      );

      // 4. Completed booking succeeds once, updates rating_distribution, and rejects duplicate
      final validReview = Review(
        id: 'b_done',
        therapistId: 't1',
        userId: 'u1',
        bookingId: 'b_done',
        rating: 4,
        comment: 'جلسة ممتازة',
        isAnonymous: false,
        authorDisplayName: 'محمد',
        createdAt: DateTime(2026, 12, 16),
      );
      await repo.createReview(validReview);

      final tDoc = await fakeDb.collection('therapists').doc('t1').get();
      expect(tDoc.data()?['review_count'], 1);
      expect(tDoc.data()?['rating'], 4.0);
      expect((tDoc.data()?['rating_distribution'] as Map)['4'], 1);

      // Duplicate for same booking throws
      await expectLater(repo.createReview(validReview), throwsException);

      // 5. Hide comment requires reason and preserves star rating
      await expectLater(
        repo.hideReviewComment(reviewId: 'b_done', reason: '   ', adminId: 'adm1'),
        throwsException,
      );
      await repo.hideReviewComment(
        reviewId: 'b_done',
        reason: 'Policy violation',
        adminId: 'adm1',
      );
      final rDoc = await fakeDb.collection('reviews').doc('b_done').get();
      expect(rDoc.data()?['comment_hidden'], isTrue);
      expect(rDoc.data()?['hidden_reason'], 'Policy violation');
      expect(rDoc.data()?['rating'], 4.0);
    });
  });

  group('Spec 014 — TherapistRatingPill & ReviewCard Widgets', () {
    testWidgets('TherapistRatingPill shows New badge when reviewCount < 5', (
      tester,
    ) async {
      final therapist = _makeTherapist(rating: 5.0, reviewCount: 3);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            languageProvider.overrideWith(
              (ref) => _TestLanguageNotifier(LanguageState.arabic()),
            ),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: TherapistRatingPill(therapist: therapist, isDark: false),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byKey(const ValueKey('therapist_new_badge')), findsOneWidget);
      expect(find.byKey(const ValueKey('therapist_numeric_rating_pill')), findsNothing);
      expect(find.text('5.0'), findsNothing);
    });

    testWidgets('TherapistRatingPill shows numeric rating when reviewCount >= 5', (
      tester,
    ) async {
      final therapist = _makeTherapist(rating: 4.8, reviewCount: 12);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            languageProvider.overrideWith(
              (ref) => _TestLanguageNotifier(LanguageState.arabic()),
            ),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: TherapistRatingPill(therapist: therapist, isDark: false),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byKey(const ValueKey('therapist_numeric_rating_pill')), findsOneWidget);
      expect(find.text('4.8'), findsOneWidget);
      expect(find.text('(12)'), findsOneWidget);
    });

    testWidgets('ReviewCard hides moderated comment text while keeping stars & verified badge', (
      tester,
    ) async {
      final hiddenReview = Review(
        id: 'b2',
        therapistId: 't1',
        userId: 'u2',
        bookingId: 'b2',
        rating: 2,
        comment: 'OFFENSIVE_TEXT_MUST_BE_HIDDEN',
        isAnonymous: true,
        commentHidden: true,
        hiddenReason: 'Abusive language',
        createdAt: DateTime(2026, 12, 16),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            languageProvider.overrideWith(
              (ref) => _TestLanguageNotifier(LanguageState.arabic()),
            ),
            authProvider.overrideWith(
              (ref) => _TestAuthNotifier(const AuthState()),
            ),
          ],
          child: MaterialApp(
            home: Scaffold(body: ReviewCard(review: hiddenReview)),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('اسم مخفي'), findsOneWidget);
      expect(find.text('جلسة موثّقة'), findsOneWidget);
      expect(find.textContaining('OFFENSIVE_TEXT_MUST_BE_HIDDEN'), findsNothing);
      expect(find.textContaining('تم إخفاء نص التعليق'), findsOneWidget);
    });
  });

  group('Spec 014 — Therapist Replies & rate_session Deep Linking', () {
    test('ReviewRepository.replyToReview persists trimmed therapist reply', () async {
      final fakeDb = FakeFirebaseFirestore();
      final repo = ReviewRepository(firestore: fakeDb);

      await fakeDb.collection('reviews').doc('b_reply').set({
        'therapist_id': 't1',
        'user_id': 'u1',
        'booking_id': 'b_reply',
        'rating': 5.0,
        'comment': 'جلسة مفيدة جداً',
      });

      await repo.replyToReview(
        reviewId: 'b_reply',
        reply: '  شكراً جزيلاً على ثقتك  ',
      );

      final updated = await fakeDb.collection('reviews').doc('b_reply').get();
      expect(updated.data()?['therapist_reply'], 'شكراً جزيلاً على ثقتك');
      expect(updated.data()?['therapist_replied_at'], isNotNull);
    });

    test('reviewNotificationRoute routes rate_session to /leave-review with bookingId', () {
      expect(
        reviewNotificationRoute({
          'type': 'rate_session',
          'bookingId': 'bk_42',
        }),
        '${AppRoutes.leaveReview}?bookingId=bk_42',
      );
      expect(
        reviewNotificationRoute({'type': 'rate_session'}),
        AppRoutes.bookings,
      );
      expect(reviewNotificationRoute({'type': 'other'}), isNull);
    });

    test('AppNotification.resolvedRoute handles rate_session and routes fallback messages to /chat/support', () {
      final rateNotif = AppNotification(
        id: 'n_rate',
        userId: 'u1',
        title: 'قيّم جلستك',
        body: 'كيف كانت جلستك؟',
        type: NotificationType.booking,
        createdAt: DateTime(2026, 12, 16),
        data: const {'type': 'rate_session', 'bookingId': 'bk_99'},
      );
      expect(rateNotif.resolvedRoute, '/leave-review?bookingId=bk_99');

      final messageFallback = AppNotification(
        id: 'n_msg',
        userId: 'u1',
        title: 'رسالة جديدة',
        body: 'مرحباً بك',
        type: NotificationType.message,
        createdAt: DateTime(2026, 12, 16),
      );
      expect(messageFallback.resolvedRoute, AppRoutes.userSupportChat);
    });
  });
}
