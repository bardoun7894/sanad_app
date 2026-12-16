class AppRoutes {
  // Auth routes
  static const String login = '/auth/login';
  static const String signup = '/auth/signup';
  static const String forgotPassword = '/auth/forgot-password';
  static const String profileCompletion = '/auth/profile-completion';

  // App routes
  static const String splash = '/splash';
  static const String home = '/';
  static const String schedule = '/schedule';
  static const String add = '/add';
  static const String content = '/content';
  static const String profile = '/profile';
  static const String notifications = '/notifications';
  static const String chat = '/chat';
  static const String moodTracker = '/mood-tracker';
  static const String journal = '/journal';
  static const String journalNew = '/journal/new';
  static const String journalLock = '/journal/lock';
  static const String journalCapsule = '/journal/capsule';
  static const String journalInsights = '/journal/insights';
  static const String community = '/community';
  static const String therapists = '/therapists';
  static const String therapistProfile = '/therapist-profile';
  static const String therapySelection = '/therapy-selection';
  static const String psychologicalTests = '/psychological-tests';
  static const String psychTestItem = '/psychological-tests/item/:testId';
  static const String blog = '/blog';
  static const String podcast = '/podcast';
  static const String sanadTube = '/sanad-tube';
  static const String sanadPodcast = '/sanad-podcast';
  static const String exercises = '/exercises';
  static const String contentItem = '/content/item/:contentId';

  static String contentItemPath(String contentId) => '/content/item/$contentId';
  static String psychTestItemPath(String testId) =>
      '/psychological-tests/item/$testId';
  static const String bookings = '/bookings';
  static const String callHistory = '/call-history';

  // Static pages routes
  static const String privacyPolicy = '/privacy-policy';
  static const String termsOfService = '/terms-of-service';
  static const String knowYourRights = '/know-your-rights';
  static const String aboutSanad = '/about-sanad';
  static const String faqs = '/faqs';

  // AI / Insights & Gamification / Reels routes
  static const String musaidSanad = '/musaid-sanad';
  static const String insights = '/insights';
  static const String badges = '/badges';
  static const String wallet = '/wallet';
  static const String reels = '/reels';
  static const String adminPatientReports = '/admin/patients/reports';

  // Payment routes
  static const String subscription = '/subscription';
  static const String paymentMethod = '/payment-method';
  static const String googlePayPayment = '/google-pay-payment';
  static const String paypalPayment = '/paypal-payment';
  static const String cardPayment = '/card-payment';
  static const String freemiusPayment = '/freemius-payment';
  static const String bankTransfer = '/bank-transfer';
  static const String receiptUpload = '/receipt-upload';
  static const String paymentSuccess = '/payment-success';

  // Crisis routes
  static const String crisisResponse = '/crisis-response';

  // Maintenance route
  static const String maintenance = '/maintenance';

  // Force update route
  static const String forceUpdate = '/force-update';

  // Hybrid chat routes
  static const String hybridChat = '/chat/hybrid';

  // Admin routes
  static const String adminDashboard = '/admin/dashboard';
  static const String adminVerifications = '/admin/verifications';
  static const String adminDataManagement = '/admin/data-management';
  static const String adminCrisisAlerts = '/admin/crisis-alerts';
  static const String adminAiAnalytics = '/admin/ai-analytics';
  static const String adminMusaidSanad = '/admin/musaid-sanad';
  static const String adminNotifications = '/admin/notifications';
  static const String adminUserJourney = '/admin/user-journey';
  static const String adminSeasonalSplash = '/admin/cms/seasonal-splash';
  static const String adminSignupHealth = '/admin/signup-health';
  static const String adminMoods = '/admin/moods';

  // Therapist portal routes
  static const String therapistRegister = '/therapist/register';
  static const String therapistPending = '/therapist/pending';
  static const String therapistRejected = '/therapist/rejected';
  static const String therapistDashboard = '/therapist/dashboard';
  static const String therapistPatients = '/therapist/patients';
  static const String therapistPatientDetail = '/therapist/patient/:userId';
  static const String therapistProfileEdit = '/therapist/profile';
  static const String therapistAvailability = '/therapist/availability';
  static const String therapistBookings = '/therapist/bookings';
  static const String therapistBookingDetail = '/therapist/booking';
  static const String therapistMessages = '/therapist/messages';
  static const String therapistChatDetail = '/therapist/messages/:chatId';
  static const String therapistSettings = '/therapist/settings';
  static const String therapistReviews = '/therapist/reviews';

  // User chat routes
  static const String userSupportChat = '/chat/support';
  static const String userTherapistChat = '/chat/therapist/:chatId';

  // OTP verification route
  static const String otpVerification = '/otp-verification';

  // Review route
  static const String leaveReview = '/leave-review';

  // Public routes (accessible without login)
  static const List<String> publicRoutes = [
    splash,
    home,
    therapists,
    therapistProfile,
    community,
    reels,
    login,
    signup,
    forgotPassword,
    otpVerification,
    privacyPolicy,
    termsOfService,
    knowYourRights,
    aboutSanad,
    faqs,
    maintenance,
    forceUpdate,
  ];

  // Protected routes (require login)
  static const List<String> protectedRoutes = [
    chat,
    moodTracker,
    profile,
    notifications,
    subscription,
    paymentMethod,
    paypalPayment,
    freemiusPayment,
    bankTransfer,
    receiptUpload,
    paymentSuccess,
    adminVerifications,
    userSupportChat,
    userTherapistChat,
    insights,
    journal,
  ];

  // Therapist portal routes (require therapist role)
  static const List<String> therapistRoutes = [
    therapistRegister,
    therapistPending,
    therapistRejected,
    therapistDashboard,
    therapistProfileEdit,
    therapistAvailability,
    therapistBookings,
    therapistBookingDetail,
    therapistMessages,
    therapistChatDetail,
    therapistSettings,
    therapistReviews,
  ];

  /// Check if a route is public (accessible without login)
  static bool isPublicRoute(String path) {
    return publicRoutes.any(
      (route) => path == route || path.startsWith('/auth'),
    );
  }

  /// Check if a route is a therapist portal route
  static bool isTherapistRoute(String path) {
    return path.startsWith('/therapist/');
  }
}
