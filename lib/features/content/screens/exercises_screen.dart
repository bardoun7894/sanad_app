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
import '../providers/content_provider.dart';
import 'content_detail_screen.dart';

class ExercisesScreen extends ConsumerWidget {
  const ExercisesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final s = ref.watch(stringsProvider);
    final exercisesAsync = ref.watch(exercisesProvider);

    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(
          s.exercises,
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
          child: exercisesAsync.when(
            loading: () => LoadingStateWidget(message: s.loadingContent),
            error: (e, _) => ErrorStateWidget(
              message: s.errorLoadingData,
              retryLabel: s.retry,
              onRetry: () => ref.invalidate(exercisesProvider),
            ),
            data: (exercises) {
              if (exercises.isEmpty) {
                return EmptyStateWidget(
                  icon: Icons.self_improvement_rounded,
                  message: s.noContentYet,
                  description: s.contentComingSoon,
                  iconColor: const Color(0xFF0E9F6E),
                );
              }
              return RefreshIndicator(
                color: const Color(0xFF0E9F6E),
                onRefresh: () async => ref.invalidate(exercisesProvider),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final width = constraints.maxWidth;
                    final crossAxisCount = width >= 960
                        ? 4
                        : (width >= 620 ? 3 : 2);
                    final mainAxisExtent = width >= 620 ? 302.0 : 284.0;

                    return GridView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: crossAxisCount,
                        mainAxisSpacing: 14,
                        crossAxisSpacing: 14,
                        mainAxisExtent: mainAxisExtent,
                      ),
                      itemCount: exercises.length,
                      itemBuilder: (context, index) => _ExerciseGridCard(
                        item: exercises[index],
                        isDark: isDark,
                        ctaLabel:
                            ref.watch(languageProvider).language ==
                                AppLanguage.arabic
                            ? 'ابدأ التمرين'
                            : 'Start Exercise',
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                ContentDetailScreen(item: exercises[index]),
                          ),
                        ),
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

class _ExerciseGridCard extends StatelessWidget {
  final ContentItem item;
  final bool isDark;
  final String ctaLabel;
  final VoidCallback onTap;

  const _ExerciseGridCard({
    required this.item,
    required this.isDark,
    required this.ctaLabel,
    required this.onTap,
  });

  static const _accent = Color(0xFF0D9488);

  String _cleanExcerpt(BuildContext context) {
    final raw = item.localizedDescription(context);
    if (raw.isEmpty) return '';
    return raw
        .replaceAll(RegExp(r'<[^>]*>'), ' ')
        .replaceAll(RegExp(r'[#*_`~>\[\]]'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  @override
  Widget build(BuildContext context) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final hasThumbnail =
        item.thumbnailUrl != null && item.thumbnailUrl!.isNotEmpty;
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
                  ? const [Color(0xFF15292E), Color(0xFF0F1E22)]
                  : const [Color(0xFFFFFFFF), Color(0xFFF2FAF8)],
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: _accent.withValues(alpha: isDark ? 0.3 : 0.18),
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: isDark
                    ? Colors.black.withValues(alpha: 0.34)
                    : const Color(0xFF0D6E64).withValues(alpha: 0.08),
                blurRadius: 18,
                offset: const Offset(0, 7),
              ),
              if (!isDark)
                BoxShadow(
                  color: const Color(0xFF0D6E64).withValues(alpha: 0.03),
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
                SizedBox(
                  height: 126,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (hasThumbnail)
                        Image.network(
                          item.thumbnailUrl!,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => _buildPlaceholder(),
                        )
                      else
                        _buildPlaceholder(),
                      Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        height: 46,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.black.withValues(alpha: 0.32),
                                Colors.transparent,
                              ],
                            ),
                          ),
                        ),
                      ),
                      if (categoryLabel.isNotEmpty)
                        PositionedDirectional(
                          top: 9,
                          start: 9,
                          end: durationLabel.isNotEmpty ? 66 : 9,
                          child: Align(
                            alignment: AlignmentDirectional.topStart,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3.5,
                              ),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? const Color(0xFF0E2326)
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
                                      ? const Color(0xFF5EEAD4)
                                      : const Color(0xFF0F766E),
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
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
                              vertical: 3.5,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF0C222D)
                                  .withValues(alpha: 0.72),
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
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.localizedTitle(context),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.headingSmall.copyWith(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: isDark
                                ? Colors.white
                                : const Color(0xFF0C222D),
                            height: 1.28,
                          ),
                        ),
                        if (excerpt.isNotEmpty) ...[
                          const SizedBox(height: 5),
                          Expanded(
                            child: Text(
                              excerpt,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.bodySmall.copyWith(
                                fontSize: 11.5,
                                color: isDark
                                    ? const Color(0xFFA6BCC8)
                                    : const Color(0xFF536E7A),
                                height: 1.38,
                              ),
                            ),
                          ),
                        ] else
                          const Spacer(),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.only(top: 8),
                          decoration: BoxDecoration(
                            border: Border(
                              top: BorderSide(
                                color: _accent.withValues(
                                  alpha: isDark ? 0.2 : 0.12,
                                ),
                              ),
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  ctaLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.labelSmall.copyWith(
                                    color: isDark
                                        ? const Color(0xFF5EEAD4)
                                        : const Color(0xFF0F766E),
                                    fontWeight: FontWeight.w700,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ),
                              Container(
                                width: 24,
                                height: 24,
                                decoration: BoxDecoration(
                                  color: _accent.withValues(
                                    alpha: isDark ? 0.24 : 0.12,
                                  ),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  isRtl
                                      ? Icons.arrow_back_rounded
                                      : Icons.arrow_forward_rounded,
                                  size: 13,
                                  color: isDark
                                      ? const Color(0xFF5EEAD4)
                                      : const Color(0xFF0F766E),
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

  Widget _buildPlaceholder() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? const [Color(0xFF173D3C), Color(0xFF0F2225)]
              : const [Color(0xFFDDF5F0), Color(0xFFEAF8F6)],
        ),
      ),
      child: Center(
        child: Icon(
          Icons.self_improvement_rounded,
          size: 36,
          color: _accent.withValues(alpha: 0.45),
        ),
      ),
    );
  }
}
