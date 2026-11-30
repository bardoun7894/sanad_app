import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../core/l10n/language_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../mood/models/mood_enums.dart';

/// Horizontal row of selectable mood vector chips (all 6 canonical moods).
class MoodPickRow extends ConsumerWidget {
  final MoodType? selected;
  final ValueChanged<MoodType?> onChanged;

  const MoodPickRow({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: MoodTypeExtension.canonicalOrder.map((m) {
          final isSel = selected == m;
          final bg = MoodTypeExtension.backgroundColor(m);
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: GestureDetector(
              onTap: () => onChanged(isSel ? null : m),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: isSel ? bg : bg.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isSel ? AppColors.primary : Colors.transparent,
                    width: 2,
                  ),
                ),
                child: Row(
                  children: [
                    SvgPicture.asset(
                      MoodTypeExtension.svgAsset(m),
                      width: 22,
                      height: 22,
                    ),
                    if (isSel) ...[
                      const SizedBox(width: 6),
                      Text(
                        MoodTypeExtension.localizedLabel(m, s),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}
