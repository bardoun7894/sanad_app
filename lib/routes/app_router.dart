import 'dart:ui';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/theme/soft_glass_tokens.dart';
import '../core/theme/sanad_motion.dart';
import '../core/services/sanad_sound_service.dart';
import '../features/home/home_screen.dart';
import '../features/chat/screens/user_chat_list_screen.dart';
import '../features/mood/mood_tracker_screen.dart';
import '../features/community/community_screen.dart';
import '../features/therapists/therapist_list_screen.dart';
import '../features/therapists/therapist_profile_screen.dart';
import '../features/therapists/screens/therapy_selection_screen.dart';
import '../features/booking/screens/user_bookings_screen.dart';
import '../features/booking/screens/call/call_history_screen.dart';
import '../features/content/screens/psychological_tests_screen.dart';
import '../features/content/screens/blog_screen.dart';
import '../features/content/screens/podcast_screen.dart';
import '../features/content/screens/exercises_screen.dart';
import '../features/content/screens/content_deep_link_screens.dart';
import '../features/content/screens/all_content_screen.dart';
import '../features/content/providers/youtube_provider.dart';

import '../features/auth/screens/login_screen.dart';
import '../features/auth/screens/signup_screen.dart';
import '../features/auth/screens/forgot_password_screen.dart';
import '../features/auth/screens/profile_completion_screen.dart';
import '../features/profile/profile_screen.dart';
import '../features/more/more_screen.dart';
import '../features/auth/screens/otp_verification_screen.dart';
import '../features/auth/providers/auth_provider.dart';
import '../features/chat/providers/user_support_chat_provider.dart'
    show supportUnreadCountProvider;
import '../features/therapist_chat/providers/therapist_chat_provider.dart'
    show userUnreadCountProvider;
import '../features/subscription/screens/subscription_screen.dart';
import '../features/subscription/screens/payment_method_screen.dart';
import '../features/subscription/screens/card_payment_screen.dart';
import '../features/subscription/screens/google_pay_screen.dart';
import '../features/subscription/screens/paypal_payment_screen.dart';
import '../features/subscription/screens/bank_transfer_screen.dart';
import '../features/subscription/screens/receipt_upload_screen.dart';
import '../features/subscription/screens/freemius_checkout_screen.dart';
import '../features/subscription/screens/payment_success_screen.dart';
import '../features/subscription/screens/subscription_history_screen.dart';
import '../features/subscription/models/subscription_product.dart';
import '../features/subscription/models/payment_route_args.dart';
import '../features/admin/screens/users_list_screen.dart';
import '../features/admin/screens/verification_list_screen.dart';
import '../features/admin/screens/admin_dashboard_screen.dart';
import '../features/admin/screens/cms/content_management_screen.dart';
import '../features/admin/screens/cms/official_posts_management_screen.dart';
import '../features/admin/screens/cms/quotes_management_screen.dart';
import '../features/admin/screens/cms/challenges_management_screen.dart';
import '../features/admin/screens/cms/faqs_management_screen.dart';
import '../features/admin/screens/cms/static_pages_screen.dart';
import '../features/admin/screens/therapists_list_screen.dart';
import '../features/admin/screens/therapist_detail_screen.dart';
import '../features/admin/screens/bookings_list_screen.dart';
import '../features/admin/screens/moderation_dashboard.dart';
import '../features/admin/screens/admin_settings_screen.dart';
import '../features/admin/screens/admin_chat_list_screen.dart';
import '../features/admin/screens/admin_notifications_screen.dart';
import '../features/admin/screens/data_management_screen.dart';
import '../features/admin/screens/admin_chat_detail_screen.dart';
import '../features/admin/screens/payments_overview_screen.dart';
import '../features/admin/screens/analytics_screen.dart';
import '../features/admin/screens/reports_screen.dart';
import '../features/admin/screens/clinic_patient_profile_screen.dart';
import '../features/admin/services/admin_chat_service.dart'; // For type ChatThread
import '../features/therapist_portal/models/therapist_profile.dart'; // Import for casting extra
import '../features/admin/widgets/clinic_shell.dart';
import '../features/admin/screens/cms/psych_tests_management_screen.dart';
import '../features/admin/screens/cms/journaling_prompts_management_screen.dart';
import '../features/admin/screens/cms/mood_advice_management_screen.dart';
import '../features/admin/screens/cms/seasonal_splash_management_screen.dart';
import '../features/journal/screens/journal_gate.dart';
import '../features/journal/screens/journal_entry_screen.dart';
import '../features/journal/screens/journal_lock_screen.dart';
import '../features/journal/screens/journal_time_capsule_screen.dart';
import '../features/journal/screens/journal_insights_screen.dart';
import '../features/journal/models/journal_entry.dart';

import '../core/theme/app_colors.dart';
import '../core/l10n/language_provider.dart';
import '../features/notifications/notification_screen.dart';
import '../features/splash/splash_screen.dart';
import '../features/reviews/screens/leave_review_screen.dart';
import '../features/therapist_portal/screens/therapist_registration_screen.dart';
import '../features/therapist_portal/screens/pending_approval_screen.dart';
import '../features/therapist_portal/screens/therapist_dashboard_screen.dart';
import '../features/therapist_portal/screens/therapist_bookings_screen.dart';
import '../features/therapist_portal/screens/therapist_assigned_patients_screen.dart';
import '../features/therapist_portal/screens/therapist_patient_detail_screen.dart';
import '../features/therapist_portal/screens/therapist_availability_screen.dart';
import '../features/therapist_portal/screens/booking_detail_screen.dart';
import '../features/therapist_portal/screens/therapist_profile_edit_screen.dart';
import '../features/therapist_portal/screens/therapist_settings_screen.dart';
import '../features/therapist_portal/screens/therapist_reviews_screen.dart';
import '../features/therapist_portal/models/therapist_booking.dart';
import '../features/therapist_chat/screens/therapist_chat_list_screen.dart';
import '../features/therapist_chat/screens/therapist_chat_detail_screen.dart';
import '../features/therapist_chat/screens/user_therapist_chat_screen.dart';
import '../features/therapist_chat/models/therapist_chat.dart';
import '../features/chat/screens/user_support_chat_screen.dart';
import '../features/crisis/screens/crisis_response_screen.dart';
import '../features/admin/screens/crisis_alerts_screen.dart';
import '../features/admin/screens/admin_signup_health_screen.dart';
import '../features/more/faq_screen.dart';
import '../features/more/static_page_screen.dart';
import '../features/insights/insights_screen.dart';
import '../features/gamification/screens/badge_cabinet_screen.dart';
import '../features/gamification/screens/sanad_wallet_screen.dart';
import '../features/reels/screens/reels_player_screen.dart';
import '../features/admin/screens/cms/reels_management_screen.dart';
import '../features/admin/screens/clinic_report_viewer_screen.dart';
import '../features/admin/screens/ai_analytics_screen.dart';
import '../features/admin/screens/user_journey_screen.dart';
import '../features/admin/screens/mood_feed_screen.dart';
import '../features/musaid_sanad/screens/musaid_sanad_screen.dart';
import '../features/admin/screens/musaid_sanad_admin_screen.dart';
import '../features/common/screens/maintenance_screen.dart';
import '../features/common/screens/force_update_screen.dart';
import '../core/providers/system_settings_provider.dart';
import '../core/services/app_version_gate.dart';
import '../core/services/user_journey_tracker.dart';
import 'app_routes.dart';
export 'app_routes.dart';

// AppRoutes moved to app_routes.dart

/// Listenable for router refresh on auth state + system settings changes
class AuthRefreshListenable extends ChangeNotifier {
  AuthRefreshListenable(Ref ref) {
    ref.listen(authProvider, (previous, next) {
      if (previous?.status != next.status ||
          previous?.userRole != next.userRole ||
          previous?.therapistStatus != next.therapistStatus) {
        notifyListeners();
      }
    });
    ref.listen(systemSettingsProvider, (previous, next) {
      final prevMode = previous?.valueOrNull?.maintenanceMode;
      final nextMode = next.valueOrNull?.maintenanceMode;
      final prevMin = previous?.valueOrNull?.minAppVersion;
      final nextMin = next.valueOrNull?.minAppVersion;
      if (prevMode != nextMode || prevMin != nextMin) {
        notifyListeners();
      }
    });
    // Re-evaluate the redirect once the device version has loaded.
    ref.listen(appVersionProvider, (previous, next) {
      if (previous != next) {
        notifyListeners();
      }
    });
  }
}

/// Global navigator key for context-less navigation (e.g., from notifications)
final navigatorKey = GlobalKey<NavigatorState>();

/// Router configuration with auth guards
final routerProvider = Provider<GoRouter>((ref) {
  final refreshListenable = AuthRefreshListenable(ref);

  final router = GoRouter(
    navigatorKey: navigatorKey,
    initialLocation: AppRoutes.splash,
    refreshListenable: refreshListenable,
    errorBuilder: (context, state) =>
        RouteNotFoundFallbackScreen(attemptedPath: state.uri.path),
    redirect: (context, state) {
      final authState = ref.read(authProvider);
      final currentLocation = state.uri.path;
      final isAuthRoute = currentLocation.startsWith('/auth');
      final isPublicRoute = AppRoutes.isPublicRoute(currentLocation);
      final isTherapistRoute = AppRoutes.isTherapistRoute(currentLocation);
      final isSplash = currentLocation == AppRoutes.splash;

      // Always allow splash screen
      if (isSplash) {
        return null;
      }

      // Force update gate: blocks users when the installed version is below
      // min_app_version in Firestore. Skipped entirely on web: the web build is
      // always served fresh from our server, and auth is often not resolved yet
      // when this runs. Admins are exempt so that a mistyped
      // min_app_version (e.g. "99.0.0") can never lock the very people who set
      // it out of the dashboard — otherwise the only recovery is the Firebase
      // Console. Admins reach the dashboard and correct the value from there.
      final mustUpdate =
          !kIsWeb && !authState.isAdmin && ref.read(requiresUpdateProvider);
      if (currentLocation == AppRoutes.forceUpdate && !mustUpdate) {
        // Already stuck on /force-update but no update is required: get out.
        return AppRoutes.splash;
      }
      if (currentLocation != AppRoutes.forceUpdate && mustUpdate) {
        return AppRoutes.forceUpdate;
      }

      // Maintenance mode: block non-admin users
      if (currentLocation != AppRoutes.maintenance) {
        final settings = ref.read(systemSettingsProvider).valueOrNull;
        if (settings?.maintenanceMode == true && !authState.isAdmin) {
          return AppRoutes.maintenance;
        }
      }

      // Allow initial state to access public routes (during app startup)
      if (authState.status == AuthStatus.initial) {
        if (isPublicRoute || isAuthRoute) {
          return null;
        }
        // Don't redirect yet, wait for auth to initialize
        return null;
      }

      // Allow guest users to access public routes
      if (authState.status == AuthStatus.unauthenticated) {
        // If trying to access protected route, redirect to login
        if (!isPublicRoute && !isAuthRoute) {
          return AppRoutes.login;
        }
        // Allow access to public routes and auth routes
        return null;
      }

      // Hard profile-completion gate: a new user MUST finish the mandatory
      // profile (first+last name, phone, WhatsApp, gender) before using ANY
      // part of the app. Staff (admins/therapists) are exempt so a missing
      // has_complete_profile flag can never lock them out of their dashboards.
      if (authState.status == AuthStatus.profileIncomplete) {
        final isStaff = authState.isAdmin || authState.isTherapist;
        if (!isStaff && currentLocation != AppRoutes.profileCompletion) {
          return AppRoutes.profileCompletion;
        }
      }

      // Handle therapist portal routes
      if (isTherapistRoute && authState.status == AuthStatus.authenticated) {
        final isTherapist = authState.isTherapist;
        final therapistStatus = authState.therapistStatus;

        // Non-therapists trying to access therapist routes
        if (!isTherapist) {
          // Allow access to registration screen for anyone authenticated
          if (currentLocation == AppRoutes.therapistRegister) {
            return null;
          }
          return AppRoutes.home;
        }

        // Therapist status-based redirects
        if (therapistStatus == TherapistApprovalStatus.pending) {
          // Pending therapists can only access pending screen
          if (currentLocation != AppRoutes.therapistPending) {
            return AppRoutes.therapistPending;
          }
        } else if (therapistStatus == TherapistApprovalStatus.rejected) {
          // Rejected therapists can only access rejected screen
          if (currentLocation != AppRoutes.therapistRejected) {
            return AppRoutes.therapistRejected;
          }
        } else if (therapistStatus == TherapistApprovalStatus.approved) {
          // Approved therapists should not access pending/rejected screens
          if (currentLocation == AppRoutes.therapistPending ||
              currentLocation == AppRoutes.therapistRejected ||
              currentLocation == AppRoutes.therapistRegister) {
            return AppRoutes.therapistDashboard;
          }
        }

        return null;
      }

      // Redirect approved therapists from home to their dashboard
      if (authState.status == AuthStatus.authenticated &&
          authState.isApprovedTherapist &&
          currentLocation == AppRoutes.home) {
        return AppRoutes.therapistDashboard;
      }

      // Redirect admins from home to their dashboard
      if (authState.status == AuthStatus.authenticated &&
          authState.isAdmin &&
          currentLocation == AppRoutes.home) {
        return AppRoutes.adminDashboard;
      }

      // Redirect profileIncomplete users on auth screens to profile completion
      if (authState.status == AuthStatus.profileIncomplete && isAuthRoute) {
        return AppRoutes.profileCompletion;
      }

      // Redirect authenticated users away from auth screens
      if (authState.status == AuthStatus.authenticated) {
        if (isAuthRoute ||
            currentLocation == AppRoutes.login ||
            currentLocation == AppRoutes.signup) {
          // Determine target based on role
          if (authState.isAdmin) {
            return AppRoutes.adminDashboard;
          }
          if (authState.isApprovedTherapist) {
            return AppRoutes.therapistDashboard;
          }
          return AppRoutes.home;
        }
      }

      // 5. Admin route protection
      if (state.matchedLocation.startsWith('/admin')) {
        if (!authState.isAdmin) {
          return AppRoutes.home;
        }
      }

      return null;
    },
    routes: [
      // Splash route
      GoRoute(
        path: AppRoutes.splash,
        name: 'splash',
        builder: (context, state) => const SplashScreen(),
      ),

      // Maintenance route (public, no auth required)
      GoRoute(
        path: AppRoutes.maintenance,
        name: 'maintenance',
        builder: (context, state) => const MaintenanceScreen(),
      ),

      // Force update gate (public, blocks all users when version is too old)
      GoRoute(
        path: AppRoutes.forceUpdate,
        name: 'forceUpdate',
        builder: (context, state) => const ForceUpdateScreen(),
      ),

      // Auth routes (public)
      GoRoute(
        path: AppRoutes.login,
        name: 'login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: AppRoutes.signup,
        name: 'signup',
        builder: (context, state) => const SignupScreen(),
      ),
      GoRoute(
        path: AppRoutes.forgotPassword,
        name: 'forgotPassword',
        builder: (context, state) => const ForgotPasswordScreen(),
      ),
      GoRoute(
        path: AppRoutes.otpVerification,
        name: 'otpVerification',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>?;
          return OtpVerificationScreen(
            phoneNumber: extra?['phoneNumber'] ?? '',
            verificationId: extra?['verificationId'] ?? '',
            isSignUp: extra?['isSignUp'] ?? false,
            firstName: extra?['firstName'],
            lastName: extra?['lastName'],
            whatsappNumber: extra?['whatsappNumber'],
            whatsappConsent: extra?['whatsappConsent'],
          );
        },
      ),
      GoRoute(
        path: AppRoutes.profileCompletion,
        name: 'profileCompletion',
        builder: (context, state) => const ProfileCompletionScreen(),
      ),

      // App routes (protected)
      GoRoute(
        path: AppRoutes.home,
        name: 'home',
        builder: (context, state) => const MainScaffold(),
      ),
      GoRoute(
        path: AppRoutes.notifications,
        name: 'notifications',
        builder: (context, state) => const NotificationScreen(),
      ),
      GoRoute(
        path: AppRoutes.profile,
        name: 'profile',
        builder: (context, state) => const ProfileScreen(),
      ),
      GoRoute(
        path: AppRoutes.chat,
        name: 'chat',
        builder: (context, state) => const MusaidSanadScreen(),
      ),
      GoRoute(
        path: AppRoutes.musaidSanad,
        name: 'musaidSanad',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>?;
          return MusaidSanadScreen(
            initialSuggestionId:
                extra?['suggestionId'] as String? ??
                state.uri.queryParameters['suggestion'],
            initialText: extra?['initialText'] as String?,
          );
        },
      ),
      GoRoute(
        path: AppRoutes.moodTracker,
        name: 'moodTracker',
        builder: (context, state) => const MoodTrackerScreen(),
      ),
      // Journal ("مذكرتي") — private, on-device only
      GoRoute(
        path: AppRoutes.journalNew,
        name: 'journalNew',
        builder: (context, state) =>
            JournalEntryScreen(existing: state.extra as JournalEntry?),
      ),
      GoRoute(
        path: AppRoutes.journalLock,
        name: 'journalLock',
        builder: (context, state) =>
            JournalLockScreen(setupMode: state.extra == true),
      ),
      GoRoute(
        path: AppRoutes.journalCapsule,
        name: 'journalCapsule',
        builder: (context, state) => const JournalTimeCapsuleScreen(),
      ),
      GoRoute(
        path: AppRoutes.journalInsights,
        name: 'journalInsights',
        builder: (context, state) => const JournalInsightsScreen(),
      ),
      GoRoute(
        path: AppRoutes.journal,
        name: 'journal',
        builder: (context, state) => const JournalGate(),
      ),
      GoRoute(
        path: AppRoutes.community,
        name: 'community',
        builder: (context, state) => CommunityScreen(
          initialPostId: state.uri.queryParameters['postId'],
          initialTab: state.uri.queryParameters['tab'],
        ),
      ),
      GoRoute(
        path: AppRoutes.bookings,
        name: 'bookings',
        builder: (context, state) => const UserBookingsScreen(),
      ),
      GoRoute(
        path: AppRoutes.callHistory,
        name: 'callHistory',
        builder: (context, state) => const CallHistoryScreen(),
      ),
      GoRoute(
        path: AppRoutes.therapists,
        name: 'therapists',
        builder: (context, state) => const TherapistListScreen(),
      ),
      GoRoute(
        path: AppRoutes.therapistProfile,
        name: 'therapistProfile',
        builder: (context, state) => const TherapistProfileScreen(),
      ),
      GoRoute(
        path: AppRoutes.therapySelection,
        name: 'therapySelection',
        builder: (context, state) => const TherapySelectionScreen(),
      ),
      GoRoute(
        path: AppRoutes.psychologicalTests,
        name: 'psychologicalTests',
        builder: (context, state) => const PsychologicalTestsScreen(),
      ),
      GoRoute(
        path: AppRoutes.psychTestItem,
        name: 'psychTestItem',
        builder: (context, state) => PsychTestByIdScreen(
          testId: state.pathParameters['testId'] ?? '',
        ),
      ),
      GoRoute(
        path: AppRoutes.contentItem,
        name: 'contentItem',
        builder: (context, state) => ContentItemByIdScreen(
          contentId: state.pathParameters['contentId'] ?? '',
        ),
      ),
      GoRoute(
        path: AppRoutes.blog,
        name: 'blog',
        builder: (context, state) => const BlogScreen(),
      ),
      GoRoute(
        path: AppRoutes.podcast,
        name: 'podcast',
        builder: (context, state) => const PodcastScreen(),
      ),
      GoRoute(
        path: AppRoutes.exercises,
        name: 'exercises',
        builder: (context, state) => const ExercisesScreen(),
      ),
      GoRoute(
        path: AppRoutes.sanadTube,
        name: 'sanadTube',
        builder: (context, state) => AllContentScreen(
          title: 'سند تيوب',
          icon: Icons.play_circle_rounded,
          iconColor: Colors.redAccent,
          provider: sanadTubeProvider,
          isYouTube: true,
          showPlayIcon: true,
        ),
      ),
      GoRoute(
        path: AppRoutes.sanadPodcast,
        name: 'sanadPodcast',
        builder: (context, state) => AllContentScreen(
          title: 'سند بودكاست',
          icon: Icons.podcasts_rounded,
          iconColor: Colors.red,
          provider: sanadPodcastProvider,
          isYouTube: true,
          showPlayIcon: true,
        ),
      ),

      // Static pages
      GoRoute(
        path: AppRoutes.privacyPolicy,
        name: 'privacyPolicy',
        builder: (context, state) =>
            const StaticPageScreen(pageType: StaticPageType.privacy),
      ),
      GoRoute(
        path: AppRoutes.termsOfService,
        name: 'termsOfService',
        builder: (context, state) =>
            const StaticPageScreen(pageType: StaticPageType.terms),
      ),
      GoRoute(
        path: AppRoutes.knowYourRights,
        name: 'knowYourRights',
        builder: (context, state) =>
            const StaticPageScreen(pageType: StaticPageType.knowYourRights),
      ),
      GoRoute(
        path: AppRoutes.aboutSanad,
        name: 'aboutSanad',
        builder: (context, state) =>
            const StaticPageScreen(pageType: StaticPageType.about),
      ),
      GoRoute(
        path: AppRoutes.faqs,
        name: 'faqs',
        builder: (context, state) => const FaqScreen(),
      ),

      // Payment routes
      GoRoute(
        path: AppRoutes.subscription,
        name: 'subscription',
        builder: (context, state) => const SubscriptionScreen(),
      ),
      GoRoute(
        path: '/subscription-history',
        name: 'subscriptionHistory',
        builder: (context, state) => const SubscriptionHistoryScreen(),
      ),
      GoRoute(
        path: AppRoutes.paymentMethod,
        name: 'paymentMethod',
        builder: (context, state) {
          final extra = state.extra;
          final product = extra is SubscriptionProduct
              ? extra
              : SubscriptionProduct.fromJson(extra as Map<String, dynamic>);
          return PaymentMethodScreen(product: product);
        },
      ),
      GoRoute(
        path: AppRoutes.googlePayPayment,
        name: 'googlePayPayment',
        builder: (context, state) {
          final args = PaymentRouteArgs.fromExtra(state.extra);
          return GooglePayScreen(
            product: args.product,
            bookingId: args.bookingId,
          );
        },
      ),
      GoRoute(
        path: AppRoutes.paypalPayment,
        name: 'paypalPayment',
        builder: (context, state) {
          final args = PaymentRouteArgs.fromExtra(state.extra);
          return PayPalPaymentScreen(
            product: args.product,
            bookingId: args.bookingId,
          );
        },
      ),
      GoRoute(
        path: AppRoutes.cardPayment,
        name: 'cardPayment',
        builder: (context, state) {
          final args = PaymentRouteArgs.fromExtra(state.extra);
          return CardPaymentScreen(product: args.product);
        },
      ),
      GoRoute(
        path: AppRoutes.freemiusPayment,
        name: 'freemiusPayment',
        builder: (context, state) {
          final args = PaymentRouteArgs.fromExtra(state.extra);
          return FreemiusCheckoutScreen(
            product: args.product,
            bookingId: args.bookingId,
          );
        },
      ),
      GoRoute(
        path: AppRoutes.bankTransfer,
        name: 'bankTransfer',
        builder: (context, state) {
          final extra = state.extra;
          final product = extra is SubscriptionProduct
              ? extra
              : SubscriptionProduct.fromJson(extra as Map<String, dynamic>);
          return BankTransferScreen(product: product);
        },
      ),
      GoRoute(
        path: AppRoutes.receiptUpload,
        name: 'receiptUpload',
        builder: (context, state) {
          final paymentId = state.extra as String? ?? '';
          return ReceiptUploadScreen(paymentId: paymentId);
        },
      ),
      GoRoute(
        path: AppRoutes.paymentSuccess,
        name: 'paymentSuccess',
        builder: (context, state) => const PaymentSuccessScreen(),
      ),

      // Hybrid chat route
      GoRoute(
        path: AppRoutes.hybridChat,
        name: 'hybridChat',
        builder: (context, state) => const MusaidSanadScreen(),
      ),

      // Crisis response route
      GoRoute(
        path: AppRoutes.crisisResponse,
        name: 'crisisResponse',
        builder: (context, state) => const CrisisResponseScreen(),
      ),

      // AI Insights — user-facing (protected, no admin chrome)
      GoRoute(
        path: AppRoutes.insights,
        name: 'insights',
        builder: (context, state) => const InsightsScreen(),
      ),
      GoRoute(
        path: AppRoutes.badges,
        name: 'badges',
        builder: (context, state) => const BadgeCabinetScreen(),
      ),
      GoRoute(
        path: AppRoutes.wallet,
        name: 'wallet',
        builder: (context, state) => const SanadWalletScreen(),
      ),
      GoRoute(
        path: AppRoutes.reels,
        name: 'reels',
        builder: (context, state) => ReelsPlayerScreen(
          initialReelId: state.uri.queryParameters['id'],
        ),
      ),

      // Review route
      GoRoute(
        path: AppRoutes.leaveReview,
        name: 'leaveReview',
        builder: (context, state) {
          final data = state.extra as Map<String, dynamic>?;
          final queryBookingId = state.uri.queryParameters['bookingId'] ?? '';
          return LeaveReviewScreen(
            bookingId: (data?['bookingId'] as String?) ?? queryBookingId,
            therapistId: (data?['therapistId'] as String?) ?? '',
            therapistName: (data?['therapistName'] as String?) ?? '',
            therapistPhoto: data?['therapistPhoto'] as String?,
            initialRating: data?['initialRating'] as int?,
          );
        },
      ),

      // Therapist portal routes
      GoRoute(
        path: AppRoutes.therapistRegister,
        name: 'therapistRegister',
        builder: (context, state) => const TherapistRegistrationScreen(),
      ),
      GoRoute(
        path: AppRoutes.therapistPending,
        name: 'therapistPending',
        builder: (context, state) => const PendingApprovalScreen(),
      ),
      GoRoute(
        path: AppRoutes.therapistRejected,
        name: 'therapistRejected',
        builder: (context, state) => const RejectedScreen(),
      ),
      GoRoute(
        path: AppRoutes.therapistDashboard,
        name: 'therapistDashboard',
        builder: (context, state) => const TherapistDashboardScreen(),
      ),
      GoRoute(
        path: AppRoutes.therapistPatients,
        name: 'therapistPatients',
        builder: (context, state) => const TherapistAssignedPatientsScreen(),
      ),
      GoRoute(
        path: AppRoutes.therapistPatientDetail,
        name: 'therapistPatientDetail',
        builder: (context, state) => TherapistPatientDetailScreen(
          userId: state.pathParameters['userId']!,
        ),
      ),
      GoRoute(
        path: AppRoutes.therapistProfileEdit,
        name: 'therapistProfileEdit',
        builder: (context, state) => const TherapistProfileEditScreen(),
      ),
      GoRoute(
        path: AppRoutes.therapistSettings,
        name: 'therapistSettings',
        builder: (context, state) => const TherapistSettingsScreen(),
      ),
      GoRoute(
        path: AppRoutes.therapistReviews,
        name: 'therapistReviews',
        builder: (context, state) => const TherapistReviewsScreen(),
      ),
      GoRoute(
        path: AppRoutes.therapistAvailability,
        name: 'therapistAvailability',
        builder: (context, state) => const TherapistAvailabilityScreen(),
      ),
      GoRoute(
        path: AppRoutes.therapistBookings,
        name: 'therapistBookings',
        builder: (context, state) => const TherapistBookingsScreen(),
      ),
      GoRoute(
        path: '${AppRoutes.therapistBookingDetail}/:id',
        name: 'therapistBookingDetail',
        builder: (context, state) {
          final bookingId = state.pathParameters['id'] ?? '';
          final booking = state.extra as TherapistBooking?;
          return BookingDetailScreen(
            bookingId: bookingId,
            initialBooking: booking,
          );
        },
      ),

      // Therapist Messages Routes
      GoRoute(
        path: AppRoutes.therapistMessages,
        name: 'therapistMessages',
        builder: (context, state) => const TherapistChatListScreen(),
      ),
      GoRoute(
        path: '/therapist/messages/:chatId',
        name: 'therapistChatDetail',
        builder: (context, state) {
          final chatId = state.pathParameters['chatId'] ?? '';
          final thread = state.extra as TherapistChatThread?;
          return TherapistChatDetailScreen(
            chatId: chatId,
            initialThread: thread,
          );
        },
      ),

      // User Therapist Chat Route
      GoRoute(
        path: '/chat/therapist/:chatId',
        name: 'userTherapistChat',
        builder: (context, state) {
          final chatId = state.pathParameters['chatId'] ?? '';
          final thread = state.extra as TherapistChatThread?;
          return UserTherapistChatScreen(chatId: chatId, initialThread: thread);
        },
      ),

      // User Support Chat Route (for admin escalation)
      GoRoute(
        path: AppRoutes.userSupportChat,
        name: 'userSupportChat',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>?;
          return UserSupportChatScreen(
            aiContext: extra?['aiContext'] as String?,
          );
        },
      ),

      // Admin routes (Wrapped in AdminShell)
      ShellRoute(
        builder: (context, state, child) => AdminShell(child: child),
        routes: [
          GoRoute(
            path: '/admin/dashboard',
            name: 'adminDashboard',
            builder: (context, state) => const AdminDashboardScreen(),
          ),
          GoRoute(
            path: AppRoutes.adminVerifications,
            name: 'adminVerifications',
            builder: (context, state) => const VerificationListScreen(),
          ),
          GoRoute(
            path: AppRoutes.adminCrisisAlerts,
            name: 'adminCrisisAlerts',
            builder: (context, state) => const CrisisAlertsScreen(),
          ),
          GoRoute(
            path: AppRoutes.adminMusaidSanad,
            name: 'adminMusaidSanad',
            builder: (context, state) => const MusaidSanadAdminScreen(),
          ),
          GoRoute(
            path: AppRoutes.adminSignupHealth,
            name: 'adminSignupHealth',
            builder: (context, state) => const AdminSignupHealthScreen(),
          ),
          GoRoute(
            path: '/admin/users',
            name: 'adminUsers',
            builder: (context, state) => const UsersListScreen(),
            routes: [
              GoRoute(
                path: ':userId',
                name: 'adminUserDetails',
                builder: (context, state) {
                  final userId = state.pathParameters['userId'] ?? '';
                  return ClinicPatientProfileScreen(userId: userId);
                },
              ),
            ],
          ),
          GoRoute(
            path: '/admin/payments',
            name: 'adminPayments',
            builder: (context, state) => const PaymentsOverviewScreen(),
          ),
          GoRoute(
            path: '/admin/cms/quotes',
            name: 'adminQuotes',
            builder: (context, state) => const QuotesManagementScreen(),
          ),
          GoRoute(
            path: '/admin/cms/content',
            name: 'adminContent',
            builder: (context, state) => const ContentManagementScreen(),
          ),
          GoRoute(
            path: '/admin/cms/official-posts',
            name: 'adminOfficialPosts',
            builder: (context, state) =>
                const OfficialPostsManagementScreen(),
          ),
          GoRoute(
            path: '/admin/cms/reels',
            name: 'adminReels',
            builder: (context, state) => const ReelsManagementScreen(),
          ),
          GoRoute(
            path: '/admin/cms/challenges',
            name: 'adminChallenges',
            builder: (context, state) => const ChallengesManagementScreen(),
          ),
          GoRoute(
            path: '/admin/cms/pages',
            name: 'adminStaticPages',
            builder: (context, state) => const StaticPagesScreen(),
          ),
          GoRoute(
            path: '/admin/cms/faqs',
            name: 'adminFaqs',
            builder: (context, state) => const FaqsManagementScreen(),
          ),
          GoRoute(
            path: '/admin/cms/psych-tests',
            name: 'adminPsychTests',
            builder: (context, state) => const PsychTestsManagementScreen(),
          ),
          GoRoute(
            path: '/admin/cms/journaling',
            name: 'adminJournalingPrompts',
            builder: (context, state) =>
                const JournalingPromptsManagementScreen(),
          ),
          GoRoute(
            path: '/admin/cms/mood-advice',
            name: 'adminMoodAdvice',
            builder: (context, state) => const MoodAdviceManagementScreen(),
          ),
          GoRoute(
            path: '/admin/cms/seasonal-splash',
            name: 'adminSeasonalSplash',
            builder: (context, state) =>
                const SeasonalSplashManagementScreen(),
          ),
          GoRoute(
            path: '/admin/therapists',
            name: 'adminTherapists',
            builder: (context, state) => const TherapistsListScreen(),
            routes: [
              GoRoute(
                path: 'detail',
                name: 'adminTherapistDetail',
                builder: (context, state) {
                  final extra = state.extra;
                  final therapist = extra is TherapistProfile ? extra : null;
                  final therapistId = state.uri.queryParameters['id'] ?? '';
                  if (therapist != null) {
                    return TherapistDetailScreen(therapist: therapist);
                  }
                  return TherapistDetailLoaderScreen(therapistId: therapistId);
                },
              ),
              GoRoute(
                path: ':therapistId',
                name: 'adminTherapistDetailById',
                builder: (context, state) {
                  final extra = state.extra;
                  if (extra is TherapistProfile) {
                    return TherapistDetailScreen(therapist: extra);
                  }
                  final therapistId = state.pathParameters['therapistId'] ?? '';
                  return TherapistDetailLoaderScreen(therapistId: therapistId);
                },
              ),
            ],
          ),
          GoRoute(
            path: '/admin/bookings',
            name: 'adminBookings',
            builder: (context, state) => const BookingsListScreen(),
          ),
          GoRoute(
            path: '/admin/community',
            name: 'adminCommunity',
            builder: (context, state) => const ModerationDashboard(),
          ),
          GoRoute(
            path: '/admin/settings',
            name: 'adminSettings',
            builder: (context, state) => const AdminSettingsScreen(),
          ),
          GoRoute(
            path: AppRoutes.adminNotifications,
            name: 'adminNotifications',
            builder: (context, state) => const AdminNotificationsScreen(),
          ),
          GoRoute(
            path: '/admin/chat',
            name: 'adminChat',
            builder: (context, state) => const AdminChatListScreen(),
            routes: [
              GoRoute(
                path: 'detail/:userId',
                name: 'adminChatDetail',
                redirect: (context, state) {
                  final userId =
                      state.pathParameters['userId'] ?? '';
                  if (userId.isEmpty) return '/admin/chat';
                  return null;
                },
                builder: (context, state) {
                  final userId =
                      state.pathParameters['userId'] ?? '';
                  // Fast-path: use extra if available (avoids a Firestore round-trip).
                  // Nullable cast — extra is lost on Flutter Web URL rehydration.
                  final thread = state.extra as ChatThread?;
                  return AdminChatDetailScreen(
                    userId: userId,
                    initialThread: thread,
                  );
                },
              ),
            ],
          ),
          GoRoute(
            path: AppRoutes.adminDataManagement,
            name: 'adminDataManagement',
            builder: (context, state) => const DataManagementScreen(),
          ),
          GoRoute(
            path: '/admin/analytics',
            name: 'adminAnalytics',
            builder: (context, state) => const AnalyticsScreen(),
          ),
          GoRoute(
            path: AppRoutes.adminAiAnalytics,
            name: 'adminAiAnalytics',
            builder: (context, state) => const AiAnalyticsScreen(),
          ),
          GoRoute(
            path: AppRoutes.adminUserJourney,
            name: 'adminUserJourney',
            builder: (context, state) => const UserJourneyScreen(),
          ),
          GoRoute(
            path: '/admin/reports',
            name: 'adminReports',
            builder: (context, state) => const ReportsScreen(),
          ),
          GoRoute(
            path: AppRoutes.adminMoods,
            name: 'adminMoods',
            builder: (context, state) => const MoodFeedScreen(),
          ),
          // AI — patient report viewer (/admin/patients/reports?userId=...)
          GoRoute(
            path: AppRoutes.adminPatientReports,
            name: 'adminPatientReports',
            builder: (context, state) {
              final userId =
                  state.uri.queryParameters['userId'] ?? '';
              return ClinicReportViewerScreen(userId: userId);
            },
          ),
        ],
      ),
    ],
  );

  // Track section visits and dwell time across all user-facing routes.
  UserJourneyTracker.instance.start();
  void trackCurrentRoute() {
    final path = router.routerDelegate.currentConfiguration.uri.path;
    UserJourneyTracker.instance.onRouteChanged(path);
  }
  router.routerDelegate.addListener(trackCurrentRoute);
  ref.onDispose(() {
    router.routerDelegate.removeListener(trackCurrentRoute);
  });

  // Trigger refresh when auth state changes
  ref.listen(authProvider, (_, _) {
    router.refresh();
  });

  return router;
});

// Main scaffold with bottom navigation
class MainScaffold extends ConsumerStatefulWidget {
  const MainScaffold({super.key});

  @override
  ConsumerState<MainScaffold> createState() => _MainScaffoldState();
}

class _MainScaffoldState extends ConsumerState<MainScaffold> {
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    UserJourneyTracker.instance.onMainTabChanged(_currentIndex);
  }

  List<Widget> get _screens => [
    const HomeScreen(),
    const TherapySelectionScreen(), // Selection screen as entry point to therapists
    const UserChatListScreen(),
    const CommunityScreen(),
    const MoreScreen(),
  ];

  /// Handle tab selection with calm glide sound cue
  void _onTabSelected(int index) {
    if (_currentIndex != index) {
      ref.read(sanadSoundServiceProvider).play(SanadSoundCue.glide);
      setState(() => _currentIndex = index);
      UserJourneyTracker.instance.onMainTabChanged(index);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    return Scaffold(
      extendBody: true,
      body: _screens[_currentIndex],
      bottomNavigationBar: _buildBottomNavBar(s),
    );
  }

  Widget _buildBottomNavBar(dynamic s) {
    final tokens = SoftGlassTokens.of(context);

    return ClipRRect(
      borderRadius: const BorderRadius.only(
        topLeft: Radius.circular(30),
        topRight: Radius.circular(30),
      ),
      child: BackdropFilter(
        filter: ImageFilter.blur(
          sigmaX: tokens.blurSigmaChrome,
          sigmaY: tokens.blurSigmaChrome,
        ),
        child: Container(
          decoration: BoxDecoration(
            color: tokens.glassSurface,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(30),
              topRight: Radius.circular(30),
            ),
            border: Border(
              top: BorderSide(color: tokens.glassBorder, width: 1.2),
            ),
            boxShadow: [
              BoxShadow(
                color: tokens.glassShadow,
                offset: const Offset(0, -6),
                blurRadius: 24,
              ),
            ],
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _buildNavItem(
                    icon: Icons.home_rounded,
                    label: s.navHome,
                    index: 0,
                  ),
                  _buildNavItem(
                    icon: Icons.medical_services_outlined,
                    label: s.navTherapists,
                    index: 1,
                  ),
                  _buildFloatingMessageButton(),
                  _buildNavItem(
                    icon: Icons.people_outline_rounded,
                    label: s.navCommunity,
                    index: 3,
                  ),
                  _buildNavItem(
                    icon: Icons.menu_rounded,
                    label: s.navMore,
                    index: 4,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem({
    required IconData icon,
    required String label,
    required int index,
  }) {
    final tokens = SoftGlassTokens.of(context);
    final isActive = _currentIndex == index;
    final activeColor = tokens.tealPrimary;
    const inactiveColor = AppColors.navInactive;

    return GestureDetector(
      onTap: () => _onTabSelected(index),
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: 58,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedContainer(
              duration: SanadMotion.reduceMotion(context)
                  ? Duration.zero
                  : SanadMotion.micro,
              curve: SanadMotion.calmOut,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: isActive
                    ? activeColor.withValues(alpha: 0.14)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                icon,
                size: 24,
                color: isActive ? activeColor : inactiveColor,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10,
                fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                color: isActive ? activeColor : inactiveColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Total unread messages for the current user across therapist + support
  /// chats. Drives the red badge on the floating message button.
  int _unreadMessageCount() {
    final userId = ref.watch(authProvider).user?.uid;
    if (userId == null) return 0;

    final therapistUnread =
        ref.watch(userUnreadCountProvider(userId)).valueOrNull ?? 0;
    final supportUnread =
        ref.watch(supportUnreadCountProvider(userId)).valueOrNull ?? 0;
    return therapistUnread + supportUnread;
  }

  Widget _buildFloatingMessageButton() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tokens = SoftGlassTokens.of(context);
    final isActive = _currentIndex == 2;
    final unreadCount = _unreadMessageCount();

    return GestureDetector(
      onTap: () => _onTabSelected(2),
      behavior: HitTestBehavior.opaque,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          AnimatedContainer(
            duration: SanadMotion.reduceMotion(context)
                ? Duration.zero
                : SanadMotion.micro,
            curve: SanadMotion.calmOut,
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [tokens.tealPrimary, tokens.tealDeep],
              ),
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: tokens.tealPrimary.withValues(
                    alpha: isActive ? 0.42 : 0.26,
                  ),
                  offset: const Offset(0, 4),
                  blurRadius: isActive ? 16 : 12,
                ),
              ],
              border: Border.all(
                color: tokens.glassHighlight,
                width: 2.2,
              ),
            ),
            child: Icon(
              isActive
                  ? Icons.chat_bubble_rounded
                  : Icons.chat_bubble_outline_rounded,
              size: 24,
              color: Colors.white,
            ),
          ),
          if (unreadCount > 0)
            Positioned(
              top: -3,
              right: -3,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5),
                constraints: const BoxConstraints(
                  minWidth: 19,
                  minHeight: 19,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFEF4444),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isDark ? const Color(0xFF14222B) : Colors.white,
                    width: 2,
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  unreadCount > 9 ? '9+' : '$unreadCount',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    height: 1,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
