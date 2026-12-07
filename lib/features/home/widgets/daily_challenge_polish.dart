import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../core/theme/app_typography.dart';
import 'daily_challenge_subwidgets.dart' show kChallengeGoldCoinAsset;
import 'home_card_motion.dart';

const _brand = Color(0xFF117A8D); // AppColors.primary
const _sand = Color(0xFFD6E9EE); // primary tint

/// Brand teal surface for the active daily challenge.
class ChallengeWarmSurface extends StatelessWidget {
  const ChallengeWarmSurface({
    super.key,
    required this.child,
    required this.isDark,
    this.highlight = false,
  });

  final Widget child;
  final bool isDark;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isDark
              ? const [Color(0xFF172934), Color(0xFF101D26)]
              : const [Color(0xFFFFFFFF), Color(0xFFEFF8FA)],
        ),
        border: Border.all(
          color: highlight
              ? const Color(0xFF117A8D).withValues(alpha: 0.7)
              : isDark
              ? _brand.withValues(alpha: 0.3)
              : _sand,
          width: highlight ? 1.4 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: isDark
                ? Colors.black.withValues(alpha: 0.35)
                : const Color(0xFF0C5A67).withValues(alpha: 0.08),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// Header: illustration + icon badge (unlock ring), eyebrow, title, day line,
/// and an animated month-progress bar with the coin tally chip.
class ChallengeHero extends StatelessWidget {
  const ChallengeHero({
    super.key,
    required this.progress,
    required this.accentColor,
    required this.icon,
    required this.eyebrow,
    required this.title,
    required this.subtitle,
    required this.completed,
    required this.total,
    required this.isDark,
    required this.isArabic,
    required this.onOpenBadges,
  });

  final double progress;
  final Color accentColor;
  final IconData icon;
  final String eyebrow;
  final String title;
  final String? subtitle;
  final int completed;
  final int total;
  final bool isDark;
  final bool isArabic;
  final VoidCallback onOpenBadges;

  @override
  Widget build(BuildContext context) {
    final strong = isDark ? Colors.white : const Color(0xFF0C222D);
    final soft = isDark ? Colors.white70 : const Color(0xFF5D7685);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            _thumb(),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    eyebrow,
                    style: AppTypography.caption.copyWith(
                      color: _brand,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    title,
                    style: AppTypography.labelLarge.copyWith(
                      color: strong,
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                      height: 1.3,
                    ),
                  ),
                  if (subtitle != null && subtitle!.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.caption.copyWith(color: soft),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Text(
              isArabic ? 'تقدّم الشهر' : 'Month progress',
              style: AppTypography.caption.copyWith(
                color: soft,
                fontWeight: FontWeight.w600,
              ),
            ),
            const Spacer(),
            InkWell(
              onTap: onOpenBadges,
              borderRadius: BorderRadius.circular(999),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: _brand.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SvgPicture.asset(
                      kChallengeGoldCoinAsset,
                      width: 13,
                      height: 13,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '$completed/$total',
                      style: AppTypography.caption.copyWith(
                        color: isDark
                            ? const Color(0xFF7AD7E6)
                            : const Color(0xFF0C5A67),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        HomeAnimatedBar(
          value: total <= 0 ? 0 : completed / total,
          color: _brand,
          trackColor: isDark
              ? Colors.white.withValues(alpha: 0.1)
              : const Color(0xFFE3F0F3),
        ),
      ],
    );
  }

  Widget _thumb() {
    return SizedBox(
      width: 68,
      height: 68,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: KenBurnsImage(
                child: Image.asset(
                  'assets/images/home_challenge.jpg',
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) =>
                      const ColoredBox(color: Color(0xFFF7EBD3)),
                ),
              ),
            ),
          ),
          PositionedDirectional(
            bottom: -6,
            end: -6,
            child: SizedBox(
              width: 30,
              height: 30,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: accentColor,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                    child: Icon(icon, size: 15, color: Colors.white),
                  ),
                  if (progress > 0)
                    SizedBox(
                      width: 34,
                      height: 34,
                      child: CircularProgressIndicator(
                        value: progress.clamp(0.0, 1.0),
                        strokeWidth: 2.5,
                        color: accentColor,
                        backgroundColor: Colors.white,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Challenge copy split into labelled blocks («التحدي», «مهمتك», ...).
class ChallengeDescription {
  ChallengeDescription._(this.dayLine, this.blocks, this.plain);

  final String? dayLine;
  final List<MapEntry<String, String>> blocks;
  final String plain;

  bool get structured => blocks.length >= 2;

  static const _labelMap = {
    'التاسك': 'مهمتك',
    'التاسك اليومي': 'مهمتك',
    'المهمة': 'مهمتك',
    'Task': 'Your task',
  };

  static bool _isArabic(int r) =>
      (r >= 0x0600 && r <= 0x06FF) ||
      (r >= 0x0750 && r <= 0x077F) ||
      (r >= 0xFB50 && r <= 0xFDFF) ||
      (r >= 0xFE70 && r <= 0xFEFF);

  /// Drops leading emoji, symbols, bullets and whitespace.
  static String _clean(String line) {
    final runes = line.runes.toList();
    var i = 0;
    while (i < runes.length) {
      final r = runes[i];
      final junk =
          r == 0x20 ||
          r == 0x09 ||
          r == 0x200D ||
          r == 0xFE0F ||
          r == 0x2022 ||
          r == 0x2d ||
          r == 0x2a ||
          (r >= 0x2190 && !_isArabic(r));
      if (!junk) break;
      i++;
    }
    return String.fromCharCodes(runes.sublist(i)).trim();
  }

  static ChallengeDescription parse(String raw) {
    String? day;
    final blocks = <MapEntry<String, String>>[];
    final plainLines = <String>[];
    for (final line in raw.split('\n')) {
      final c = _clean(line);
      if (c.isEmpty) continue;
      plainLines.add(c);
      final idx = c.indexOf(RegExp('[:：]'));
      final label = idx > 0 ? c.substring(0, idx).trim() : '';
      if (idx > 0 && label.length <= 16) {
        final body = c.substring(idx + 1).trim();
        if (label.startsWith('اليوم') || label.startsWith('Day')) {
          day = body.replaceAll(RegExp('[«»"]'), '').trim();
        } else {
          blocks.add(MapEntry(_labelMap[label] ?? label, body));
        }
      } else if (blocks.isNotEmpty) {
        final last = blocks.removeLast();
        blocks.add(MapEntry(last.key, '${last.value}\n$c'));
      }
    }
    return ChallengeDescription._(day, blocks, plainLines.join('\n'));
  }
}

class ChallengeDescriptionView extends StatelessWidget {
  const ChallengeDescriptionView({
    super.key,
    required this.description,
    required this.isDark,
  });

  final ChallengeDescription description;
  final bool isDark;

  IconData _iconFor(String label) {
    if (label.contains('تحدي') || label.contains('Challenge')) {
      return Icons.bolt_rounded;
    }
    if (label.contains('مهم') || label.contains('task')) {
      return Icons.edit_note_rounded;
    }
    return Icons.lightbulb_outline_rounded;
  }

  @override
  Widget build(BuildContext context) {
    final body = AppTypography.bodySmall.copyWith(
      color: isDark ? Colors.white70 : const Color(0xFF4B6472),
      height: 1.55,
    );
    if (!description.structured) {
      return Text(description.plain, style: body);
    }
    return Column(
      children: [
        for (final b in description.blocks)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.05)
                  : Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isDark ? Colors.white.withValues(alpha: 0.08) : _sand,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(_iconFor(b.key), size: 15, color: _brand),
                    const SizedBox(width: 5),
                    Text(
                      b.key,
                      style: AppTypography.caption.copyWith(
                        color: _brand,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(b.value, style: body),
              ],
            ),
          ),
      ],
    );
  }
}
