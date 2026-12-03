import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../content/models/content_models.dart';

export 'home_book_therapist_card.dart';

/// Editorial section header with tinted icon badge, title, and optional View All pill.
class HomeContentSectionHeader extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final VoidCallback? onViewAll;
  final String? viewAllLabel;
  final bool isDark;

  const HomeContentSectionHeader({
    super.key,
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.isDark,
    this.onViewAll,
    this.viewAllLabel,
  });

  @override
  Widget build(BuildContext context) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppTheme.spacingXl,
        0,
        AppTheme.spacingXl,
        AppTheme.spacingMd,
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: isDark ? 0.18 : 0.11),
              borderRadius: BorderRadius.circular(13),
              border: Border.all(
                color: iconColor.withValues(alpha: isDark ? 0.3 : 0.2),
              ),
            ),
            child: Center(child: Icon(icon, color: iconColor, size: 20)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.headingMedium.copyWith(
                fontSize: 16.5,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.15,
                color: isDark ? Colors.white : const Color(0xFF0C222D),
              ),
            ),
          ),
          if (onViewAll != null && (viewAllLabel ?? '').isNotEmpty) ...[
            const SizedBox(width: 8),
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: onViewAll,
                borderRadius: BorderRadius.circular(999),
                child: Ink(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(
                      alpha: isDark ? 0.18 : 0.09,
                    ),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: AppColors.primary.withValues(
                        alpha: isDark ? 0.3 : 0.16,
                      ),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        viewAllLabel!,
                        style: AppTypography.labelSmall.copyWith(
                          color: isDark
                              ? const Color(0xFF7AD7E6)
                              : const Color(0xFF0E768A),
                          fontWeight: FontWeight.w700,
                          fontSize: 11.5,
                        ),
                      ),
                      const SizedBox(width: 3),
                      Icon(
                        isRtl
                            ? Icons.chevron_left_rounded
                            : Icons.chevron_right_rounded,
                        size: 15,
                        color: isDark
                            ? const Color(0xFF7AD7E6)
                            : const Color(0xFF0E768A),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Editorial horizontal preview card used in Home's Blog, Podcast & Sanad Tube rails.
class HomeContentPreviewCard extends StatelessWidget {
  final ContentItem item;
  final double width;
  final VoidCallback onTap;
  final bool isDark;
  final bool showPlayIcon;
  final Color accentColor;

  const HomeContentPreviewCard({
    super.key,
    required this.item,
    required this.width,
    required this.onTap,
    required this.isDark,
    this.showPlayIcon = false,
    this.accentColor = AppColors.primary,
  });

  @override
  Widget build(BuildContext context) {
    final categoryLabel = item.localizedCategory(context);
    final durationLabel = item.localizedDuration(context);
    final hasThumbnail =
        item.thumbnailUrl != null && item.thumbnailUrl!.isNotEmpty;

    return SizedBox(
      width: width,
      child: Material(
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
                      : const Color(0xFF0C5A67).withValues(alpha: 0.07),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
                if (!isDark)
                  BoxShadow(
                    color: const Color(0xFF0C5A67).withValues(alpha: 0.03),
                    blurRadius: 3,
                    offset: const Offset(0, 1),
                  ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(19),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    flex: 11,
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
                        if (showPlayIcon)
                          Center(
                            child: Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.56),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.72),
                                  width: 1.5,
                                ),
                              ),
                              child: const Icon(
                                Icons.play_arrow_rounded,
                                color: Colors.white,
                                size: 24,
                              ),
                            ),
                          ),
                        if (categoryLabel.isNotEmpty)
                          PositionedDirectional(
                            top: 8,
                            start: 8,
                            end: durationLabel.isNotEmpty ? 68 : 8,
                            child: Align(
                              alignment: AlignmentDirectional.topStart,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3.5,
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
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        if (durationLabel.isNotEmpty)
                          PositionedDirectional(
                            top: 8,
                            end: 8,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 3.5,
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
                    flex: 7,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 9, 12, 10),
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: Text(
                          item.localizedTitle(context),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.labelLarge.copyWith(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: isDark
                                ? Colors.white
                                : const Color(0xFF0C222D),
                            height: 1.28,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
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
              ? [const Color(0xFF1D3947), const Color(0xFF10222C)]
              : [
                  accentColor.withValues(alpha: 0.14),
                  AppColors.primary.withValues(alpha: 0.06),
                ],
        ),
      ),
      child: Center(
        child: Icon(
          showPlayIcon ? Icons.play_circle_outline_rounded : Icons.article_outlined,
          size: 32,
          color: isDark
              ? Colors.white.withValues(alpha: 0.3)
              : accentColor.withValues(alpha: 0.48),
        ),
      ),
    );
  }
}
