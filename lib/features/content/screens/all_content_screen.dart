import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/language_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/empty_state_widget.dart';
import '../../../core/widgets/error_state_widget.dart';
import '../../../core/widgets/loading_state_widget.dart';
import '../../../core/widgets/sanad_glass_background.dart';
import '../models/content_models.dart';
import 'content_detail_screen.dart';
import 'youtube_player_screen.dart';

class AllContentScreen extends ConsumerWidget {
  final String title;
  final IconData icon;
  final Color iconColor;
  final FutureProvider<List<ContentItem>> provider;
  final bool isYouTube;
  final bool showPlayIcon;

  const AllContentScreen({
    super.key,
    required this.title,
    required this.icon,
    required this.iconColor,
    required this.provider,
    this.isYouTube = false,
    this.showPlayIcon = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final s = ref.watch(stringsProvider);
    final itemsAsync = ref.watch(provider);

    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: iconColor, size: 21),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.displayMedium.copyWith(
                  color: isDark ? Colors.white : AppColors.textPrimary,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      body: SanadGlassBackground(
        child: SafeArea(
          child: itemsAsync.when(
            loading: () => LoadingStateWidget(message: s.loadingContent),
            error: (e, _) => ErrorStateWidget(
              message: s.errorLoadingData,
              retryLabel: s.retry,
              onRetry: () => ref.invalidate(provider),
            ),
            data: (items) {
              if (items.isEmpty) {
                return EmptyStateWidget(
                  icon: icon,
                  message: s.noContentYet,
                  description: s.contentComingSoon,
                  iconColor: iconColor,
                );
              }
              return RefreshIndicator(
                color: iconColor,
                onRefresh: () async => ref.invalidate(provider),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final width = constraints.maxWidth;
                    if (width >= 680) {
                      final cols = width >= 1040 ? 3 : 2;
                      return GridView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: cols,
                          mainAxisSpacing: 16,
                          crossAxisSpacing: 16,
                          mainAxisExtent: 306,
                        ),
                        itemCount: items.length,
                        itemBuilder: (context, index) => _AllContentCard(
                          item: items[index],
                          isDark: isDark,
                          icon: icon,
                          iconColor: iconColor,
                          showPlayIcon: showPlayIcon,
                          onTap: () => _openItem(context, items[index]),
                        ),
                      );
                    }
                    return ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                      itemCount: items.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 14),
                      itemBuilder: (context, index) => _AllContentCard(
                        item: items[index],
                        isDark: isDark,
                        icon: icon,
                        iconColor: iconColor,
                        showPlayIcon: showPlayIcon,
                        onTap: () => _openItem(context, items[index]),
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

  void _openItem(BuildContext context, ContentItem item) {
    if (isYouTube || item.isYouTubeVideo) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => YouTubePlayerScreen(content: item)),
      );
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ContentDetailScreen(item: item)),
    );
  }
}

class _AllContentCard extends StatelessWidget {
  final ContentItem item;
  final bool isDark;
  final IconData icon;
  final Color iconColor;
  final bool showPlayIcon;
  final VoidCallback onTap;

  const _AllContentCard({
    required this.item,
    required this.isDark,
    required this.icon,
    required this.iconColor,
    required this.showPlayIcon,
    required this.onTap,
  });

  String _cleanExcerpt(BuildContext context) {
    final raw = item.localizedDescription(context);
    if (raw.isEmpty) return '';
    return raw
        .replaceAll(RegExp(r'<[^>]*>'), ' ')
        .replaceAll(RegExp(r'[#*_`~>\[\]]'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  String _formatLocalizedDate(BuildContext context, DateTime date) {
    final lang = Localizations.maybeLocaleOf(context)?.languageCode ?? 'ar';
    if (lang.startsWith('en')) {
      const months = [
        '',
        'Jan',
        'Feb',
        'Mar',
        'Apr',
        'May',
        'Jun',
        'Jul',
        'Aug',
        'Sep',
        'Oct',
        'Nov',
        'Dec',
      ];
      return '${months[date.month]} ${date.day}, ${date.year}';
    }
    if (lang.startsWith('fr')) {
      const months = [
        '',
        'janv.',
        'févr.',
        'mars',
        'avr.',
        'mai',
        'juin',
        'juil.',
        'août',
        'sept.',
        'oct.',
        'nov.',
        'déc.',
      ];
      return '${date.day} ${months[date.month]} ${date.year}';
    }
    const monthsAr = [
      '',
      'يناير',
      'فبراير',
      'مارس',
      'أبريل',
      'مايو',
      'يونيو',
      'يوليو',
      'أغسطس',
      'سبتمبر',
      'أكتوبر',
      'نوفمبر',
      'ديسمبر',
    ];
    return '${date.day} ${monthsAr[date.month]} ${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    final hasThumb = item.thumbnailUrl != null && item.thumbnailUrl!.isNotEmpty;
    final categoryLabel = item.localizedCategory(context);
    final durationLabel = item.localizedDuration(context);
    final excerpt = _cleanExcerpt(context);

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
                  ? const [Color(0xFF172934), Color(0xFF101D26)]
                  : const [Color(0xFFFFFFFF), Color(0xFFF3FAFC)],
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: AppColors.primary.withValues(alpha: isDark ? 0.28 : 0.16),
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: isDark
                    ? Colors.black.withValues(alpha: 0.34)
                    : const Color(0xFF0C5A67).withValues(alpha: 0.08),
                blurRadius: 18,
                offset: const Offset(0, 7),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(19),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: 164,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (hasThumb)
                        Image.network(
                          item.thumbnailUrl!,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => _placeholder(),
                        )
                      else
                        _placeholder(),
                      Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        height: 48,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.black.withValues(alpha: 0.34),
                                Colors.transparent,
                              ],
                            ),
                          ),
                        ),
                      ),
                      if (showPlayIcon)
                        Center(
                          child: Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.56),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.78),
                                width: 1.6,
                              ),
                            ),
                            child: const Icon(
                              Icons.play_arrow_rounded,
                              color: Colors.white,
                              size: 28,
                            ),
                          ),
                        ),
                      if (categoryLabel.isNotEmpty)
                        PositionedDirectional(
                          top: 10,
                          start: 10,
                          end: durationLabel.isNotEmpty ? 74 : 10,
                          child: Align(
                            alignment: AlignmentDirectional.topStart,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? const Color(0xFF0F222C)
                                        .withValues(alpha: 0.88)
                                    : Colors.white.withValues(alpha: 0.94),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                categoryLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: isDark
                                      ? const Color(0xFF7AD7E6)
                                      : const Color(0xFF0C5A67),
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ),
                      if (durationLabel.isNotEmpty)
                        PositionedDirectional(
                          top: 10,
                          end: 10,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF0C222D)
                                  .withValues(alpha: 0.74),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.schedule_rounded,
                                  size: 11,
                                  color: Colors.white70,
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  durationLabel,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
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
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 13),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.localizedTitle(context),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.headingSmall.copyWith(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: isDark ? Colors.white : const Color(0xFF0C222D),
                          height: 1.28,
                        ),
                      ),
                      if (excerpt.isNotEmpty) ...[
                        const SizedBox(height: 5),
                        Text(
                          excerpt,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.bodySmall.copyWith(
                            color: isDark
                                ? const Color(0xFFA6BCC8)
                                : const Color(0xFF536E7A),
                            fontSize: 12,
                            height: 1.38,
                          ),
                        ),
                      ],
                      if (item.createdAt != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          _formatLocalizedDate(context, item.createdAt!),
                          style: AppTypography.caption.copyWith(
                            color: isDark
                                ? Colors.white54
                                : const Color(0xFF64748B),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _placeholder() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? const [Color(0xFF1B3442), Color(0xFF102029)]
              : [
                  iconColor.withValues(alpha: 0.14),
                  AppColors.primary.withValues(alpha: 0.06),
                ],
        ),
      ),
      child: Center(
        child: Icon(
          showPlayIcon ? Icons.play_circle_outline_rounded : icon,
          size: 38,
          color: iconColor.withValues(alpha: 0.45),
        ),
      ),
    );
  }
}
