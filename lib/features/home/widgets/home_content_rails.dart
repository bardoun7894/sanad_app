import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/language_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../routes/app_routes.dart';
import '../../content/models/content_models.dart';
import '../../content/providers/content_provider.dart';
import '../../content/providers/youtube_provider.dart';
import '../../content/screens/content_detail_screen.dart';
import 'home_content_cards.dart';

/// Renders the Home screen's horizontal Blog, Podcast, and Sanad Tube discovery rails.
class HomeContentRails extends ConsumerWidget {
  final bool isDark;
  final void Function(BuildContext context, ContentItem content) onOpenContent;

  const HomeContentRails({
    super.key,
    required this.isDark,
    required this.onOpenContent,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final isArabic = ref.watch(languageProvider).language == AppLanguage.arabic;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ─── Blog Section ─────────────────────────────────
        HomeContentSectionHeader(
          icon: Icons.article_rounded,
          iconColor: const Color(0xFFD97706),
          title: s.blog,
          viewAllLabel: s.viewAll,
          onViewAll: () => context.push(AppRoutes.blog),
          isDark: isDark,
        ),
        ref.watch(blogProvider).when(
              data: (articles) {
                if (articles.isEmpty) return const SizedBox.shrink();
                final preview = articles.take(4).toList();
                return SizedBox(
                  height: 214,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppTheme.spacingXl,
                    ),
                    itemCount: preview.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 12),
                    itemBuilder: (context, index) => HomeContentPreviewCard(
                      item: preview[index],
                      width: 248,
                      accentColor: const Color(0xFFD97706),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              ContentDetailScreen(item: preview[index]),
                        ),
                      ),
                      isDark: isDark,
                    ),
                  ),
                );
              },
              loading: () => const SizedBox(
                height: 214,
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (_, __) => const SizedBox.shrink(),
            ),

        const SizedBox(height: AppTheme.spacing2xl),

        // ─── Podcast Section ──────────────────────────────
        HomeContentSectionHeader(
          icon: Icons.podcasts_rounded,
          iconColor: const Color(0xFFE11D48),
          title: s.podcast,
          viewAllLabel: s.viewAll,
          onViewAll: () => context.push(AppRoutes.sanadPodcast),
          isDark: isDark,
        ),
        ref.watch(sanadPodcastProvider).when(
              data: (podcasts) {
                if (podcasts.isEmpty) return const SizedBox.shrink();
                final preview = podcasts.take(4).toList();
                return SizedBox(
                  height: 196,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppTheme.spacingXl,
                    ),
                    itemCount: preview.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 12),
                    itemBuilder: (context, index) => HomeContentPreviewCard(
                      item: preview[index],
                      width: 224,
                      accentColor: const Color(0xFFE11D48),
                      showPlayIcon: true,
                      onTap: () => onOpenContent(context, preview[index]),
                      isDark: isDark,
                    ),
                  ),
                );
              },
              loading: () => const SizedBox(
                height: 196,
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (_, __) => const SizedBox.shrink(),
            ),

        const SizedBox(height: AppTheme.spacing2xl),

        // ─── Sanad Tube Section ───────────────────────────
        HomeContentSectionHeader(
          icon: Icons.play_circle_rounded,
          iconColor: AppColors.primary,
          title: isArabic ? 'سند تيوب' : 'Sanad Tube',
          viewAllLabel: s.viewAll,
          onViewAll: () => context.push(AppRoutes.sanadTube),
          isDark: isDark,
        ),
        ref.watch(sanadTubeProvider).when(
              data: (videos) {
                if (videos.isEmpty) return const SizedBox.shrink();
                final preview = videos.take(4).toList();
                return SizedBox(
                  height: 204,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppTheme.spacingXl,
                    ),
                    itemCount: preview.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 12),
                    itemBuilder: (context, index) => HomeContentPreviewCard(
                      item: preview[index],
                      width: 242,
                      accentColor: AppColors.primary,
                      onTap: () => onOpenContent(context, preview[index]),
                      isDark: isDark,
                      showPlayIcon: true,
                    ),
                  ),
                );
              },
              loading: () => const SizedBox(
                height: 204,
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (_, __) => const SizedBox.shrink(),
            ),
      ],
    );
  }
}
