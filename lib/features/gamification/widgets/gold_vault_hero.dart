import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/services/sanad_sound_service.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/sanad_motion.dart';
import 'gold_vault_visuals.dart';

/// Tactile luxury "Real Gold" vault card for [SanadWalletScreen].
///
/// Combines obsidian-velvet contrast, brushed 24K gold shimmer, a visually
/// growing stacked coin tray (tap-to-clink with haptic + chime), rolling
/// numeric balance, and an embedded Goal-Gradient milestone progress bar.
class GoldVaultHeroCard extends ConsumerStatefulWidget {
  final int goldCoins;
  final int monthCoins;
  final int completedThisMonth;
  final int totalMonthDays;
  final bool isArabic;

  const GoldVaultHeroCard({
    super.key,
    required this.goldCoins,
    required this.monthCoins,
    required this.completedThisMonth,
    required this.totalMonthDays,
    required this.isArabic,
  });

  @override
  ConsumerState<GoldVaultHeroCard> createState() => _GoldVaultHeroCardState();
}

class _GoldVaultHeroCardState extends ConsumerState<GoldVaultHeroCard>
    with TickerProviderStateMixin {
  late final AnimationController _shimmerController;
  late final AnimationController _clinkController;

  @override
  void initState() {
    super.initState();
    _shimmerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3600),
    );
    _clinkController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (SanadMotion.reduceMotion(context)) {
      _shimmerController.stop();
      _shimmerController.value = 0.0;
    } else if (!_shimmerController.isAnimating) {
      _shimmerController.repeat();
    }
  }

  @override
  void dispose() {
    _shimmerController.dispose();
    _clinkController.dispose();
    super.dispose();
  }

  void _onTapGoldStack() {
    HapticFeedback.lightImpact();
    ref.read(sanadSoundServiceProvider).play(SanadSoundCue.unlock);
    if (!SanadMotion.reduceMotion(context)) {
      _clinkController.forward(from: 0.0);
    }
  }

  VaultMilestone _nextMilestone() {
    const tiers = [15, 30, 60];
    for (final target in tiers) {
      if (widget.goldCoins < target) {
        final label = switch (target) {
          15 => widget.isArabic ? 'خصم 10% على جلسة' : '10% Off a Session',
          30 => widget.isArabic ? 'خصم 20% على جلسة' : '20% Off a Session',
          _ => widget.isArabic ? 'جلسة دعم مميزة' : 'Complimentary Session',
        };
        return VaultMilestone(
          target: target,
          remaining: target - widget.goldCoins,
          progress: (widget.goldCoins / target).clamp(0.0, 1.0),
          rewardLabel: label,
          unlockedAll: false,
        );
      }
    }
    return VaultMilestone(
      target: 60,
      remaining: 0,
      progress: 1.0,
      rewardLabel: widget.isArabic
          ? 'جميع المكافآت الذهبية مفتوحة'
          : 'All Gold Rewards Unlocked',
      unlockedAll: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final milestone = _nextMilestone();
    final isAr = widget.isArabic;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF2C1B07),
            Color(0xFF191005),
            Color(0xFF271706),
          ],
        ),
        border: Border.all(
          color: const Color(0xFFF59E0B).withValues(alpha: 0.72),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFB45309).withValues(alpha: 0.30),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(25),
        child: Stack(
          children: [
            // Soft ambient warm gold halo behind the coin tray
            Positioned(
              top: -36,
              right: isAr ? null : -24,
              left: isAr ? -24 : null,
              child: Container(
                width: 190,
                height: 190,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      const Color(0xFFFACC15).withValues(alpha: 0.24),
                      const Color(0xFFF59E0B).withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),

            // Live metallic gold shimmer sweep across the vault surface
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: _shimmerController,
                  builder: (context, _) {
                    final sweep = _shimmerController.value;
                    // Sweep actively in [0.0..0.38], rest quietly for [0.38..1.0]
                    if (sweep > 0.42) return const SizedBox.shrink();
                    final p = (sweep / 0.42) * 2.6 - 0.8;
                    return DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment(p - 0.5, -1.0),
                          end: Alignment(p + 0.5, 1.0),
                          colors: [
                            Colors.transparent,
                            const Color(0xFFFFF7B2).withValues(alpha: 0.11),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),

            // Main vault content
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Top row: Vault balance + Interactive Gold Stack Tray
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(
                                  0xFFF59E0B,
                                ).withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: const Color(
                                    0xFFFDE047,
                                  ).withValues(alpha: 0.35),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.auto_awesome_rounded,
                                    size: 12,
                                    color: Color(0xFFFDE047),
                                  ),
                                  const SizedBox(width: 5),
                                  Flexible(
                                    child: Text(
                                      isAr
                                          ? 'خزينة ذهب سند'
                                          : 'Sanad Gold Vault',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTypography.caption.copyWith(
                                        color: const Color(0xFFFDE68A),
                                        fontWeight: FontWeight.w800,
                                        fontSize: 10.5,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                            // Rolling metallic 24K gold balance counter
                            TweenAnimationBuilder<int>(
                              tween: IntTween(
                                begin: SanadMotion.reduceMotion(context)
                                    ? widget.goldCoins
                                    : 0,
                                end: widget.goldCoins,
                              ),
                              duration: SanadMotion.reduceMotion(context)
                                  ? Duration.zero
                                  : const Duration(milliseconds: 700),
                              curve: Curves.easeOutCubic,
                              builder: (context, animatedCoins, _) {
                                return Row(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.baseline,
                                  textBaseline: TextBaseline.alphabetic,
                                  children: [
                                    ShaderMask(
                                      shaderCallback: (bounds) =>
                                          const LinearGradient(
                                            begin: Alignment.topCenter,
                                            end: Alignment.bottomCenter,
                                            colors: [
                                              Color(0xFFFFFBEB),
                                              Color(0xFFFDE047),
                                              Color(0xFFF59E0B),
                                            ],
                                          ).createShader(bounds),
                                      child: Text(
                                        '$animatedCoins',
                                        style: AppTypography.headingLarge
                                            .copyWith(
                                              fontSize: 40,
                                              height: 1.0,
                                              fontWeight: FontWeight.w900,
                                              color: Colors.white,
                                            ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Flexible(
                                      child: Text(
                                        isAr ? 'عملة ذهبية' : 'Gold Coins',
                                        style: AppTypography.labelMedium
                                            .copyWith(
                                              color: const Color(0xFFFDE68A),
                                              fontWeight: FontWeight.w700,
                                            ),
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
                            const SizedBox(height: 6),
                            Text(
                              widget.goldCoins == 0
                                  ? (isAr
                                        ? 'أنجز تحدي اليوم لتسكّ أول عملة ذهبية'
                                        : 'Finish today\'s challenge to mint coin #1')
                                  : (isAr
                                        ? 'اضغط على الذهب لإحساس التجميع'
                                        : 'Tap your gold pile to clink'),
                              style: AppTypography.caption.copyWith(
                                color: Colors.white.withValues(alpha: 0.65),
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),

                      // Interactive tactile stacked gold tray
                      GestureDetector(
                        onTap: _onTapGoldStack,
                        child: AnimatedBuilder(
                          animation: _clinkController,
                          builder: (context, child) {
                            final t = _clinkController.value;
                            final bounce = t == 0.0
                                ? 1.0
                                : 1.0 + 0.11 * math.sin(t * math.pi * 2) * (1 - t);
                            return Transform.scale(
                              scale: bounce,
                              child: Stack(
                                clipBehavior: Clip.none,
                                alignment: Alignment.center,
                                children: [
                                  GoldCoinTrayVisual(
                                    coinCount: widget.goldCoins,
                                  ),
                                  if (t > 0.01 && t < 0.95)
                                    ...List.generate(5, (i) {
                                      final angle = (i * math.pi * 2 / 5) - 0.5;
                                      final dist = 30.0 + t * 24.0;
                                      return Transform.translate(
                                        offset: Offset(
                                          math.cos(angle) * dist,
                                          math.sin(angle) * dist - 6,
                                        ),
                                        child: Opacity(
                                          opacity: (1.0 - t).clamp(0.0, 1.0),
                                          child: Container(
                                            width: i.isEven ? 6 : 4.5,
                                            height: i.isEven ? 6 : 4.5,
                                            decoration: const BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: Color(0xFFFFF7B2),
                                            ),
                                          ),
                                        ),
                                      );
                                    }),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),

                  // Goal-Gradient next milestone progress bar inside the vault
                  VaultMilestoneBar(milestone: milestone, isArabic: isAr),

                  const SizedBox(height: 12),

                  // Monthly stats velvet inlays
                  Row(
                    children: [
                      Expanded(
                        child: VaultMiniStat(
                          label: isAr ? 'عملات هذا الشهر' : 'This Month',
                          value: '+${widget.monthCoins}',
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: VaultMiniStat(
                          label: isAr ? 'تحديات الشهر' : 'Monthly Days',
                          value:
                              '${widget.completedThisMonth}/${widget.totalMonthDays}',
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
