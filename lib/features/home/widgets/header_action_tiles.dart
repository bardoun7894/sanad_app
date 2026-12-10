import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../../core/services/sanad_sound_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/sanad_motion.dart';
import '../../gamification/providers/monthly_gamification_provider.dart';
import '../../gamification/widgets/flying_coin_overlay.dart';

/// Soft glossy 3D squircle tile with an icon and a short label underneath,
/// matching the Sanad Home header visual language ("مذكرتي", "المحفظة", "الإشعارات").
class HeaderActionTile extends StatelessWidget {
  final String svgAsset;
  final String label;
  final String tooltip;
  final Color glowColor;
  final VoidCallback? onTap;
  final Widget? badge;
  final GlobalKey? iconBoxKey;
  final bool highlightGlow;

  const HeaderActionTile({
    super.key,
    required this.svgAsset,
    required this.label,
    required this.tooltip,
    required this.glowColor,
    this.onTap,
    this.badge,
    this.iconBoxKey,
    this.highlightGlow = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final labelColor = isDark
        ? Colors.white.withValues(alpha: 0.88)
        : const Color(0xFF1F3B46);

    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 1, vertical: 2),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    AnimatedContainer(
                      key: iconBoxKey,
                      duration: SanadMotion.micro,
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(15),
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: isDark
                              ? [
                                  Colors.white.withValues(alpha: 0.14),
                                  Colors.white.withValues(alpha: 0.06),
                                ]
                              : const [
                                  Color(0xFFFFFFFF),
                                  Color(0xFFF5FAFD),
                                ],
                        ),
                        border: Border.all(
                          color: highlightGlow
                              ? const Color(0xFFF59E0B)
                              : (isDark
                                    ? glowColor.withValues(alpha: 0.34)
                                    : Colors.white.withValues(alpha: 0.92)),
                          width: highlightGlow ? 1.8 : 1.2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: glowColor.withValues(
                              alpha: highlightGlow
                                  ? 0.42
                                  : (isDark ? 0.18 : 0.22),
                            ),
                            blurRadius: highlightGlow ? 16 : 11,
                            offset: const Offset(0, 4),
                          ),
                          if (!isDark)
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.04),
                              blurRadius: 4,
                              offset: const Offset(0, 1),
                            ),
                        ],
                      ),
                      child: Center(
                        child: SvgPicture.asset(
                          svgAsset,
                          width: 30,
                          height: 30,
                          placeholderBuilder: (_) => Icon(
                            Icons.auto_awesome_rounded,
                            size: 20,
                            color: glowColor,
                          ),
                        ),
                      ),
                    ),
                    if (badge != null) badge!,
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.caption.copyWith(
                    fontSize: 9.8,
                    fontWeight: FontWeight.w700,
                    height: 1.1,
                    color: labelColor,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Interactive Wallet ("المحفظة") header tile that displays the live coin count
/// badge and catches incoming flying gold coins with a bounce + floating "+1".
class HeaderWalletActionTile extends ConsumerStatefulWidget {
  final bool isArabic;
  final VoidCallback? onTap;
  final GlobalKey? walletIconKey;

  const HeaderWalletActionTile({
    super.key,
    required this.isArabic,
    this.onTap,
    this.walletIconKey,
  });

  @override
  ConsumerState<HeaderWalletActionTile> createState() =>
      _HeaderWalletActionTileState();
}

class _HeaderWalletActionTileState extends ConsumerState<HeaderWalletActionTile>
    with SingleTickerProviderStateMixin {
  late final AnimationController _catchController;

  @override
  void initState() {
    super.initState();
    _catchController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 780),
    );
  }

  @override
  void dispose() {
    _catchController.dispose();
    super.dispose();
  }

  void _triggerCatchBounce() {
    if (!mounted) return;
    if (SanadMotion.reduceMotion(context)) return;
    _catchController.forward(from: 0.0);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(walletCoinLandSignalProvider, (prev, next) {
      if (prev != null && next > prev) {
        _triggerCatchBounce();
      }
    });

    final goldCoins = ref.watch(sanadGoldCoinsProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final label = widget.isArabic ? 'المحفظة' : 'Wallet';

    return AnimatedBuilder(
      animation: _catchController,
      builder: (context, child) {
        final t = _catchController.value;
        // Spring catch bounce: swell on impact, dip slightly, settle cleanly
        double scale = 1.0;
        if (t > 0.0 && t < 1.0) {
          if (t < 0.30) {
            scale = 1.0 + 0.24 * Curves.easeOutBack.transform(t / 0.30);
          } else if (t < 0.65) {
            scale = 1.24 - 0.30 * Curves.easeInOut.transform((t - 0.30) / 0.35);
          } else {
            scale = 0.94 + 0.06 * Curves.easeOut.transform((t - 0.65) / 0.35);
          }
        }
        final showFloatingPlus = t > 0.02 && t < 0.96;
        final floatDy = -12.0 - Curves.easeOutCubic.transform(t) * 20.0;
        final floatOpacity = t < 0.2
            ? (t / 0.2).clamp(0.0, 1.0)
            : (1.0 - ((t - 0.2) / 0.76)).clamp(0.0, 1.0);

        return Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.topCenter,
          children: [
            Transform.scale(
              scale: scale,
              child: HeaderActionTile(
                iconBoxKey: widget.walletIconKey,
                svgAsset: 'assets/icons/soft_glass/header_wallet.svg',
                label: label,
                tooltip: widget.isArabic ? 'محفظة سند' : 'Sanad Wallet',
                glowColor: const Color(0xFF0EA5E9),
                highlightGlow: t > 0.0 && t < 0.75,
                onTap: widget.onTap == null
                    ? null
                    : () {
                        HapticFeedback.selectionClick();
                        ref
                            .read(sanadSoundServiceProvider)
                            .play(SanadSoundCue.tap);
                        widget.onTap!();
                      },
                badge: goldCoins > 0
                    ? Positioned(
                        top: -5,
                        right: -5,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 1.5,
                          ),
                          constraints: const BoxConstraints(
                            minWidth: 18,
                            minHeight: 16,
                          ),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFFFACC15), Color(0xFFD97706)],
                            ),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: isDark
                                  ? AppColors.backgroundDark
                                  : Colors.white,
                              width: 1.4,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(
                                  0xFFD97706,
                                ).withValues(alpha: 0.35),
                                blurRadius: 4,
                              ),
                            ],
                          ),
                          child: Text(
                            goldCoins > 99 ? '99+' : '$goldCoins',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 8.5,
                              fontWeight: FontWeight.w900,
                              color: Color(0xFF451A03),
                              height: 1.15,
                            ),
                          ),
                        ),
                      )
                    : null,
              ),
            ),
            if (showFloatingPlus)
              Positioned(
                top: floatDy,
                child: IgnorePointer(
                  child: Opacity(
                    opacity: floatOpacity,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFFFDE047), Color(0xFFF59E0B)],
                        ),
                        borderRadius: BorderRadius.circular(999),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(
                              0xFFF59E0B,
                            ).withValues(alpha: 0.45),
                            blurRadius: 8,
                          ),
                        ],
                      ),
                      child: const Text(
                        '+1',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF451A03),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// 3D golden notification bell header tile with live unread badge and label.
class HeaderNotificationActionTile extends ConsumerWidget {
  final int count;
  final bool isArabic;
  final VoidCallback? onTap;

  const HeaderNotificationActionTile({
    super.key,
    required this.count,
    required this.isArabic,
    this.onTap,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final label = isArabic ? 'الإشعارات' : 'Alerts';

    return HeaderActionTile(
      svgAsset: 'assets/icons/soft_glass/header_notifications.svg',
      label: label,
      tooltip: isArabic ? 'الإشعارات' : 'Notifications',
      glowColor: const Color(0xFFF59E0B),
      onTap: onTap == null
          ? null
          : () {
              HapticFeedback.selectionClick();
              ref.read(sanadSoundServiceProvider).play(SanadSoundCue.tap);
              onTap!();
            },
      badge: count > 0
          ? Positioned(
              top: -4,
              right: -4,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 4.5,
                  vertical: 1.5,
                ),
                constraints: const BoxConstraints(minWidth: 18, minHeight: 17),
                decoration: BoxDecoration(
                  color: const Color(0xFFEF4444),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: isDark ? AppColors.backgroundDark : Colors.white,
                    width: 1.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFEF4444).withValues(alpha: 0.38),
                      blurRadius: 5,
                    ),
                  ],
                ),
                child: Text(
                  count > 99 ? '99+' : '$count',
                  style: const TextStyle(
                    fontSize: 8.5,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    height: 1.15,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : null,
    );
  }
}
