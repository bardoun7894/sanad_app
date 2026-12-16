import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/language_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../routes/app_routes.dart';
import '../models/musaid_models.dart';
import '../providers/musaid_provider.dart';

/// Stage 1 Home Card («مساعد سند») placed directly beneath MoodSelector.
/// Per Mohaned's final design (02-home-before-after-final.png):
/// - NO mascot on the Home card (mascot appears inside Musaid Sanad only).
/// - Clean calm teal/sky card with title, question, rounded input prompt,
///   3 admin-configurable quick-tap suggestion chips (0 AI cost), and privacy line.
class MusaidSanadHomeCard extends ConsumerWidget {
  const MusaidSanadHomeCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config =
        ref.watch(musaidConfigProvider).valueOrNull ?? MusaidConfig.defaults();
    if (!config.enabled) return const SizedBox.shrink();

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isAr = ref.watch(languageProvider).language == AppLanguage.arabic;

    final activeById = {
      for (final s in config.suggestions)
        if (s.isActive) s.id: s,
    };
    final quickPills = <MusaidSuggestion>[];
    for (final id in config.homeSuggestionIds) {
      final found = activeById[id];
      if (found != null) quickPills.add(found);
      if (quickPills.length == 3) break;
    }
    if (quickPills.length < 3) {
      for (final s in config.suggestions.where((e) => e.isActive)) {
        if (!quickPills.any((q) => q.id == s.id)) {
          quickPills.add(s);
        }
        if (quickPills.length == 3) break;
      }
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppTheme.spacingXl),
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
            colors: isDark
                ? const [Color(0xFF13262E), Color(0xFF16202A)]
                : const [Color(0xFFECF9F8), Color(0xFFF3F8FF)],
          ),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: isDark
                ? const Color(0xFF1F4E54)
                : const Color(0xFFBEE5E3),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF0EA5A4).withValues(alpha: isDark ? 0.14 : 0.09),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header row (no mascot here per final client layout)
            Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: const Color(0xFF0EA5A4).withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: const Icon(
                    Icons.assistant_navigation,
                    color: Color(0xFF0EA5A4),
                    size: 19,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        config.title(isAr),
                        style: AppTypography.labelLarge.copyWith(
                          color: isDark
                              ? const Color(0xFF5EEAD4)
                              : const Color(0xFF0F766E),
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        config.question(isAr),
                        style: AppTypography.headingSmall.copyWith(
                          color: isDark ? Colors.white : const Color(0xFF0F172A),
                          fontWeight: FontWeight.w800,
                          fontSize: 16.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 14),

            // Tappable rounded prompt input leading to Stage 2
            Material(
              color: isDark ? const Color(0xFF0F1B22) : Colors.white,
              borderRadius: BorderRadius.circular(16),
              child: InkWell(
                key: const ValueKey('musaid_home_input_trigger'),
                borderRadius: BorderRadius.circular(16),
                onTap: () => context.push(AppRoutes.musaidSanad),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 13,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isDark
                          ? const Color(0xFF28434A)
                          : const Color(0xFFD3E7E6),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          config.placeholder(isAr),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.bodyMedium.copyWith(
                            color: isDark
                                ? const Color(0xFF94A3B8)
                                : const Color(0xFF64748B),
                            fontSize: 13.5,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          isAr ? 'ابدأ' : 'Start',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            if (quickPills.isNotEmpty) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: quickPills.map((suggestion) {
                  return InkWell(
                    key: ValueKey('musaid_home_chip_${suggestion.id}'),
                    borderRadius: BorderRadius.circular(999),
                    onTap: () => context.push(
                      AppRoutes.musaidSanad,
                      extra: {'suggestionId': suggestion.id},
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.06)
                            : Colors.white.withValues(alpha: 0.9),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: isDark
                              ? const Color(0xFF2A4A50)
                              : const Color(0xFFCCE4E3),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            MusaidStepLibrary.iconFor(suggestion.iconName),
                            size: 14,
                            color: const Color(0xFF0EA5A4),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            suggestion.title(isAr),
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: isDark
                                  ? Colors.white.withValues(alpha: 0.92)
                                  : const Color(0xFF1E293B),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],

            const SizedBox(height: 12),

            // Reassuring privacy line
            Row(
              children: [
                Icon(
                  Icons.lock_outline_rounded,
                  size: 13,
                  color: isDark
                      ? const Color(0xFF94A3B8)
                      : const Color(0xFF64748B),
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    config.privacyLine(isAr),
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: isDark
                          ? const Color(0xFF94A3B8)
                          : const Color(0xFF64748B),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
