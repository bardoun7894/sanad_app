import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/config/store_profile.dart';
import '../../core/l10n/language_provider.dart';
import '../../core/services/sanad_sound_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_typography.dart';
import '../../core/theme/sanad_motion.dart';
import '../../core/theme/soft_glass_tokens.dart';
import '../../core/widgets/empty_state_widget.dart';
import '../../core/widgets/error_state_widget.dart';
import '../../core/widgets/glass_card.dart';
import '../../core/widgets/loading_state_widget.dart';
import '../../core/widgets/login_prompt.dart';
import '../../core/widgets/sanad_glass_background.dart';
import '../../core/widgets/sanad_segmented_pill.dart';
import '../../routes/app_routes.dart';
import '../auth/providers/auth_provider.dart';
import '../gamification/providers/monthly_gamification_provider.dart';
import '../gamification/widgets/badge_avatar_frame.dart';
import 'blocked_users_screen.dart';
import 'models/post.dart';
import 'providers/community_provider.dart';
import 'providers/community_safety_provider.dart';
import 'repositories/community_repository.dart';
import 'services/community_safety_service.dart';
import 'widgets/create_post_sheet.dart';
import 'widgets/post_card.dart';
import 'widgets/post_card_interactions.dart';
import 'widgets/post_comments_sheet.dart';

// Search query provider
final communitySearchQueryProvider = StateProvider<String>((ref) => '');

class CommunityScreen extends ConsumerStatefulWidget {
  final String? initialPostId;
  final String? initialTab;

  const CommunityScreen({
    super.key,
    this.initialPostId,
    this.initialTab,
  });

  @override
  ConsumerState<CommunityScreen> createState() => _CommunityScreenState();
}

class _CommunityScreenState extends ConsumerState<CommunityScreen> {
  final ScrollController _peopleScrollController = ScrollController();
  final ScrollController _officialScrollController = ScrollController();
  final ValueNotifier<String?> _activeReactionPickerPostId =
      ValueNotifier<String?>(null);
  late final PageController _pageController;
  String? _handledDeepLinkPostId;

  void _dismissReactionPicker() {
    if (_activeReactionPickerPostId.value != null) {
      _activeReactionPickerPostId.value = null;
    }
  }

  CommunityFeedTab? _parseInitialTab(String? rawTab) {
    final normalized = rawTab?.trim().toLowerCase();
    if (normalized == 'official' || normalized == 'sanad_official') {
      return CommunityFeedTab.official;
    }
    if (normalized == 'people') {
      return CommunityFeedTab.people;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    final requestedTab = _parseInitialTab(widget.initialTab);
    final effectiveTab = requestedTab ?? ref.read(communityProvider).activeTab;
    final initialIndex = effectiveTab == CommunityFeedTab.official ? 1 : 0;
    _pageController = PageController(initialPage: initialIndex);
    _peopleScrollController.addListener(() => _onScroll(_peopleScrollController));
    _officialScrollController.addListener(
      () => _onScroll(_officialScrollController),
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (requestedTab != null &&
          ref.read(communityProvider).activeTab != requestedTab) {
        ref.read(communityProvider.notifier).setActiveTab(requestedTab);
      }
      final postId = widget.initialPostId?.trim();
      if (postId != null && postId.isNotEmpty) {
        _openDeepLinkedPost(postId);
      }
    });
  }

  @override
  void didUpdateWidget(covariant CommunityScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialTab != oldWidget.initialTab) {
      final requestedTab = _parseInitialTab(widget.initialTab);
      if (requestedTab != null) {
        final targetIndex = requestedTab == CommunityFeedTab.official ? 1 : 0;
        _switchTab(targetIndex);
      }
    }
    final postId = widget.initialPostId?.trim();
    if (postId != null &&
        postId.isNotEmpty &&
        postId != oldWidget.initialPostId?.trim()) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openDeepLinkedPost(postId);
      });
    }
  }

  Future<void> _openDeepLinkedPost(String postId) async {
    if (_handledDeepLinkPostId == postId) return;
    _handledDeepLinkPostId = postId;

    Post? target;
    final existingPosts = ref.read(communityProvider).posts;
    for (final post in existingPosts) {
      if (post.id == postId) {
        target = post;
        break;
      }
    }

    target ??= await ref.read(communityRepositoryProvider).getPostById(postId);
    if (!mounted || target == null) {
      if (_handledDeepLinkPostId == postId) {
        _handledDeepLinkPostId = null;
      }
      return;
    }

    final targetTabIndex = target.isOfficial ? 1 : 0;
    final targetTab = target.isOfficial
        ? CommunityFeedTab.official
        : CommunityFeedTab.people;
    if (ref.read(communityProvider).activeTab != targetTab) {
      ref.read(communityProvider.notifier).setActiveTab(targetTab);
    }
    if (_pageController.hasClients &&
        _pageController.page?.round() != targetTabIndex) {
      _pageController.animateToPage(
        targetTabIndex,
        duration: SanadMotion.standard,
        curve: SanadMotion.calmSpring,
      );
    }

    _dismissReactionPicker();
    await showPostCommentsSheet(context, target);
    if (mounted && _handledDeepLinkPostId == postId) {
      _handledDeepLinkPostId = null;
    }
  }

  @override
  void dispose() {
    _peopleScrollController.dispose();
    _officialScrollController.dispose();
    _activeReactionPickerPostId.dispose();
    _pageController.dispose();
    super.dispose();
  }

  void _onScroll(ScrollController controller) {
    _dismissReactionPicker();
    if (!controller.hasClients) return;
    if (controller.position.pixels >=
        controller.position.maxScrollExtent - 200) {
      final state = ref.read(communityProvider);
      if (state.hasMorePosts && !state.isLoadingMore) {
        ref.read(communityProvider.notifier).loadMorePosts();
      }
    }
  }

  void _switchTab(int index) {
    _dismissReactionPicker();
    final tab = index == 1 ? CommunityFeedTab.official : CommunityFeedTab.people;
    ref.read(communityProvider.notifier).setActiveTab(tab);
    ref.read(sanadSoundServiceProvider).play(SanadSoundCue.glide);
    HapticFeedback.selectionClick();
    if (_pageController.hasClients && _pageController.page?.round() != index) {
      _pageController.animateToPage(
        index,
        duration: SanadMotion.standard,
        curve: SanadMotion.calmSpring,
      );
    }
  }

  void _showSearchSheet(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final s = ref.read(stringsProvider);
    final searchController = TextEditingController(
      text: ref.read(communitySearchQueryProvider),
    );

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      barrierColor: kCommunitySheetBarrierColor,
      sheetAnimationStyle: kCommunitySheetAnimationStyle,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: isDark ? AppColors.surfaceDark : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white24 : Colors.black12,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                '${s.search} ${s.posts}',
                style: AppTypography.headingSmall.copyWith(
                  color: isDark ? Colors.white : AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: searchController,
                autofocus: true,
                decoration: InputDecoration(
                  hintText: '${s.search}...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.clear_rounded),
                    onPressed: () {
                      searchController.clear();
                      ref.read(communitySearchQueryProvider.notifier).state = '';
                    },
                  ),
                  filled: true,
                  fillColor: isDark ? Colors.white10 : Colors.grey[100],
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
                onChanged: (value) {
                  ref.read(communitySearchQueryProvider.notifier).state = value;
                },
                onSubmitted: (_) => Navigator.pop(ctx),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        searchController.clear();
                        ref.read(communitySearchQueryProvider.notifier).state =
                            '';
                        Navigator.pop(ctx);
                      },
                      child: Text(s.clearAll),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(ctx),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                      ),
                      child: Text(s.search),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showCreatePostSheet(BuildContext context) async {
    final authState = ref.read(authProvider);
    final s = ref.read(stringsProvider);

    if (!authState.isAuthenticated || (authState.user?.isGuest ?? false)) {
      final shouldLogin = await showLoginPrompt(
        context,
        feature: s.community,
        description: s.loginToPost,
      );
      if (shouldLogin == true && context.mounted) {
        context.push(AppRoutes.login);
      }
      return;
    }

    if (!await ensureCommunityTermsAccepted(context, ref)) return;
    if (!context.mounted) return;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      barrierColor: kCommunitySheetBarrierColor,
      sheetAnimationStyle: kCommunitySheetAnimationStyle,
      builder: (_) => CreatePostSheet(
        onPost: (content, category, isAnonymous) {
          ref
              .read(communityProvider.notifier)
              .addPost(content, category, isAnonymous: isAnonymous);
        },
      ),
    );
  }

  Future<void> _openComments(BuildContext context, Post post) async {
    final authState = ref.read(authProvider);
    if (authState.status != AuthStatus.authenticated) {
      final s = ref.read(stringsProvider);
      final allowed = await GuestGuard.checkAuth(
        context,
        ref,
        feature: s.commenting,
        description: s.loginToComment,
      );
      if (!allowed) return;
    }
    if (!context.mounted) return;
    _dismissReactionPicker();
    await showPostCommentsSheet(context, post);
  }

  List<Post> _applyVisibilityAndSearch(
    List<Post> source,
    String searchQuery,
    Set<String> blockedUsers,
    Set<String> hiddenPosts,
  ) {
    final visible = filterVisiblePosts(
      source,
      blockedUserIds: blockedUsers,
      hiddenPostIds: hiddenPosts,
    );
    if (searchQuery.isEmpty) return visible;
    return visible
        .where(
          (post) =>
              post.content.toLowerCase().contains(searchQuery) ||
              post.author.displayName.toLowerCase().contains(searchQuery),
        )
        .toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(communityProvider);
    final searchQuery = ref.watch(communitySearchQueryProvider).toLowerCase();
    final blockedUsers = ref.watch(blockedUserIdsProvider);
    final hiddenPosts = ref.watch(hiddenPostIdsProvider);
    final s = ref.watch(stringsProvider);
    final isArabic = ref.watch(languageProvider).language == AppLanguage.arabic;

    final peoplePosts = _applyVisibilityAndSearch(
      state.peoplePosts,
      searchQuery,
      blockedUsers,
      hiddenPosts,
    );
    final officialPosts = _applyVisibilityAndSearch(
      state.officialPosts,
      searchQuery,
      blockedUsers,
      hiddenPosts,
    );

    final activeIndex = state.activeTab == CommunityFeedTab.official ? 1 : 0;
    final peopleTabLabel = isArabic ? 'مشاركات الأعضاء' : 'Members';
    final officialTabLabel = isAppleCoachingBuild
        ? (isArabic ? 'من سند لايف كوتش' : 'From Sanad Coach')
        : (isArabic ? 'من سند ثيرابي' : 'From Sanad Therapy');

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SanadGlassBackground(
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              _CommunityHeader(
                strings: s,
                onSearch: () => _showSearchSheet(context),
                onBlockedUsers: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const BlockedUsersScreen()),
                ),
              ),

              // Dual-tab Soft-Glass pill switcher (People | From Sanad Therapy)
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 2, 18, 10),
                child: SanadSegmentedPill(
                  labels: [peopleTabLabel, officialTabLabel],
                  leadingIcons: const [
                    Icons.people_outline_rounded,
                    Icons.verified_rounded,
                  ],
                  selectedIndex: activeIndex,
                  onChanged: _switchTab,
                ),
              ),

              if (searchQuery.isNotEmpty)
                Container(
                  margin: const EdgeInsets.fromLTRB(18, 0, 18, 8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.search_rounded,
                        size: 16,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${s.search}: "$searchQuery"',
                          style: const TextStyle(
                            color: AppColors.primary,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      GestureDetector(
                        onTap: () =>
                            ref
                                    .read(communitySearchQueryProvider.notifier)
                                    .state =
                                '',
                        child: const Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: AppColors.primary,
                        ),
                      ),
                    ],
                  ),
                ),

              // Category filter row
              _CategoryFilter(
                strings: s,
                selectedCategory: state.selectedCategory,
                onCategorySelected: (category) {
                  ref.read(communityProvider.notifier).setCategory(category);
                },
              ),
              const SizedBox(height: 6),

              // Slideable dual-tab feeds (RTL-aware PageView)
              Expanded(
                child: PageView(
                  controller: _pageController,
                  onPageChanged: (index) {
                    _dismissReactionPicker();
                    final tab = index == 1
                        ? CommunityFeedTab.official
                        : CommunityFeedTab.people;
                    if (ref.read(communityProvider).activeTab != tab) {
                      ref.read(communityProvider.notifier).setActiveTab(tab);
                      ref.read(sanadSoundServiceProvider).play(
                        SanadSoundCue.glide,
                      );
                    }
                  },
                  children: [
                    _KeepAliveFeedTab(
                      child: _buildFeedList(
                        state: state,
                        posts: peoplePosts,
                        controller: _peopleScrollController,
                        isOfficialFeed: false,
                        s: s,
                        isArabic: isArabic,
                      ),
                    ),
                    _KeepAliveFeedTab(
                      child: _buildFeedList(
                        state: state,
                        posts: officialPosts,
                        controller: _officialScrollController,
                        isOfficialFeed: true,
                        s: s,
                        isArabic: isArabic,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: Padding(
        padding: const EdgeInsets.only(bottom: 92),
        child: IgnorePointer(
          ignoring: activeIndex != 0,
          child: AnimatedScale(
            scale: activeIndex == 0 ? 1.0 : 0.85,
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            child: AnimatedOpacity(
              opacity: activeIndex == 0 ? 1.0 : 0.0,
              duration: const Duration(milliseconds: 180),
              child: FloatingActionButton.extended(
                onPressed: () => _showCreatePostSheet(context),
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                elevation: 4,
                icon: const Icon(Icons.edit_rounded, size: 20),
                label: Text(
                  s.newPost,
                  style: AppTypography.buttonMedium.copyWith(
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFeedList({
    required CommunityState state,
    required List<Post> posts,
    required ScrollController controller,
    required bool isOfficialFeed,
    required S s,
    required bool isArabic,
  }) {
    if (state.isLoading && state.posts.isEmpty) {
      return LoadingStateWidget(message: s.loadingPosts);
    }

    if (state.error != null && state.posts.isEmpty) {
      return ErrorStateWidget(
        message: s.errorLoadingPosts,
        retryLabel: s.retry,
        onRetry: () => ref.read(communityProvider.notifier).refreshPosts(),
      );
    }

    final headerWidget = isOfficialFeed
        ? _OfficialFeedBanner(isArabic: isArabic)
        : _PeopleComposerCard(
            isArabic: isArabic,
            onTap: () => _showCreatePostSheet(context),
          );

    if (posts.isEmpty) {
      return RefreshIndicator(
        onRefresh: () async {
          ref.read(communityProvider.notifier).refreshPosts();
          await Future.delayed(const Duration(milliseconds: 450));
        },
        color: AppColors.primary,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          padding: const EdgeInsets.only(top: 10, bottom: 120),
          children: [
            headerWidget,
            const SizedBox(height: 28),
            EmptyStateWidget(
              icon: isOfficialFeed
                  ? Icons.verified_outlined
                  : Icons.people_outline_rounded,
              message: isOfficialFeed
                  ? (isArabic
                        ? 'لا توجد منشورات رسمية بعد'
                        : 'No official posts yet')
                  : s.noPosts,
              description: isOfficialFeed
                  ? (isArabic
                        ? 'ستظهر هنا النصائح والمنشورات الموثّقة من فريق سند'
                        : 'Verified guides and announcements from the Sanad team appear here.')
                  : s.beFirstShare,
              actionLabel: isOfficialFeed ? null : s.newPost,
              onAction: isOfficialFeed
                  ? null
                  : () => _showCreatePostSheet(context),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () async {
        ref.read(communityProvider.notifier).refreshPosts();
        await Future.delayed(const Duration(milliseconds: 450));
      },
      color: AppColors.primary,
      child: ListView.builder(
        key: PageStorageKey<String>(
          isOfficialFeed ? 'community_official_feed' : 'community_people_feed',
        ),
        controller: controller,
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: const EdgeInsets.only(top: 10, bottom: 120),
        itemCount: posts.length + 1 + (state.hasMorePosts ? 1 : 0),
        itemBuilder: (context, index) {
          if (index == 0) return headerWidget;
          final postIndex = index - 1;
          if (postIndex == posts.length) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.primary,
                  ),
                ),
              ),
            );
          }

          final post = posts[postIndex];
          return PostCard(
            key: ValueKey<String>(post.id),
            post: post,
            activeReactionPickerPostId: _activeReactionPickerPostId,
            onReaction: (type) {
              ref
                  .read(communityProvider.notifier)
                  .toggleReaction(post.id, type);
            },
            onBookmark: () {
              ref.read(communityProvider.notifier).toggleBookmark(post.id);
            },
            onComment: () => _openComments(context, post),
            onTap: () => _openComments(context, post),
          );
        },
      ),
    );
  }
}

class _KeepAliveFeedTab extends StatefulWidget {
  final Widget child;

  const _KeepAliveFeedTab({required this.child});

  @override
  State<_KeepAliveFeedTab> createState() => _KeepAliveFeedTabState();
}

class _KeepAliveFeedTabState extends State<_KeepAliveFeedTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

/// Facebook-style "What's on your mind?" text-only prompt card at top of People tab.
class _PeopleComposerCard extends ConsumerWidget {
  final bool isArabic;
  final VoidCallback onTap;

  const _PeopleComposerCard({required this.isArabic, required this.onTap});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tokens = SoftGlassTokens.of(context);
    final user = ref.watch(authProvider).user;
    final equippedTier = ref.watch(
      monthlyGamificationProvider.select((s) => s.summary.equippedBadgeTier),
    );
    final displayName = user?.displayName ?? '';
    final initial = displayName.isNotEmpty ? displayName[0].toUpperCase() : 'S';

    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 14),
      child: GestureDetector(
        onTap: onTap,
        child: GlassCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          borderRadius: 22,
          child: Row(
            children: [
              BadgeAvatarFrame(
                tier: equippedTier,
                size: 40,
                showClasp: false,
                child: CircleAvatar(
                  radius: 20,
                  backgroundColor: tokens.tealPrimary.withValues(alpha: 0.14),
                  backgroundImage:
                      (user?.photoUrl != null && user!.photoUrl!.isNotEmpty)
                      ? NetworkImage(user.photoUrl!)
                      : null,
                  child: (user?.photoUrl == null || user!.photoUrl!.isEmpty)
                      ? Text(
                          initial,
                          style: AppTypography.labelLarge.copyWith(
                            color: tokens.tealPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        )
                      : null,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.06)
                        : const Color(0xFF0F2933).withValues(alpha: 0.045),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: tokens.glassBorder),
                  ),
                  child: Text(
                    isArabic
                        ? 'شارك ما يدور في بالك...'
                        : "What's on your mind?",
                    style: AppTypography.bodySmall.copyWith(
                      color: isDark ? Colors.white70 : const Color(0xFF4F6B75),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                decoration: BoxDecoration(
                  color: tokens.tealPrimary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.text_fields_rounded,
                      size: 14,
                      color: tokens.tealPrimary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      isArabic ? 'نص' : 'Text',
                      style: AppTypography.caption.copyWith(
                        color: tokens.tealPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OfficialFeedBanner extends StatelessWidget {
  final bool isArabic;

  const _OfficialFeedBanner({required this.isArabic});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tokens = SoftGlassTokens.of(context);
    final brand = isAppleCoachingBuild
        ? (isArabic ? 'سند لايف كوتش' : 'Sanad Life Coach')
        : (isArabic ? 'سند ثيرابي' : 'Sanad Therapy');

    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 14),
      child: GlassCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        borderRadius: 20,
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                gradient: tokens.tealHeroGradient,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.verified_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isArabic ? 'منشورات $brand الرسمية' : 'Official $brand Feed',
                    style: AppTypography.labelLarge.copyWith(
                      color: isDark ? Colors.white : const Color(0xFF0F2933),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    isArabic
                        ? 'إرشادات موثّقة وتوجيهات مصورة يمكنك التعليق والتفاعل معها'
                        : 'Verified guides and visual updates you can react and comment on.',
                    style: AppTypography.caption.copyWith(
                      color: isDark ? Colors.white70 : const Color(0xFF4F6B75),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CommunityHeader extends StatelessWidget {
  final S strings;
  final VoidCallback onSearch;
  final VoidCallback onBlockedUsers;

  const _CommunityHeader({
    required this.strings,
    required this.onSearch,
    required this.onBlockedUsers,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canPop = Navigator.of(context).canPop();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      child: Row(
        children: [
          if (canPop)
            IconButton(
              onPressed: () => Navigator.of(context).pop(),
              icon: Icon(
                Icons.arrow_back_ios_rounded,
                size: 20,
                color: isDark ? Colors.white : const Color(0xFF0F2933),
              ),
            )
          else
            const SizedBox(width: 12),
          Expanded(
            child: Text(
              strings.community,
              style: AppTypography.headingMedium.copyWith(
                color: isDark ? Colors.white : const Color(0xFF0F2933),
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          IconButton(
            onPressed: onSearch,
            icon: Icon(
              Icons.search_rounded,
              color: isDark ? Colors.white : const Color(0xFF0F2933),
            ),
          ),
          PopupMenuButton<String>(
            icon: Icon(
              Icons.more_vert_rounded,
              color: isDark ? Colors.white : const Color(0xFF0F2933),
            ),
            onSelected: (_) => onBlockedUsers(),
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'blocked',
                child: Text(strings.blockedUsers),
              ),
            ],
          ),
          const SizedBox(width: 4),
        ],
      ),
    );
  }
}

class _CategoryFilter extends StatelessWidget {
  final PostCategory? selectedCategory;
  final Function(PostCategory?) onCategorySelected;
  final S strings;

  const _CategoryFilter({
    required this.selectedCategory,
    required this.onCategorySelected,
    required this.strings,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 18),
        children: [
          _FilterChip(
            label: strings.categoryAll,
            icon: Icons.grid_view_rounded,
            isSelected: selectedCategory == null,
            onTap: () => onCategorySelected(null),
            color: AppColors.primary,
            isDark: isDark,
          ),
          const SizedBox(width: 8),
          ...PostCategory.values.map((category) {
            return Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: _FilterChip(
                label: PostCategoryData.getLabel(category, strings: strings),
                icon: PostCategoryData.getIcon(category),
                isSelected: selectedCategory == category,
                onTap: () => onCategorySelected(category),
                color: PostCategoryData.getIconColor(category),
                isDark: isDark,
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;
  final Color color;
  final bool isDark;

  const _FilterChip({
    required this.label,
    required this.icon,
    required this.isSelected,
    required this.onTap,
    required this.color,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = SoftGlassTokens.of(context);
    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      child: AnimatedContainer(
        duration: SanadMotion.micro,
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected
              ? (isDark ? color.withValues(alpha: 0.35) : color)
              : tokens.glassSurface,
          borderRadius: BorderRadius.circular(AppTheme.radius2xl),
          border: Border.all(
            color: isSelected ? color : tokens.glassBorder,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 15,
              color: isSelected
                  ? Colors.white
                  : (isDark ? Colors.white70 : const Color(0xFF4F6B75)),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: AppTypography.labelSmall.copyWith(
                color: isSelected
                    ? Colors.white
                    : (isDark ? Colors.white70 : const Color(0xFF33505B)),
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
