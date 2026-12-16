import 'dart:async';
import 'package:flutter/material.dart';
import '../mood/models/mood_enums.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/soft_glass_tokens.dart';
import '../../core/widgets/sanad_glass_background.dart';
import '../../core/l10n/language_provider.dart';
import '../../core/providers/system_settings_provider.dart';
import '../../core/services/soft_update_service.dart';
import '../../core/widgets/login_prompt.dart';
import '../../routes/app_routes.dart';
import '../auth/providers/auth_provider.dart';
import '../subscription/providers/subscription_provider.dart';
import '../subscription/providers/feature_gating_provider.dart';
import '../subscription/models/subscription_status.dart';
import '../mood/widgets/mood_selector.dart';
import '../mood/widgets/log_mood_sheet.dart';
import '../mood/providers/mood_tracker_provider.dart';
import '../profile/providers/profile_provider.dart';
import '../content/models/content_models.dart';
import '../content/screens/content_detail_screen.dart';
import '../content/screens/youtube_player_screen.dart';
import '../notifications/providers/notification_provider.dart';
import 'providers/home_provider.dart';
import 'providers/recommendation_provider.dart';
import 'widgets/recommendation_card.dart';

import '../../core/widgets/loading_state_widget.dart';
import 'widgets/greeting_header.dart';
import 'widgets/profile_progress_card.dart';
import 'widgets/progress_insights_row.dart';
import 'widgets/daily_quote_card.dart';
import 'widgets/daily_challenge_card.dart';
import 'widgets/home_assigned_therapist_cta.dart';
import 'widgets/home_content_cards.dart';
import 'widgets/home_content_rails.dart';
import 'widgets/home_prompts.dart';
import '../reels/widgets/home_reels_strip.dart';
import '../musaid_sanad/providers/musaid_provider.dart';
import '../musaid_sanad/widgets/musaid_home_card.dart';
import '../musaid_sanad/widgets/musaid_post_mood_card.dart';
import 'widgets/promo_carousel.dart';
import '../subscription/services/subscription_nudge_service.dart';
import '../subscription/providers/nudge_recommendation_provider.dart';
import '../subscription/widgets/subscription_nudge_sheet.dart';
import '../engagement/providers/streak_provider.dart';
import '../engagement/widgets/achievement_unlocked_sheet.dart';
import '../engagement/models/achievement.dart';
import '../gamification/providers/monthly_gamification_provider.dart';
import '../gamification/widgets/monthly_celebration_modal.dart';

// Simple state provider for selected mood
final selectedMoodProvider = StateProvider<MoodType?>((ref) => null);

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen>
    with WidgetsBindingObserver {
  Timer? _profileCompletionPromptTimer;
  Timer? _nudgeTimer;
  bool _hasShownExpirationPrompt = false;
  bool _isNudgeVisible = false;
  bool _hasShownMonthlyCelebration = false;
  final SubscriptionNudgeService _nudgeService = SubscriptionNudgeService();
  final GlobalKey _walletHeaderKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _nudgeService.ensureFirstSeenRecorded();
    _startProfileCompletionTimer();
    _startNudgeTimer();
    // Enforce a MANDATORY, blocking update when the store has a newer build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      SoftUpdateService.enforceMandatoryUpdate(
          context, ref.read(stringsProvider));
      _maybeShowMonthlyCelebration();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _profileCompletionPromptTimer?.cancel();
    _nudgeTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Re-engagement: nudge the user on return to the app (value-gated & cooldown-capped).
    if (state == AppLifecycleState.resumed) {
      _maybeShowNudge();
      _maybeShowMonthlyCelebration();
    }
  }

  Future<void> _maybeShowMonthlyCelebration() async {
    if (!mounted || _hasShownMonthlyCelebration) return;
    final gamification = ref.read(monthlyGamificationProvider);
    final summary = gamification.summary;
    if (!summary.hasPendingCelebration) return;
    final pendingMonth = summary.pendingCelebrationMonth!;
    final badge = gamification.badges
        .where((b) => b.yearMonth == pendingMonth)
        .firstOrNull;
    _hasShownMonthlyCelebration = true;
    await showMonthlyCelebrationModal(
      context: context,
      ref: ref,
      tier: summary.pendingCelebrationTier,
      yearMonth: pendingMonth,
      completedDays: badge?.completedDays ?? summary.currentMonthCompleted,
      totalDays: badge?.totalDays ?? summary.currentMonthTotalDays,
    );
  }

  /// Personalized subscription nudge, 15 minutes into the session.
  void _startNudgeTimer() {
    _nudgeTimer = Timer(const Duration(minutes: 15), _maybeShowNudge);
  }

  /// Show the personalized subscription nudge only after the user has
  /// experienced real value (mood log or challenge engagement) and the
  /// initial grace / 24h cooldown windows have elapsed.
  Future<void> _maybeShowNudge() async {
    if (!mounted || _isNudgeVisible) return;
    if (ref.read(isPremiumProvider)) return;
    if (ref.read(isSubscriptionLoadingProvider)) return;

    final moodState = ref.read(moodTrackerProvider);
    final gamification = ref.read(monthlyGamificationProvider);
    final streak = ref.read(streakProvider);
    final hasEarnedValue = moodState.entries.isNotEmpty ||
        moodState.todayEntry != null ||
        gamification.todayLog != null ||
        gamification.summary.currentMonthCompleted > 0 ||
        streak.currentStreak > 0;

    final canShow = await _nudgeService.canShowNudge(
      hasEarnedValue: hasEarnedValue,
    );
    if (!canShow || !mounted || _isNudgeVisible) return;

    final rec = ref.read(nudgeRecommendationProvider);
    _isNudgeVisible = true;
    await _nudgeService.markShown();
    await showSubscriptionNudge(context, ref, rec);
    if (mounted) _isNudgeVisible = false;
  }

  void _startProfileCompletionTimer() {
    // Wait 2 minutes before prompting the user
    _profileCompletionPromptTimer = Timer(const Duration(minutes: 2), () {
      if (!mounted) return;
      final authState = ref.read(authProvider);
      final user = authState.user;

      if (user != null &&
          !user.isGuest &&
          user.profileCompletionPercentage < 1.0) {
        _showProfileCompletionPrompt();
      }
    });
  }

  void _showProfileCompletionPrompt() {
    showHomeProfileCompletionPrompt(context, ref.read(stringsProvider));
  }

  void _showAchievementIfUnlocked(List<String>? newAchievements) {
    if (newAchievements == null || newAchievements.isEmpty || !mounted) return;

    // Show the first new achievement
    final achievementId = newAchievements.first;
    final achievement = AchievementDefinitions.getById(
      achievementId,
      isUnlocked: true,
    );
    if (achievement != null) {
      AchievementUnlockedSheet.show(context, achievement);
    }
  }

  Future<void> _handleMoodSelected(MoodType mood) async {
    final authState = ref.read(authProvider);
    final s = ref.read(stringsProvider);

    // Check if user is authenticated and not a guest
    final isGuest = authState.user?.isGuest ?? false;
    if (!authState.isAuthenticated || isGuest) {
      // Show login prompt for guests
      final shouldLogin = await showLoginPrompt(
        context,
        feature: s.moodTrackingTools,
        description: s.loginToTrackMood,
      );

      if (shouldLogin == true && mounted) {
        context.push(AppRoutes.login);
      }
      return;
    }

    // User is authenticated - show log mood sheet
    if (mounted) {
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (context) => LogMoodSheet(
          initialMood: mood,
          onSave: (selectedMood, note) async {
            // Save state
            ref.read(selectedMoodProvider.notifier).state = selectedMood;

            // Log to provider
            await ref
                .read(moodTrackerProvider.notifier)
                .logMood(selectedMood, note: note);

            // Update streak
            await ref.read(streakProvider.notifier).recordMoodLog();

            // Show dismissible Musaid Sanad post-mood card at most once per day per mood
            final musaidService = ref.read(musaidServiceProvider);
            final canShowPostMood = await musaidService.shouldShowPostMoodCard(
              selectedMood.name,
            );
            if (canShowPostMood) {
              await musaidService.markPostMoodCardShown(selectedMood.name);
              ref.read(musaidPostMoodPromptProvider.notifier).state =
                  selectedMood;
            }

            // Success feedback is handled inside the sheet animation
          },
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    // Listen for subscription expiration
    ref.listen(subscriptionStatusProvider, (previous, current) {
      if (!_hasShownExpirationPrompt &&
          current.state == SubscriptionState.expired) {
        _hasShownExpirationPrompt = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            _showExpirationPrompt();
          }
        });
      }
    });

    final selectedMood = ref.watch(selectedMoodProvider) ??
        ref.watch(moodTrackerProvider).todayEntry?.mood;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final s = ref.watch(stringsProvider);
    final isPremium = ref.watch(isPremiumProvider);

    final dailyQuoteAsync = ref.watch(dailyQuoteProvider);
    final systemSettings =
        ref.watch(systemSettingsProvider).valueOrNull ?? const SystemSettings();

    // Get current user and profile data
    final currentUser = ref.watch(currentUserProvider);
    final profileState = ref.watch(profileProvider);
    final userProfile = profileState.user;

    // Get display name with fallback chain
    String? emailPrefix;
    final email = currentUser?.email;
    if (email != null) {
      emailPrefix = email.split('@').first;
    }
    final userName =
        userProfile?.name ??
        currentUser?.displayName ??
        emailPrefix ??
        s.guestUser;
    final avatarUrl = userProfile?.avatarUrl ?? currentUser?.photoUrl;

    // Get notifications and mood state
    final notificationCount = ref.watch(unreadNotificationCountProvider);

    final tokens = SoftGlassTokens.of(context);
    return Scaffold(
      backgroundColor: tokens.canvasBase,
      body: SanadGlassBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
              // Enhanced Header with time-based greeting, streak, and labeled 3D actions
              GreetingHeader(
                userName: userName,
                avatarUrl: avatarUrl,
                notificationCount: notificationCount,
                onNotificationTap: () => context.push(AppRoutes.notifications),
                onJournalTap: () => context.push(AppRoutes.journal),
                onWalletTap: () => context.push(AppRoutes.wallet),
                walletIconKey: _walletHeaderKey,
                onAvatarTap: () => context.push(AppRoutes.profile),
                isPremium: isPremium,
                subscriptionTier: ref.watch(subscriptionTierProvider),
              ),

              if (currentUser != null &&
                  currentUser.profileCompletionPercentage < 1.0 &&
                  !currentUser.isGuest)
                ProfileProgressCard(
                  progress: currentUser.profileCompletionPercentage,
                  onDismiss:
                      null, // Keep it persistent for now to ensure they complete it
                ),

              // Assigned-therapist CTA — single-line link surfacing the
              // user's therapist on the home screen so admin-assigned
              // patients can reach the chat in one tap.
              if (currentUser != null &&
                  (currentUser.assignedTherapistId ?? '').isNotEmpty) ...[
                const SizedBox(height: AppTheme.spacingMd),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppTheme.spacingXl,
                  ),
                  child: HomeAssignedTherapistCta(
                    therapistId: currentUser.assignedTherapistId!,
                    cachedName: currentUser.assignedTherapistName ?? '',
                    userId: currentUser.uid,
                    isDark: isDark,
                  ),
                ),
              ],

              const SizedBox(height: AppTheme.spacingXl),

              // Progress Insights Row (Moved to top for better engagement)
              const ProgressInsightsRow(),

              const SizedBox(height: AppTheme.spacing2xl),

              MoodSelector(
                selectedMood: selectedMood,
                onMoodSelected: _handleMoodSelected,
                onViewHistory: () => context.push(AppRoutes.moodTracker),
              ),

              // Post-mood dismissible follow-up card (at most once/day/mood)
              const MusaidPostMoodCard(),

              const SizedBox(height: AppTheme.spacingXl),

              // Musaid Sanad Stage 1 Card (controlled by Admin instant toggle)
              if (systemSettings.showMusaidHomeCard) ...[
                const MusaidSanadHomeCard(),
                const SizedBox(height: AppTheme.spacing2xl),
              ],

              // Daily Challenge Card
              DailyChallengeCard(
                walletTargetKey: _walletHeaderKey,
                onComplete: () {
                  // Check for new achievements after completing challenge
                  final streakData = ref.read(streakProvider);
                  _showAchievementIfUnlocked(
                    streakData.achievements.isNotEmpty
                        ? [streakData.achievements.last]
                        : null,
                  );
                },
              ),

              const SizedBox(height: AppTheme.spacing2xl),

              // Daily Quote Card (controlled by Admin instant toggle — hidden by default without deleting quotes/schedule)
              if (systemSettings.showDailyQuoteCard) ...[
                dailyQuoteAsync.when(
                  data: (quote) => quote != null
                      ? DailyQuoteCard(
                          quote: quote.localizedText(context),
                          author: quote.localizedAuthor(context),
                          onShareTap: () {
                            SharePlus.instance.share(
                              ShareParams(
                                text:
                                    '${quote.localizedText(context)}\n\n- ${quote.localizedAuthor(context)}\n\n${s.sharedViaSanad}',
                              ),
                            );
                          },
                        )
                      : const SizedBox.shrink(),
                  loading: () => const LoadingStateWidget(),
                  error: (error, stackTrace) => const SizedBox.shrink(),
                ),
                const SizedBox(height: AppTheme.spacing2xl),
              ],

              // Mood-Based Recommendations Section (اخترنا لك)
              HomeContentSectionHeader(
                icon: Icons.auto_awesome_rounded,
                iconColor: AppColors.primary,
                title: s.recommendedForYou,
                isDark: isDark,
              ),

              const SizedBox(height: AppTheme.spacingSm),

              // Mood-Based Recommendations — one article + one exercise,
              // redrawn on each rotation window.
              ref
                  .watch(moodBasedRecommendationsProvider)
                  .when(
                    // Keep the current cards on screen while the next rotation
                    // resolves, otherwise the row blinks a spinner every 10
                    // minutes.
                    skipLoadingOnReload: true,
                    data: (recommendations) {
                      if (recommendations.isEmpty) {
                        return const SizedBox.shrink();
                      }
                      return Column(
                        children: recommendations
                            .map(
                              (content) => RecommendationCard(
                                content: content,
                                onTap: () =>
                                    _showContentDetail(context, content),
                              ),
                            )
                            .toList(),
                      );
                    },
                    loading: () => const LoadingStateWidget(),
                    error: (error, stackTrace) => const SizedBox.shrink(),
                  ),

              const SizedBox(height: AppTheme.spacing2xl),

              // Specialist booking card (moved here to replace Upcoming Sessions card per Spec 013)
              HomeBookTherapistCard(
                title: s.bookSpecialistTitle,
                subtitle: s.bookSpecialistSubtitle,
                buttonText: s.bookSession,
                isDark: isDark,
                onTap: () => context.push(AppRoutes.therapists),
              ),

              const SizedBox(height: AppTheme.spacing2xl),

              // Sanad Reels Featured Soft-Glass Section (leads Media Discovery)
              const HomeReelsStrip(),

              const SizedBox(height: AppTheme.spacing2xl),

              // Blog, Podcast & Sanad Tube Horizontal Discovery Rails
              HomeContentRails(
                isDark: isDark,
                onOpenContent: _showContentDetail,
              ),

              const SizedBox(height: AppTheme.spacing2xl),

              // Featured promo/ads carousel — therapist ads + premium upsell.
              const PromoCarousel(),

              const SizedBox(height: 100.0),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showContentDetail(BuildContext context, ContentItem content) {
    // For YouTube content, open in-app player (with external fallback in app bar)
    if (content.isYouTubeVideo) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => YouTubePlayerScreen(content: content),
        ),
      );
      return;
    }

    // Navigate to full content detail page for all other content
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ContentDetailScreen(item: content)),
    );
  }

  void _showExpirationPrompt() {
    if (!mounted) return;
    showHomeSubscriptionExpiredDialog(
      context,
      strings: ref.read(stringsProvider),
      isArabic: ref.read(languageProvider).language == AppLanguage.arabic,
    );
  }
}
