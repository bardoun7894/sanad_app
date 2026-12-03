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
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final width = constraints.maxWidth;
                    final crossAxisCount = width >= 960
                        ? 4
                        : (width >= 620 ? 3 : 2);
                    final mainAxisExtent = width >= 620 ? 306.0 : 286.0;

                    return GridView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: crossAxisCount,
                        mainAxisSpacing: 14,
                        crossAxisSpacing: 14,
                        mainAxisExtent: mainAxisExtent,
                      ),
                      itemCount: articles.length,
                      itemBuilder: (context, index) => _BlogArticleCard(
                        item: articles[index],
                        isDark: isDark,
                        readMoreLabel: s.readMore,
                        onTap: () {
                          ref
                              .read(sanadSoundServiceProvider)
                              .play(SanadSoundCue.tap);
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  ContentDetailScreen(item: articles[index]),
                            ),
                          );
                        },
                      ),
                    );
                  },
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _BlogArticleCard extends StatelessWidget {
  final ContentItem item;
  final bool isDark;
  final String readMoreLabel;
  final VoidCallback onTap;

  const _BlogArticleCard({
    required this.item,
    required this.isDark,
    required this.readMoreLabel,
    required this.onTap,
  });

  static String _plainExcerpt(String raw) {
    return raw
        .replaceAll(RegExp(r'<[^>]*>'), ' ')
        .replaceAll(RegExp(r'[#*_`~>\[\]]'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = SoftGlassTokens.of(context);
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final categoryLabel = item.localizedCategory(context);
    final durationLabel = item.localizedDuration(context);
    final excerpt = _plainExcerpt(item.localizedDescription(context));

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Ink(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: isDark
                  ? [const Color(0xFF1A2C37), const Color(0xFF14222B)]
                  : [Colors.white, const Color(0xFFF9FCFD)],
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isDark
                  ? tokens.glassBorder
                  : tokens.tealPrimary.withValues(alpha: 0.14),
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: isDark
                    ? Colors.black.withValues(alpha: 0.32)
                    : const Color(0xFF0C5A67).withValues(alpha: 0.07),
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
              if (!isDark)
                BoxShadow(
                  color: const Color(0xFF0C5A67).withValues(alpha: 0.03),
                  blurRadius: 4,
                  offset: const Offset(0, 1),
                ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(19),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Framed 16:10 editorial cover media with top badges
                SizedBox(
                  height: 128,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (item.thumbnailUrl != null &&
                          item.thumbnailUrl!.isNotEmpty)
                        Image.network(
                          item.thumbnailUrl!,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) =>
                              _buildPlaceholder(isDark),
                        )
                      else
                        _buildPlaceholder(isDark),
                      // Subtle top vignette for crisp pill legibility
                      Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        height: 52,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                const Color(0xFF0B222A).withValues(alpha: 0.42),
                                Colors.transparent,
                              ],
                            ),
                          ),
                        ),
                      ),
                      // Soft bottom edge blend into card body
                      Positioned(
                        bottom: 0,
                        left: 0,
                        right: 0,
                        height: 22,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.transparent,
                                (isDark
                                        ? const Color(0xFF1A2C37)
                                        : Colors.white)
                                    .withValues(alpha: 0.85),
                              ],
                            ),
                          ),
                        ),
                      ),
                      if (categoryLabel.isNotEmpty)
                        PositionedDirectional(
                          top: 9,
                          start: 9,
                          end: durationLabel.isNotEmpty ? 68 : 9,
                          child: Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? const Color(0xFF0F212B)
                                        .withValues(alpha: 0.84)
                                    : Colors.white.withValues(alpha: 0.94),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: tokens.tealPrimary
                                      .withValues(alpha: isDark ? 0.4 : 0.2),
                                ),
                              ),
                              child: Text(
                                categoryLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: isDark
                                      ? const Color(0xFF7AD7E6)
                                      : tokens.tealDeep,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.1,
                                ),
                              ),
                            ),
                          ),
                        ),
                      if (durationLabel.isNotEmpty)
                        PositionedDirectional(
                          top: 9,
                          end: 9,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color:
                                  const Color(0xFF0B222A).withValues(alpha: 0.72),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.schedule_rounded,
                                  size: 10,
                                  color: Colors.white70,
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  durationLabel,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),

                // Structured editorial body with pinned footer
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(13, 10, 13, 11),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.localizedTitle(context),
                          style: AppTypography.headingSmall.copyWith(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            height: 1.32,
                            color: isDark
                                ? Colors.white
                                : const Color(0xFF0F232E),
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (excerpt.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            excerpt,
                            style: AppTypography.bodySmall.copyWith(
                              fontSize: 11.5,
                              height: 1.4,
                              color: isDark
                                  ? const Color(0xFF9CB2BF)
                                  : const Color(0xFF5A6E7A),
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.only(top: 8),
                          decoration: BoxDecoration(
                            border: Border(
                              top: BorderSide(
                                color: isDark
                                    ? Colors.white.withValues(alpha: 0.08)
                                    : tokens.tealPrimary.withValues(alpha: 0.1),
                              ),
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  readMoreLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.labelSmall.copyWith(
                                    color: isDark
                                        ? const Color(0xFF5CCEE0)
                                        : tokens.tealDeep,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ),
                              Container(
                                width: 24,
                                height: 24,
                                decoration: BoxDecoration(
                                  color: tokens.tealPrimary.withValues(
                                    alpha: isDark ? 0.22 : 0.11,
                                  ),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  isRtl
                                      ? Icons.arrow_back_rounded
                                      : Icons.arrow_forward_rounded,
                                  size: 13,
                                  color: isDark
                                      ? const Color(0xFF5CCEE0)
                                      : tokens.tealDeep,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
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
              ? [const Color(0xFF1E3A4C), const Color(0xFF14222B)]
              : [
                  AppColors.primary.withValues(alpha: 0.14),
                  AppColors.primary.withValues(alpha: 0.05),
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
