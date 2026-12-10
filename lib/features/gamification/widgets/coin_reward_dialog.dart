import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/sanad_motion.dart';
import '../../../core/theme/soft_glass_tokens.dart';
import '../../../core/widgets/glass_card.dart';

const String _kGoldCoinAsset = 'assets/icons/soft_glass/sanad_gold_coin.svg';
const String _kWalletStackAsset =
    'assets/icons/soft_glass/sanad_wallet_stack.svg';

/// Shows the mid-air spinning Sanad Gold Coin celebration modal after a daily
/// challenge is completed and +1 Gold Coin is credited to the user's wallet.
Future<void> showCoinRewardDialog({
  required BuildContext context,
  required bool isArabic,
  required int coinsAwarded,
  required int totalCoins,
  required int completedThisMonth,
  required int totalMonthDays,
  VoidCallback? onOpenWallet,
}) {
  HapticFeedback.heavyImpact();
  return showDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierColor: Colors.black.withValues(alpha: 0.52),
    builder: (dialogContext) => CoinRewardDialog(
      isArabic: isArabic,
      coinsAwarded: coinsAwarded,
      totalCoins: totalCoins,
      completedThisMonth: completedThisMonth,
      totalMonthDays: totalMonthDays,
      onOpenWallet: onOpenWallet,
    ),
  );
}

class CoinRewardDialog extends StatefulWidget {
  final bool isArabic;
  final int coinsAwarded;
  final int totalCoins;
  final int completedThisMonth;
  final int totalMonthDays;
  final VoidCallback? onOpenWallet;

  const CoinRewardDialog({
    super.key,
    required this.isArabic,
    required this.coinsAwarded,
    required this.totalCoins,
    required this.completedThisMonth,
    required this.totalMonthDays,
    this.onOpenWallet,
  });

  @override
  State<CoinRewardDialog> createState() => _CoinRewardDialogState();
}

class _CoinRewardDialogState extends State<CoinRewardDialog>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1700),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (SanadMotion.reduceMotion(context)) {
      _controller.value = 1.0;
    } else if (!_controller.isAnimating && _controller.value == 0.0) {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tokens = SoftGlassTokens.of(context);
    final primaryText = isDark ? Colors.white : const Color(0xFF0F2933);
    final secondaryText = isDark ? Colors.white70 : const Color(0xFF4F6B75);
    const goldPrimary = Color(0xFFD97706);
    const goldBright = Color(0xFFF59E0B);

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: GlassCard(
        padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
        borderColor: goldBright.withValues(alpha: 0.65),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Stage: Spinning gold coin gliding into wallet pill
            SizedBox(
              height: 156,
              width: double.infinity,
              child: AnimatedBuilder(
                animation: _controller,
                builder: (context, _) {
                  final t = _controller.value;
                  // Phase 1 (0.0 -> 0.58): pop & spin 3D in mid-air
                  // Phase 2 (0.58 -> 0.90): glide downward toward wallet tray
                  // Phase 3 (0.90 -> 1.00): wallet tray pulses with earned coin
                  final spinTurns = (t.clamp(0.0, 0.75) / 0.75) * 3.0;
                  final angleY = spinTurns * math.pi * 2;
                  final coinScale = t < 0.25
                      ? Curves.easeOutBack.transform(t / 0.25)
                      : (t < 0.62
                            ? 1.0
                            : 1.0 -
                                  0.42 *
                                      Curves.easeInOut.transform(
                                        ((t - 0.62) / 0.30).clamp(0.0, 1.0),
                                      ));
                  final coinDy = t < 0.62
                      ? -14.0 * math.sin((t / 0.62) * math.pi)
                      : Curves.easeInCubic.transform(
                              ((t - 0.62) / 0.30).clamp(0.0, 1.0),
                            ) *
                            46.0;
                  final coinOpacity = t < 0.88
                      ? 1.0
                      : (1.0 - ((t - 0.88) / 0.12)).clamp(0.0, 1.0);
                  final walletPulse = t > 0.84
                      ? 1.0 +
                            0.12 *
                                math.sin(((t - 0.84) / 0.16) * math.pi)
                      : 1.0;

                  return Stack(
                    alignment: Alignment.center,
                    children: [
                      // Soft golden ambient halo
                      Container(
                        width: 118,
                        height: 118,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            colors: [
                              goldBright.withValues(alpha: 0.32),
                              goldBright.withValues(alpha: 0.0),
                            ],
                          ),
                        ),
                      ),

                      // Subtle radial gold sparkles
                      ...List.generate(6, (i) {
                        final theta = (i * math.pi / 3) + (t * 0.6);
                        final radius = 44.0 + (t * 24.0);
                        final dotOpacity = (math.sin(t * math.pi)).clamp(
                          0.0,
                          0.85,
                        );
                        return Transform.translate(
                          offset: Offset(
                            math.cos(theta) * radius,
                            math.sin(theta) * radius - 14,
                          ),
                          child: Opacity(
                            opacity: dotOpacity,
                            child: Container(
                              width: i.isEven ? 7 : 5,
                              height: i.isEven ? 7 : 5,
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                color: Color(0xFFFBBF24),
                              ),
                            ),
                          ),
                        );
                      }),

                      // Wallet tray anchored at bottom
                      Positioned(
                        bottom: 4,
                        child: Transform.scale(
                          scale: walletPulse,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(999),
                              gradient: const LinearGradient(
                                colors: [Color(0xFFFFF7DC), Color(0xFFFDE68A)],
                              ),
                              border: Border.all(
                                color: goldBright.withValues(alpha: 0.75),
                                width: 1.2,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: goldBright.withValues(alpha: 0.22),
                                  blurRadius: 12,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SvgPicture.asset(
                                  _kWalletStackAsset,
                                  width: 24,
                                  height: 24,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  widget.isArabic
                                      ? 'محفظة سند • ${widget.totalCoins} عملة'
                                      : 'Sanad Wallet • ${widget.totalCoins} coins',
                                  style: AppTypography.labelMedium.copyWith(
                                    color: const Color(0xFF78350F),
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),

                      // Mid-air spinning gold coin
                      Positioned(
                        top: 16,
                        child: Opacity(
                          opacity: coinOpacity,
                          child: Transform.translate(
                            offset: Offset(0, coinDy),
                            child: Transform.scale(
                              scale: coinScale.clamp(0.1, 1.3),
                              child: Transform(
                                alignment: Alignment.center,
                                transform: Matrix4.identity()
                                  ..setEntry(3, 2, 0.002)
                                  ..rotateY(angleY),
                                child: SvgPicture.asset(
                                  _kGoldCoinAsset,
                                  width: 78,
                                  height: 78,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),

            const SizedBox(height: 10),

            // Reward pill
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(
                color: goldBright.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                widget.isArabic
                    ? '+${widget.coinsAwarded} عملة سند الذهبية'
                    : '+${widget.coinsAwarded} Sanad Gold Coin',
                style: AppTypography.labelMedium.copyWith(
                  color: goldPrimary,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),

            const SizedBox(height: 12),

            Text(
              widget.isArabic
                  ? 'خطوة هادئة تضاف إلى رصيدك'
                  : 'A steady step added to your wallet',
              textAlign: TextAlign.center,
              style: AppTypography.headingSmall.copyWith(
                color: primaryText,
                fontWeight: FontWeight.w800,
              ),
            ),

            const SizedBox(height: 8),

            Text(
              widget.isArabic
                  ? 'تمت إضافة عملة سند الذهبية إلى محفظتك (${widget.completedThisMonth} من ${widget.totalMonthDays} يوماً هذا الشهر). واصل التقدّم لتقترب من أوسمة الشهر وخصومات الجلسات القادمة.'
                  : '1 Sanad Gold Coin has been added to your wallet (${widget.completedThisMonth}/${widget.totalMonthDays} days this month). Keep going toward monthly badges and upcoming session discounts.',
              textAlign: TextAlign.center,
              style: AppTypography.bodySmall.copyWith(
                color: secondaryText,
                height: 1.5,
              ),
            ),

            const SizedBox(height: 18),

            Row(
              children: [
                if (widget.onOpenWallet != null) ...[
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        Navigator.of(context).pop();
                        widget.onOpenWallet?.call();
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: goldPrimary,
                        side: BorderSide(
                          color: goldBright.withValues(alpha: 0.65),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: Text(
                        widget.isArabic ? 'محفظة سند' : 'Open Wallet',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: FilledButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: FilledButton.styleFrom(
                      backgroundColor: tokens.tealPrimary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Text(
                      widget.isArabic ? 'متابعة' : 'Continue',
                      style: const TextStyle(fontWeight: FontWeight.w700),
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
