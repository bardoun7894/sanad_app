import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../core/theme/app_typography.dart';
import 'daily_challenge_subwidgets.dart' show kChallengeGoldCoinAsset;
import 'home_card_motion.dart';

const _warmInk = Color(0xFF9A5508); // WCAG AA > 5.5:1 on warm sunlit alabaster
const _warmInkDark = Color(0xFFFCD34D);
const _warmGold = Color(0xFFD98A1A);
const _warmEspresso = Color(0xFF1E1914);
const _warmHairline = Color(0xFFE8D1A3);

/// Warm sunlit alabaster-sand editorial surface for the Daily Challenge card
/// (inspired by Plainthing Dayree & strangehelix freud v2), delivering clear
/// warm-editorial vs. deep-teal sanctuary separation beneath Musaid Sanad.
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
    final isRtl = Directionality.of(context) == TextDirection.rtl;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: isDark
              ? const [Color(0xFF251E15), Color(0xFF1B160F), Color(0xFF130F0A)]
              : const [Color(0xFFFFFDF8), Color(0xFFFAF1E1), Color(0xFFF3E1C2)],
          stops: const [0.0, 0.56, 1.0],
        ),
        border: Border.all(
          color: highlight
              ? _warmGold.withValues(alpha: 0.9)
              : isDark
              ? const Color(0xFFD99B26).withValues(alpha: 0.30)
              : const Color(0xFFE6CE9E),
          width: highlight ? 1.6 : 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: isDark
                ? Colors.black.withValues(alpha: 0.40)
                : const Color(0xFF8C5A10).withValues(alpha: 0.10),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(27),
        child: Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _SunlitEditorialPainter(isRtl: isRtl, isDark: isDark),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 17),
              child: child,
            ),
          ],
        ),
      ),
    );
  }
}

class _SunlitEditorialPainter extends CustomPainter {
  const _SunlitEditorialPainter({required this.isRtl, required this.isDark});

  final bool isRtl;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final origin = Offset(isRtl ? size.width * 0.92 : size.width * 0.08, -10);
    final sunGlow = Paint()
      ..shader = RadialGradient(
        colors: [
          (isDark ? const Color(0xFFF59E0B) : const Color(0xFFFFD88A))
              .withValues(alpha: isDark ? 0.10 : 0.24),
          Colors.transparent,
        ],
      ).createShader(Rect.fromCircle(center: origin, radius: size.width * 0.62));
    canvas.drawCircle(origin, size.width * 0.62, sunGlow);

    final arcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = (isDark ? const Color(0xFFFCD34D) : const Color(0xFFB47415))
          .withValues(alpha: isDark ? 0.07 : 0.08);
    canvas.drawCircle(origin, size.width * 0.38, arcPaint);
  }

  @override
  bool shouldRepaint(covariant _SunlitEditorialPainter oldDelegate) =>
      oldDelegate.isRtl != isRtl || oldDelegate.isDark != isDark;
}

/// Header: framed illustration + warm gold badge ring, editorial eyebrow pill,
/// title, day line, and month-progress bar with tabular Gold Coin tally pill.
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
    final strong = isDark ? const Color(0xFFFFFDF9) : _warmEspresso;
    final soft = isDark ? const Color(0xFFD6C7AE) : const Color(0xFF6B583E);
    final accent = isDark ? _warmInkDark : _warmInk;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            _thumb(),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: isDark
                          ? _warmGold.withValues(alpha: 0.18)
                          : const Color(0xFFF8E5BF),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: isDark
                            ? _warmInkDark.withValues(alpha: 0.28)
                            : const Color(0xFFE7C785),
                        width: 0.9,
                      ),
                    ),
                    child: Text(
                      eyebrow,
                      style: AppTypography.caption.copyWith(
                        color: accent,
                        fontWeight: FontWeight.w800,
                        fontSize: 11.5,
                        height: 1.15,
                      ),
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    title,
                    style: AppTypography.labelLarge.copyWith(
                      color: strong,
                      fontWeight: FontWeight.w800,
                      fontSize: 17,
                      height: 1.28,
                    ),
                  ),
                  if (subtitle != null && subtitle!.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      subtitle!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.caption.copyWith(
                        color: soft,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Text(
              isArabic ? 'تقدّم الشهر' : 'Month progress',
              style: AppTypography.caption.copyWith(
                color: soft,
                fontWeight: FontWeight.w700,
                fontSize: 12.5,
              ),
            ),
            const Spacer(),
            InkWell(
              onTap: onOpenBadges,
              borderRadius: BorderRadius.circular(999),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: isDark
                      ? _warmGold.withValues(alpha: 0.20)
                      : Colors.white.withValues(alpha: 0.85),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: isDark
                        ? _warmInkDark.withValues(alpha: 0.34)
                        : const Color(0xFFE4BC67),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SvgPicture.asset(
                      kChallengeGoldCoinAsset,
                      width: 14,
                      height: 14,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      '$completed/$total',
                      style: AppTypography.caption.copyWith(
                        color: isDark ? _warmInkDark : const Color(0xFF8C4C06),
                        fontWeight: FontWeight.w800,
                        fontFeatures: const [FontFeature.tabularFigures()],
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
          color: isDark ? const Color(0xFFF59E0B) : _warmGold,
          trackColor: isDark
              ? Colors.white.withValues(alpha: 0.12)
              : const Color(0xFFEAD4A8),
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
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.16)
                      : Colors.white.withValues(alpha: 0.92),
                  width: 2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF6B440A)
                        .withValues(alpha: isDark ? 0.35 : 0.16),
                    blurRadius: 12,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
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
          ),
          PositionedDirectional(
            bottom: -5,
            end: -5,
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
                      color: isDark ? const Color(0xFFF59E0B) : _warmEspresso,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isDark
                            ? const Color(0xFF251E15)
                            : const Color(0xFFFFFDF8),
                        width: 2,
                      ),
                    ),
                    child: Icon(
                      icon,
                      size: 15,
                      color: isDark ? _warmEspresso : const Color(0xFFFCD34D),
                    ),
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
      return Icons.auto_stories_outlined;
    }
    if (label.contains('مهم') || label.contains('task')) {
      return Icons.check_circle_outline_rounded;
    }
    return Icons.lightbulb_outline_rounded;
  }

  bool _isTaskBlock(String label) =>
      label.contains('مهم') || label.contains('task');

  @override
  Widget build(BuildContext context) {
    final body = AppTypography.bodySmall.copyWith(
      color: isDark ? const Color(0xFFE7DBC5) : const Color(0xFF423524),
      height: 1.56,
      fontSize: 13.5,
    );

    if (!description.structured) {
      return Text(description.plain, style: body);
    }

    // Single unified warm parchment panel with RTL-aware start accent rails
    // instead of stacked card-in-card cages.
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.05)
            : Colors.white.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.09)
              : _warmHairline,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < description.blocks.length; i++) ...[
            if (i > 0) ...[
              const SizedBox(height: 11),
              Divider(
                height: 1,
                thickness: 1,
                color: isDark
                    ? Colors.white.withValues(alpha: 0.09)
                    : _warmHairline.withValues(alpha: 0.75),
              ),
              const SizedBox(height: 11),
            ],
            Builder(
              builder: (_) {
                final block = description.blocks[i];
                final isTask = _isTaskBlock(block.key);
                final railColor = isTask
                    ? (isDark ? const Color(0xFF5EEAD4) : const Color(0xFF0B7589))
                    : (isDark ? _warmInkDark : _warmGold);
                final labelColor = isTask
                    ? (isDark ? const Color(0xFF7BF2E0) : const Color(0xFF0A6678))
                    : (isDark ? _warmInkDark : _warmInk);

                return Container(
                  padding: const EdgeInsetsDirectional.only(start: 10),
                  decoration: BoxDecoration(
                    border: BorderDirectional(
                      start: BorderSide(
                        color: railColor.withValues(alpha: isDark ? 0.78 : 0.85),
                        width: 2.5,
                      ),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            _iconFor(block.key),
                            size: 15.5,
                            color: labelColor,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            block.key,
                            style: AppTypography.caption.copyWith(
                              color: labelColor,
                              fontWeight: FontWeight.w800,
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(block.value, style: body),
                    ],
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}
