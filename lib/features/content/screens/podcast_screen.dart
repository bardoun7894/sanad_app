import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/l10n/language_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/empty_state_widget.dart';
import '../../../core/widgets/error_state_widget.dart';
import '../../../core/widgets/loading_state_widget.dart';
import '../../../core/widgets/sanad_glass_background.dart';
import '../models/content_models.dart';
import '../providers/content_provider.dart';
import 'content_detail_screen.dart';

class PodcastScreen extends ConsumerWidget {
  const PodcastScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final s = ref.watch(stringsProvider);
    final podcastsAsync = ref.watch(podcastProvider);

    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(
          s.podcast,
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
          child: podcastsAsync.when(
            loading: () => LoadingStateWidget(message: s.loadingContent),
            error: (e, _) => ErrorStateWidget(
              message: s.errorLoadingData,
              retryLabel: s.retry,
              onRetry: () => ref.invalidate(podcastProvider),
            ),
            data: (episodes) {
              if (episodes.isEmpty) {
                return EmptyStateWidget(
                  icon: Icons.podcasts_rounded,
                  message: s.noContentYet,
                  description: s.contentComingSoon,
                  iconColor: const Color(0xFFE11D48),
                );
              }
              return RefreshIndicator(
                color: const Color(0xFFE11D48),
                onRefresh: () async => ref.invalidate(podcastProvider),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    if (constraints.maxWidth >= 760) {
                      return GridView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          mainAxisSpacing: 14,
                          crossAxisSpacing: 14,
                          mainAxisExtent: 128,
                        ),
                        itemCount: episodes.length,
                        itemBuilder: (context, index) => _PodcastEpisodeCard(
                          item: episodes[index],
                          isDark: isDark,
                          onTap: () => _openEpisode(context, episodes[index]),
                        ),
                      );
                    }
                    return ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                      itemCount: episodes.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (context, index) => _PodcastEpisodeCard(
                        item: episodes[index],
                        isDark: isDark,
                        onTap: () => _openEpisode(context, episodes[index]),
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

  void _openEpisode(BuildContext context, ContentItem item) {
    if (item.contentUrl != null && item.contentUrl!.isNotEmpty) {
      _launchUrl(item.contentUrl!);
    } else {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => ContentDetailScreen(item: item)),
      );
    }
  }

  Future<void> _launchUrl(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }
}

class _PodcastEpisodeCard extends StatelessWidget {
  final ContentItem item;
  final bool isDark;
  final VoidCallback onTap;

  const _PodcastEpisodeCard({
    required this.item,
    required this.isDark,
    required this.onTap,
  });

  static const _accent = Color(0xFFE11D48);

  @override
  Widget build(BuildContext context) {
    final hasThumbnail =
        item.thumbnailUrl != null && item.thumbnailUrl!.isNotEmpty;
    final categoryLabel = item.localizedCategory(context);
    final durationLabel = item.localizedDuration(context);
    final description = item
        .localizedDescription(context)
        .replaceAll(RegExp(r'<[^>]*>'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Ink(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: AlignmentDirectional.topStart,
              end: AlignmentDirectional.bottomEnd,
              colors: isDark
                  ? const [Color(0xFF1D2432), Color(0xFF131924)]
                  : const [Color(0xFFFFFFFF), Color(0xFFFFF5F7)],
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: _accent.withValues(alpha: isDark ? 0.28 : 0.16),
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: isDark
                    ? Colors.black.withValues(alpha: 0.32)
                    : const Color(0xFF9F1239).withValues(alpha: 0.07),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: isDark
                        ? const [Color(0xFF4C1D30), Color(0xFF281421)]
                        : const [Color(0xFFFFE4E8), Color(0xFFFEE2E2)],
                  ),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: _accent.withValues(alpha: 0.2),
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(15),
                  child: hasThumbnail
                      ? Image.network(
                          item.thumbnailUrl!,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => _fallbackArt(),
                        )
                      : _fallbackArt(),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (categoryLabel.isNotEmpty || durationLabel.isNotEmpty)
                      Row(
                        children: [
                          if (categoryLabel.isNotEmpty)
                            Flexible(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2.5,
                                ),
                                decoration: BoxDecoration(
                                  color: _accent.withValues(
                                    alpha: isDark ? 0.22 : 0.1,
                                  ),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  categoryLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: isDark
                                        ? const Color(0xFFFDA4AF)
                                        : const Color(0xFFBE123C),
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          if (categoryLabel.isNotEmpty &&
                              durationLabel.isNotEmpty)
                            const SizedBox(width: 6),
                          if (durationLabel.isNotEmpty)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.schedule_rounded,
                                  size: 11,
                                  color: isDark
                                      ? Colors.white54
                                      : const Color(0xFF64748B),
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  durationLabel,
                                  style: TextStyle(
                                    color: isDark
                                        ? Colors.white70
                                        : const Color(0xFF64748B),
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    const SizedBox(height: 5),
                    Text(
                      item.localizedTitle(context),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.headingSmall.copyWith(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: isDark ? Colors.white : const Color(0xFF0C222D),
                        height: 1.25,
                      ),
                    ),
                    if (description.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        description,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.bodySmall.copyWith(
                          color: isDark
                              ? const Color(0xFFA6BCC8)
                              : const Color(0xFF536E7A),
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFFF43F5E), Color(0xFFBE123C)],
                  ),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: _accent.withValues(alpha: 0.3),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.play_arrow_rounded,
                  color: Colors.white,
                  size: 24,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _fallbackArt() => const Center(
        child: Icon(
          Icons.graphic_eq_rounded,
          color: _accent,
          size: 30,
        ),
      );
}
