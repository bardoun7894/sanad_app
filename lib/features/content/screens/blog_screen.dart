import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/soft_glass_tokens.dart';
import '../../../core/services/sanad_sound_service.dart';
import '../../../core/l10n/language_provider.dart';
import '../models/content_models.dart';
import '../providers/content_provider.dart';
import 'content_detail_screen.dart';
import '../../../core/widgets/sanad_glass_background.dart';
import '../../../core/widgets/loading_state_widget.dart';
import '../../../core/widgets/error_state_widget.dart';
import '../../../core/widgets/empty_state_widget.dart';

class BlogScreen extends ConsumerWidget {
  const BlogScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final s = ref.watch(stringsProvider);
    final articlesAsync = ref.watch(blogProvider);

    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(
          s.blog,
          style: AppTypography.displayMedium.copyWith(
            color: isDark ? Colors.white : AppColors.textPrimary,
            fontSize: 20,
            fontWeight: FontWeight.w800,
          ),
        ),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      body: SanadGlassBackground(
        child: SafeArea(
          child: articlesAsync.when(
            loading: () => LoadingStateWidget(message: s.loadingContent),
            error: (e, _) => ErrorStateWidget(
              message: s.errorLoadingData,
              retryLabel: s.retry,
              onRetry: () => ref.invalidate(blogProvider),
            ),
            data: (articles) {
              if (articles.isEmpty) {
                return RefreshIndicator(
                  onRefresh: () async => ref.invalidate(blogProvider),
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      SizedBox(
                        height: MediaQuery.of(context).size.height * 0.7,
                        child: EmptyStateWidget(
                          icon: Icons.article_outlined,
                          message: s.noContentYet,
                          description: s.contentComingSoon,
                          iconColor: AppColors.primary,
                        ),
                      ),
                    ],
                  ),
                );
              }
              return RefreshIndicator(
                color: AppColors.primary,
                onRefresh: () async => ref.invalidate(blogProvider),
                child: GridView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 14,
                    crossAxisSpacing: 14,
                    childAspectRatio: 0.70,
                  ),
                  itemCount: articles.length,
                  itemBuilder: (context, index) => _buildArticleCard(
                    context,
                    ref,
                    articles[index],
                    isDark,
                    s,
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildArticleCard(
    BuildContext context,
    WidgetRef ref,
    ContentItem item,
    bool isDark,
    dynamic s,
  ) {
    final tokens = SoftGlassTokens.of(context);
    final categoryLabel = item.localizedCategory(context);

    return GestureDetector(
      onTap: () {
        ref.read(sanadSoundServiceProvider).play(SanadSoundCue.tap);
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => ContentDetailScreen(item: item)),
        );
      },
      child: Container(
        decoration: BoxDecoration(
          color: tokens.glassSurfaceElevated,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: tokens.glassBorder, width: 1.2),
          boxShadow: [
            BoxShadow(
              color: tokens.glassShadow,
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 3,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (item.thumbnailUrl != null &&
                      item.thumbnailUrl!.isNotEmpty)
                    Image.network(
                      item.thumbnailUrl!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => _buildPlaceholder(isDark),
                    )
                  else
                    _buildPlaceholder(isDark),
                  Positioned(
                    bottom: 0,
                    left: 0,
                    right: 0,
                    child: Container(
                      height: 44,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            tokens.glassSurfaceElevated.withValues(alpha: 0.92),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              flex: 2,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 8,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (categoryLabel.isNotEmpty) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: tokens.tealPrimary.withValues(
                            alpha: isDark ? 0.22 : 0.12,
                          ),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: tokens.tealPrimary.withValues(alpha: 0.25),
                          ),
                        ),
                        child: Text(
                          categoryLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: tokens.tealPrimary,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(height: 5),
                    ],
                    Flexible(
                      child: Text(
                        item.localizedTitle(context),
                        style: AppTypography.headingSmall.copyWith(
                          fontSize: 13,
                          height: 1.3,
                          color: isDark ? Colors.white : AppColors.textPrimary,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      s.readMore,
                      style: AppTypography.bodySmall.copyWith(
                        color: tokens.tealPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPlaceholder(bool isDark) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? [const Color(0xFF1E3A5F), const Color(0xFF14222B)]
              : [
                  AppColors.primary.withValues(alpha: 0.12),
                  AppColors.primary.withValues(alpha: 0.04),
                ],
        ),
      ),
      child: Center(
        child: Icon(
          Icons.article_outlined,
          size: 32,
          color: isDark
              ? Colors.white.withValues(alpha: 0.24)
              : AppColors.primary.withValues(alpha: 0.35),
        ),
      ),
    );
  }
}
