import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../models/mood_enums.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/soft_glass_tokens.dart';
import '../models/mood_entry.dart';

import '../../../core/l10n/language_provider.dart';

class MoodHistoryList extends StatelessWidget {
  final List<MoodEntry> entries;
  final Function(MoodEntry)? onEntryTap;
  final S strings;

  const MoodHistoryList({
    super.key,
    required this.entries,
    this.onEntryTap,
    required this.strings,
  });

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) {
      return _EmptyState(strings: strings);
    }

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: entries.length,
      itemBuilder: (context, index) {
        return _MoodHistoryItem(
          entry: entries[index],
          onTap: onEntryTap != null ? () => onEntryTap!(entries[index]) : null,
          strings: strings,
        );
      },
    );
  }
}

class _MoodHistoryItem extends StatelessWidget {
  final MoodEntry entry;
  final VoidCallback? onTap;
  final S strings;

  const _MoodHistoryItem({
    required this.entry,
    this.onTap,
    required this.strings,
  });

  String _formatDate(DateTime date, S s) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final entryDate = DateTime(date.year, date.month, date.day);

    if (entryDate == today) {
      return s.today;
    } else if (entryDate == yesterday) {
      return s.yesterday;
    } else {
      return DateFormat('EEEE, MMM d').format(date);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tokens = SoftGlassTokens.of(context);
    final moodColor = MoodTypeExtension.backgroundColor(entry.mood);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: tokens.glassSurface,
          borderRadius: BorderRadius.circular(AppTheme.radiusXl),
          border: Border.all(color: tokens.glassBorder, width: 1.2),
          boxShadow: [
            BoxShadow(
              color: tokens.glassShadow,
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            // Soft-Glass Mood SVG badge
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: isDark ? moodColor.withValues(alpha: 0.28) : moodColor,
                shape: BoxShape.circle,
              ),
              child: Center(
                child: SvgPicture.asset(
                  MoodTypeExtension.svgAsset(entry.mood),
                  width: 26,
                  height: 26,
                ),
              ),
            ),
            const SizedBox(width: 16),

            // Date and note
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        _formatDate(entry.date, strings),
                        style: AppTypography.labelLarge.copyWith(
                          color: isDark
                              ? Colors.white
                              : const Color(0xFF0F2933),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        DateFormat('h:mm a').format(entry.date),
                        style: AppTypography.caption.copyWith(
                          color: isDark
                              ? Colors.white60
                              : const Color(0xFF56707A),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    entry.note ??
                        MoodMetadata.getLabel(entry.mood, strings: strings),
                    style: AppTypography.bodySmall.copyWith(
                      color: isDark ? Colors.white70 : const Color(0xFF56707A),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),

            // Arrow icon
            const SizedBox(width: 8),
            Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: isDark ? Colors.white54 : const Color(0xFF56707A),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final S strings;
  const _EmptyState({required this.strings});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: isDark
                  ? AppColors.primary.withValues(alpha: 0.2)
                  : AppColors.softBlue,
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.mood_rounded, size: 40, color: AppColors.primary),
          ),
          const SizedBox(height: 16),
          Text(
            strings.noMoodEntries,
            style: AppTypography.headingSmall.copyWith(
              color: isDark ? Colors.white : AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            strings.startTracking,
            style: AppTypography.bodySmall.copyWith(color: AppColors.textMuted),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
