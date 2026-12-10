import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:intl/intl.dart';

import '../../../core/l10n/language_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/glass_card.dart';
import '../../mood/models/mood_enums.dart';
import '../models/journal_entry.dart';

/// List row for a single journal entry (Soft-Glass, zero-emoji).
class JournalEntryCard extends ConsumerWidget {
  final JournalEntry entry;
  final VoidCallback onTap;
  final String localeCode;

  const JournalEntryCard({
    super.key,
    required this.entry,
    required this.onTap,
    this.localeCode = 'ar',
  });

  /// Strip common markdown markers for a clean preview snippet.
  String get _preview {
    var t = entry.body
        .replaceAll(RegExp(r'[*_#>`~-]'), '')
        .replaceAll(RegExp(r'<[^>]+>'), '')
        .trim();
    t = t.replaceAll(RegExp(r'\s+'), ' ');
    return t;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final s = ref.watch(stringsProvider);
    final dateStr = DateFormat.MMMd(localeCode).format(entry.createdAt);

    return Padding(
      padding: const EdgeInsets.only(bottom: AppTheme.spacingMd),
      child: GlassCard(
        onTap: onTap,
        padding: const EdgeInsets.all(AppTheme.spacingLg),
        borderRadius: 20,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (entry.mood != null) ...[
                  Container(
                    width: 30,
                    height: 30,
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: MoodTypeExtension.backgroundColor(entry.mood!)
                          .withValues(alpha: isDark ? 0.22 : 0.7),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: SvgPicture.asset(
                      MoodTypeExtension.svgAsset(entry.mood!),
                      width: 22,
                      height: 22,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    MoodTypeExtension.localizedLabel(entry.mood!, s),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: isDark ? Colors.white70 : AppColors.textSecondary,
                    ),
                  ),
                ],
                const Spacer(),
                Text(
                  dateStr,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppTheme.spacingSm),
            Text(
              _preview.isEmpty ? '—' : _preview,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14,
                height: 1.45,
                color: isDark ? Colors.white : AppColors.textPrimary,
              ),
            ),
            if (entry.tags.isNotEmpty) ...[
              const SizedBox(height: AppTheme.spacingMd),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: entry.tags
                    .map(
                      (t) => Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '#$t',
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
