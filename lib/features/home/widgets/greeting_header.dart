import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/utils/file_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../../core/services/sanad_sound_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/l10n/language_provider.dart';
import '../../engagement/widgets/streak_badge.dart';
import '../../gamification/models/monthly_gamification_models.dart';
import '../../gamification/providers/monthly_gamification_provider.dart';
import '../../gamification/widgets/badge_avatar_frame.dart';
import '../../subscription/providers/feature_gating_provider.dart';
import 'header_action_tiles.dart';

/// Enhanced header with time-based greeting, streak indicator, and labeled
/// 3D soft-glass quick actions (Journal, Wallet, Notifications).
class GreetingHeader extends ConsumerWidget {
  final String userName;
  final String? avatarUrl;
  final int notificationCount;
  final VoidCallback? onNotificationTap;
  final VoidCallback? onJournalTap;
  final VoidCallback? onWalletTap;
  final GlobalKey? walletIconKey;
  final VoidCallback? onReelsTap;
  final VoidCallback? onAvatarTap;
  final bool isPremium;
  final SubscriptionTier subscriptionTier;

  const GreetingHeader({
    super.key,
    required this.userName,
    this.avatarUrl,
    this.notificationCount = 0,
    this.onNotificationTap,
    this.onJournalTap,
    this.onWalletTap,
    this.walletIconKey,
    this.onReelsTap,
    this.onAvatarTap,
    this.isPremium = false,
    this.subscriptionTier = SubscriptionTier.free,
  });

  String _getTimeBasedGreeting(S s) {
    final hour = DateTime.now().hour;
    if (hour < 12) {
      return s.goodMorning;
    } else if (hour < 17) {
      return s.goodAfternoon;
    } else if (hour < 21) {
      return s.goodEvening;
    } else {
      return s.goodNight;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final s = ref.watch(stringsProvider);
    final isAr = ref.watch(languageProvider).language == AppLanguage.arabic;
    final greeting = _getTimeBasedGreeting(s);

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppTheme.spacingXl,
        2,
        AppTheme.spacingXl,
        AppTheme.spacingLg,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Avatar and greeting
          Expanded(
            child: GestureDetector(
              onTap: onAvatarTap,
              child: Row(
                children: [
                  _Avatar(
                    name: userName,
                    imageUrl: avatarUrl,
                    isPremium: isPremium,
                    subscriptionTier: subscriptionTier,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                greeting,
                                style: AppTypography.caption.copyWith(
                                  color: AppColors.textMuted,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 6),
                            const StreakIndicator(),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          userName,
                          style: AppTypography.headingMedium.copyWith(
                            color: isDark
                                ? Colors.white
                                : AppColors.textPrimary,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(width: 6),

          // Optional Sanad Reels quick action (when explicitly provided)
          if (onReelsTap != null) ...[
            HeaderActionTile(
              svgAsset: 'assets/icons/soft_glass/header_reels.svg',
              label: isAr ? 'ريلز' : 'Reels',
              tooltip: isAr ? 'سند ريلز' : 'Sanad Reels',
              glowColor: const Color(0xFF0D9488),
              onTap: () {
                HapticFeedback.selectionClick();
                ref.read(sanadSoundServiceProvider).play(SanadSoundCue.tap);
                onReelsTap!();
              },
            ),
            const SizedBox(width: 6),
          ],

          // Journal ("مذكرتي") — 3D spiral notepad + blue pen
          HeaderActionTile(
            svgAsset: 'assets/icons/soft_glass/header_journal.svg',
            label: isAr ? 'مذكرتي' : 'Journal',
            tooltip: isAr ? 'مذكرتي' : 'My Journal',
            glowColor: const Color(0xFF8B5CF6),
            onTap: onJournalTap == null
                ? null
                : () {
                    HapticFeedback.selectionClick();
                    ref.read(sanadSoundServiceProvider).play(SanadSoundCue.tap);
                    onJournalTap!();
                  },
          ),
          const SizedBox(width: 6),

          // Wallet ("المحفظة") — 3D blue wallet with gold star coins beside Journal
          if (onWalletTap != null) ...[
            HeaderWalletActionTile(
              isArabic: isAr,
              onTap: onWalletTap,
              walletIconKey: walletIconKey,
            ),
            const SizedBox(width: 6),
          ],

          // Notifications ("الإشعارات") — 3D golden bell with red unread badge
          HeaderNotificationActionTile(
            count: notificationCount,
            isArabic: isAr,
            onTap: onNotificationTap,
          ),
        ],
      ),
    );
  }
}

/// Thin adapter that surfaces [SubscriptionTierX] visual tokens under the
/// existing [_TierBadgeConfig] API. No more eyeballed colours — all values
/// delegate to the canonical extension.
class _TierBadgeConfig {
  final SubscriptionTier _tier;

  const _TierBadgeConfig._(this._tier);

  static _TierBadgeConfig forTier(SubscriptionTier tier) =>
      _TierBadgeConfig._(tier);

  Color get gradientStart => _tier.tierGradientStart;
  Color get gradientEnd => _tier.tierGradientEnd;
  Color get textColor => _tier.tierTextOnColor;
  Color get ringColor => _tier.tierRingColor;

  /// Locale-aware label (delegates to extension; keeps display name casing
  /// from [SubscriptionTierX.displayNameFor] — e.g. "Premium" not "PREMIUM").
  String label(String languageCode) => _tier.displayNameFor(languageCode);
}

class _Avatar extends ConsumerWidget {
  // Avatar / ring / badge layout constants — kept in sync with ProfileHeader.
  static const double _kAvatarOuter = 56.0; // ring container
  static const double _kAvatarInner = 46.0; // image circle
  static const double _kRingThickness = 2.0;
  static const double _kBadgeOffset = 0.0; // bottom inside Stack

  final String name;
  final String? imageUrl;
  final bool isPremium;
  final SubscriptionTier subscriptionTier;

  const _Avatar({
    required this.name,
    this.imageUrl,
    this.isPremium = false,
    this.subscriptionTier = SubscriptionTier.free,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final initial = name.isNotEmpty ? name[0].toUpperCase() : 'U';
    final strings = ref.watch(stringsProvider);
    final badgeConfig = _TierBadgeConfig.forTier(subscriptionTier);
    final isPaidTier = subscriptionTier.isPaid;
    final scaffoldBg = isDark
        ? AppColors.backgroundDark
        : AppColors.backgroundLight;

    final equippedBadge = ref.watch(
      monthlyGamificationProvider.select((s) => s.summary.equippedBadgeTier),
    );
    // Ring color: tier color for paid, subtle gray for free
    final ringColor = isPaidTier
        ? badgeConfig.ringColor
        : (isDark ? const Color(0xFF475569) : const Color(0xFFCBD5E1));

    final innerAvatar = Container(
      width: _kAvatarInner,
      height: _kAvatarInner,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ClipOval(child: _buildAvatarImage(initial, isDark)),
    );

    return SizedBox(
      width: 62,
      height: _kAvatarOuter + 10,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.topCenter,
        children: [
          if (equippedBadge != MonthlyBadgeTier.none)
            BadgeAvatarFrame(
              tier: equippedBadge,
              size: _kAvatarInner,
              showClasp: true,
              child: innerAvatar,
            )
          else
            // Outer decorative ring
            Container(
              width: _kAvatarOuter,
              height: _kAvatarOuter,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: ringColor.withValues(alpha: isPaidTier ? 0.7 : 0.4),
                  width: _kRingThickness,
                ),
              ),
              child: Center(child: innerAvatar),
            ),

          // Subscription badge pill
          Positioned(
            bottom: _kBadgeOffset,
            child: _SubscriptionBadge(
              config: badgeConfig,
              label: strings.planTierName(subscriptionTier),
              scaffoldBg: scaffoldBg,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAvatarImage(String initial, bool isDark) {
    if (imageUrl == null || imageUrl!.isEmpty) {
      return _InitialAvatar(initial: initial, isDark: isDark);
    }

    // Legacy avatar_url values point at assets/images/avatars/avatar_N.svg;
    // only the .png variants ship now. Rewrite so old accounts still render.
    final resolved = _resolveAvatarUrl(imageUrl!);

    // SVG asset avatars
    if (resolved.startsWith('assets/') &&
        resolved.toLowerCase().endsWith('.svg')) {
      return SvgPicture.asset(
        resolved,
        width: 46,
        height: 46,
        fit: BoxFit.cover,
        placeholderBuilder: (_) =>
            _InitialAvatar(initial: initial, isDark: isDark),
      );
    }

    // Regular asset images
    if (resolved.startsWith('assets/')) {
      return Image.asset(
        resolved,
        width: 46,
        height: 46,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) =>
            _InitialAvatar(initial: initial, isDark: isDark),
      );
    }

    // Network images (http/https)
    if (resolved.startsWith('http')) {
      return Image.network(
        resolved,
        width: 46,
        height: 46,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) =>
            _InitialAvatar(initial: initial, isDark: isDark),
      );
    }

    // Local file (file:// or path from image picker)
    final filePath = resolved.replaceFirst('file://', '');
    return buildFileImageWidget(
      filePath,
      width: 46,
      height: 46,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) =>
          _InitialAvatar(initial: initial, isDark: isDark),
    );
  }

  static String _resolveAvatarUrl(String url) {
    if (url.startsWith('assets/images/avatars/avatar_') &&
        url.toLowerCase().endsWith('.svg')) {
      return url.replaceFirst(RegExp(r'\.svg$', caseSensitive: false), '.png');
    }
    return url;
  }
}

/// The actual badge widget — pill with gradient, highlight, shadow
class _SubscriptionBadge extends StatelessWidget {
  final _TierBadgeConfig config;
  final String label;
  final Color scaffoldBg;

  const _SubscriptionBadge({
    required this.config,
    required this.label,
    required this.scaffoldBg,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      excludeSemantics: true,
      child: Container(
        // Constrain so "الباقة المجانية" / "Free plan" fits well
        constraints: const BoxConstraints(maxWidth: 90),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          // Outer scaffold-coloured ring to separate badge from avatar
          border: Border.all(color: scaffoldBg, width: 2.5),
          boxShadow: [
            BoxShadow(
              color: config.gradientEnd.withValues(alpha: 0.5),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
            BoxShadow(
              color: config.gradientStart.withValues(alpha: 0.3),
              blurRadius: 3,
              spreadRadius: 0,
            ),
          ],
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3.5),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [config.gradientStart, config.gradientEnd],
            ),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 8.5,
                fontWeight: FontWeight.w900,
                color: config.textColor,
                letterSpacing: 0.6,
                height: 1.1,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _InitialAvatar extends StatelessWidget {
  final String initial;
  final bool isDark;

  const _InitialAvatar({required this.initial, this.isDark = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? [const Color(0xFF1E3A5F), const Color(0xFF0F172A)]
              : [const Color(0xFFE0F2FE), const Color(0xFFBAE6FD)],
        ),
      ),
      child: Center(
        child: Text(
          initial,
          style: AppTypography.headingMedium.copyWith(
            color: isDark ? const Color(0xFF7DD3FC) : AppColors.primary,
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
