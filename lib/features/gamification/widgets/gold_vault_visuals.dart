import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/sanad_motion.dart';

const _kGoldCoinAsset = 'assets/icons/soft_glass/sanad_gold_coin.svg';

/// Velvet coin tray rendering physically growing 3D gold stacks + hero coin.
class GoldCoinTrayVisual extends StatelessWidget {
  final int coinCount;

  const GoldCoinTrayVisual({super.key, required this.coinCount});

  @override
  Widget build(BuildContext context) {
    final leftStackCount = coinCount == 0
        ? 0
        : (coinCount ~/ 3 + 1).clamp(1, 6);
    final rightStackCount = coinCount < 2
        ? 0
        : ((coinCount - 1) ~/ 4 + 1).clamp(1, 5);

    return Container(
      width: 112,
      height: 102,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: RadialGradient(
          center: const Alignment(0, -0.15),
          radius: 0.9,
          colors: [
            const Color(0xFFF59E0B).withValues(alpha: 0.22),
            const Color(0xFF0E0803).withValues(alpha: 0.72),
          ],
        ),
        border: Border.all(
          color: const Color(0xFFFDE047).withValues(alpha: 0.30),
        ),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (coinCount == 0)
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Opacity(
                  opacity: 0.42,
                  child: SvgPicture.asset(
                    _kGoldCoinAsset,
                    width: 48,
                    height: 48,
                  ),
                ),
                const SizedBox(height: 4),
                Container(
                  width: 54,
                  height: 5,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    color: const Color(0xFFFACC15).withValues(alpha: 0.25),
                  ),
                ),
              ],
            )
          else ...[
            Positioned.fill(
              child: CustomPaint(
                painter: _GoldStacksPainter(
                  leftCount: leftStackCount,
                  rightCount: rightStackCount,
                ),
              ),
            ),
            Positioned(
              bottom: 10,
              right: 10,
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFFACC15).withValues(alpha: 0.40),
                      blurRadius: 12,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: SvgPicture.asset(
                  _kGoldCoinAsset,
                  width: 46,
                  height: 46,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _GoldStacksPainter extends CustomPainter {
  final int leftCount;
  final int rightCount;

  const _GoldStacksPainter({
    required this.leftCount,
    required this.rightCount,
  });

  void _drawStack(Canvas canvas, double cx, double baseY, int count) {
    const rx = 18.0;
    const ry = 6.2;
    const step = 8.2;

    final sidePaint = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFF92400E), Color(0xFFF59E0B), Color(0xFFB45309)],
      ).createShader(
        Rect.fromCenter(center: Offset(cx, baseY), width: rx * 2, height: 40),
      );
    final topPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFFFFBEB), Color(0xFFFDE047), Color(0xFFD97706)],
      ).createShader(
        Rect.fromCenter(
          center: Offset(cx, baseY - count * step),
          width: rx * 2,
          height: ry * 2,
        ),
      );
    final rimStroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = const Color(0xFF78350F);

    for (var i = 0; i < count; i++) {
      final y = baseY - i * step;
      final discRect = Rect.fromCenter(
        center: Offset(cx, y),
        width: rx * 2,
        height: ry * 2,
      );
      final bodyRect = Rect.fromLTWH(cx - rx, y, rx * 2, 6.0);
      canvas.drawRect(bodyRect, sidePaint);
      canvas.drawOval(discRect.shift(const Offset(0, 6.0)), sidePaint);
      canvas.drawOval(discRect, topPaint);
      canvas.drawOval(discRect, rimStroke);
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final shadowPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.45)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(size.width * 0.42, size.height - 14),
        width: 74,
        height: 16,
      ),
      shadowPaint,
    );

    if (rightCount > 0) {
      _drawStack(canvas, size.width * 0.56, size.height - 24, rightCount);
    }
    if (leftCount > 0) {
      _drawStack(canvas, size.width * 0.30, size.height - 20, leftCount);
    }
  }

  @override
  bool shouldRepaint(covariant _GoldStacksPainter oldDelegate) =>
      oldDelegate.leftCount != leftCount ||
      oldDelegate.rightCount != rightCount;
}

class VaultMiniStat extends StatelessWidget {
  final String label;
  final String value;

  const VaultMiniStat({
    super.key,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: Colors.white.withValues(alpha: 0.08),
        border: Border.all(
          color: const Color(0xFFFDE047).withValues(alpha: 0.16),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: AppTypography.caption.copyWith(
              color: const Color(0xFFFDE68A).withValues(alpha: 0.85),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: AppTypography.labelLarge.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

/// Goal-Gradient next reward target shown inside [GoldVaultHeroCard].
class VaultMilestone {
  final int target;
  final int remaining;
  final double progress;
  final String rewardLabel;
  final bool unlockedAll;

  const VaultMilestone({
    required this.target,
    required this.remaining,
    required this.progress,
    required this.rewardLabel,
    required this.unlockedAll,
  });
}

/// Embedded Goal-Gradient milestone progress bar inside the gold vault card.
class VaultMilestoneBar extends StatelessWidget {
  final VaultMilestone milestone;
  final bool isArabic;

  const VaultMilestoneBar({
    super.key,
    required this.milestone,
    required this.isArabic,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: Colors.white.withValues(alpha: 0.07),
        border: Border.all(
          color: const Color(0xFFF59E0B).withValues(alpha: 0.25),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  milestone.unlockedAll
                      ? milestone.rewardLabel
                      : (isArabic
                            ? 'الهدف القادم: ${milestone.rewardLabel}'
                            : 'Next perk: ${milestone.rewardLabel}'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.caption.copyWith(
                    color: const Color(0xFFFEF3C7),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                milestone.unlockedAll
                    ? '100%'
                    : (isArabic
                          ? 'متبقي ${milestone.remaining}'
                          : '${milestone.remaining} left'),
                style: AppTypography.caption.copyWith(
                  color: const Color(0xFFFACC15),
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: SizedBox(
              height: 7,
              child: Stack(
                children: [
                  Container(color: Colors.white.withValues(alpha: 0.12)),
                  TweenAnimationBuilder<double>(
                    tween: Tween<double>(
                      begin: SanadMotion.reduceMotion(context)
                          ? milestone.progress
                          : 0,
                      end: milestone.progress,
                    ),
                    duration: SanadMotion.reduceMotion(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 650),
                    curve: Curves.easeOutCubic,
                    builder: (context, value, _) {
                      return FractionallySizedBox(
                        widthFactor: value.clamp(0.04, 1.0),
                        child: Container(
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                Color(0xFFD97706),
                                Color(0xFFFACC15),
                                Color(0xFFFFF7B2),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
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

