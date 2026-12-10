import 'package:flutter/material.dart';
import '../../../core/utils/file_image.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/sanad_motion.dart';
import '../../../core/theme/soft_glass_tokens.dart';

import '../../../core/l10n/language_provider.dart';
import '../../../features/gamification/models/monthly_gamification_models.dart';
import '../../../features/gamification/providers/monthly_gamification_provider.dart';
import '../../../features/gamification/widgets/badge_avatar_frame.dart';
import '../../../features/subscription/models/subscription_status.dart';
import '../../../features/subscription/providers/feature_gating_provider.dart';

class ProfileHeader extends ConsumerWidget {
  // Avatar / badge layout constants
  static const double _kAvatarSize = 72.0;
  static const double _kBadgeOffset = 4.0; // bottom position inside Stack

  final String name;
  final String email;
  final String? avatarUrl;
  final VoidCallback onEditProfile;
  final SubscriptionStatus? subscriptionStatus;

  const ProfileHeader({
    super.key,
    required this.name,
    required this.email,
    this.avatarUrl,
    required this.onEditProfile,
    this.subscriptionStatus,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tier = ref.watch(subscriptionTierProvider);
    final equippedBadge = ref.watch(
      monthlyGamificationProvider.select((s) => s.summary.equippedBadgeTier),
    );
    final tokens = SoftGlassTokens.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? [const Color(0xFF0E6C7D), const Color(0xFF125263)]
              : [tokens.tealDeep, tokens.tealPrimary],
        ),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(
          color: Colors.white.withValues(alpha: isDark ? 0.22 : 0.45),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: tokens.tealDeep.withValues(alpha: isDark ? 0.22 : 0.14),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          SizedBox(
            width: 86,
            height: 94,
            child: Stack(
              alignment: Alignment.topCenter,
              clipBehavior: Clip.none,
              children: [
                BadgeAvatarFrame(
                  tier: equippedBadge,
                  size: _kAvatarSize,
                  showClasp: equippedBadge != MonthlyBadgeTier.none,
                  child: Container(
                    width: _kAvatarSize,
                    height: _kAvatarSize,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.14),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: ClipOval(child: _buildAvatarContent()),
                  ),
                ),
                Positioned(
                  bottom: _kBadgeOffset,
                  child: _buildSubscriptionBadge(
                    tier,
                    ref.watch(languageProvider).locale.languageCode,
                    isDark,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: AppTypography.headingMedium.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  email,
                  style: AppTypography.bodySmall.copyWith(
                    color: Colors.white.withValues(alpha: 0.85),
                  ),
                ),
              ],
            ),
          ),
          GestureDetector(
            onTap: onEditProfile,
            child: Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.18),
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.35),
                  width: 1,
                ),
              ),
              child: const Icon(
                Icons.edit_outlined,
                size: 20,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAvatarContent() {
    if (avatarUrl != null && avatarUrl!.isNotEmpty) {
      // Legacy avatar_url values point at assets/images/avatars/avatar_N.svg;
      // only the .png variants ship now. Rewrite so old accounts still render.
      final resolved = _resolveAvatarUrl(avatarUrl!);
      if (resolved.startsWith('assets/')) {
        if (resolved.toLowerCase().endsWith('.svg')) {
          return SvgPicture.asset(
            resolved,
            width: 72,
            height: 72,
            fit: BoxFit.cover,
            placeholderBuilder: (_) => _buildInitials(),
          );
        } else {
          return Image.asset(
            resolved,
            width: 72,
            height: 72,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => _buildInitials(),
          );
        }
      }
      if (resolved.startsWith('http')) {
        return Image.network(
          resolved,
          width: 72,
          height: 72,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _buildInitials(),
        );
      }
      final filePath = resolved.replaceFirst('file://', '');
      return buildFileImageWidget(
        filePath,
        width: 72,
        height: 72,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _buildInitials(),
      );
    }
    return _buildInitials();
  }

  static String _resolveAvatarUrl(String url) {
    if (url.startsWith('assets/images/avatars/avatar_') &&
        url.toLowerCase().endsWith('.svg')) {
      return url.replaceFirst(RegExp(r'\.svg$', caseSensitive: false), '.png');
    }
    return url;
  }

  Widget _buildInitials() {
    final initials = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((e) => e.isNotEmpty)
        .map((e) => e[0])
        .take(2)
        .join()
        .toUpperCase();
    return Center(
      child: Text(
        initials.isNotEmpty ? initials : 'U',
        style: AppTypography.headingMedium.copyWith(color: AppColors.primary),
      ),
    );
  }

  Widget _buildSubscriptionBadge(
    SubscriptionTier tier,
    String langCode,
    bool isDark,
  ) {
    if (tier == SubscriptionTier.free) {
      return const SizedBox.shrink();
    }

    final bgColor = tier.tierPrimaryColor;
    final textColor = tier.tierTextOnColor;
    final label = tier.displayNameFor(langCode);

    // Shadow: halve blur/alpha in dark mode so it does not look heavy on
    // AppColors.surfaceDark.
    final shadowColor = isDark
        ? Colors.black.withValues(alpha: 0.10)
        : Colors.black.withValues(alpha: 0.20);
    final shadowBlur = isDark ? 2.0 : 4.0;

    return Semantics(
      label: label,
      excludeSemantics: true,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 80),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: shadowColor,
              blurRadius: shadowBlur,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.caption.copyWith(
              color: textColor,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.5,
              fontSize: 10,
            ),
          ),
        ),
      ),
    );
  }
}

class StatsCard extends ConsumerWidget {
  final int sessions;
  final int moodEntries;
  final int streakDays;
  final int communityPosts;

  const StatsCard({
    super.key,
    required this.sessions,
    required this.moodEntries,
    required this.streakDays,
    required this.communityPosts,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tokens = SoftGlassTokens.of(context);
    final s = ref.watch(stringsProvider);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
      decoration: BoxDecoration(
        color: tokens.glassSurface,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: tokens.glassShadow,
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
        border: Border.all(color: tokens.glassBorder, width: 1.2),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _StatItem(
            value: sessions.toString(),
            label: s.sessions,
            icon: Icons.call_outlined,
            color: tokens.tealPrimary,
            isDark: isDark,
          ),
          _StatDivider(color: tokens.glassBorder),
          _StatItem(
            value: moodEntries.toString(),
            label: s.moods,
            icon: Icons.sentiment_satisfied_outlined,
            color: AppColors.moodHappyIcon,
            isDark: isDark,
          ),
          _StatDivider(color: tokens.glassBorder),
          _StatItem(
            value: '$streakDays',
            label: s.dayStreak,
            icon: Icons.local_fire_department_outlined,
            color: const Color(0xFFE07A5F),
            isDark: isDark,
          ),
          _StatDivider(color: tokens.glassBorder),
          _StatItem(
            value: communityPosts.toString(),
            label: s.posts,
            icon: Icons.chat_bubble_outline_rounded,
            color: AppColors.moodCalmIcon,
            isDark: isDark,
          ),
        ],
      ),
    );
  }
}

class _StatItem extends StatelessWidget {
  final String value;
  final String label;
  final IconData icon;
  final Color color;
  final bool isDark;

  const _StatItem({
    required this.value,
    required this.label,
    required this.icon,
    required this.color,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, color: color, size: 22),
        const SizedBox(height: 8),
        Text(
          value,
          style: AppTypography.headingSmall.copyWith(
            color: isDark ? Colors.white : const Color(0xFF0F2933),
            fontWeight: FontWeight.w800,
          ),
        ),
        Text(
          label,
          style: AppTypography.caption.copyWith(
            color: isDark ? Colors.white60 : const Color(0xFF4F6B75),
          ),
        ),
      ],
    );
  }
}

class _StatDivider extends StatelessWidget {
  final Color color;

  const _StatDivider({required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(width: 1, height: 42, color: color);
  }
}

class SettingsSection extends StatelessWidget {
  final String title;
  final List<Widget> children;

  const SettingsSection({
    super.key,
    required this.title,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tokens = SoftGlassTokens.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
          child: Text(
            title,
            style: AppTypography.labelMedium.copyWith(
              color: isDark ? Colors.white70 : const Color(0xFF4F6B75),
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: tokens.glassSurface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: tokens.glassBorder, width: 1.2),
            boxShadow: [
              BoxShadow(
                color: tokens.glassShadow,
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(21),
            child: Material(
              type: MaterialType.transparency,
              child: Column(children: children),
            ),
          ),
        ),
      ],
    );
  }
}

class SettingsToggleItem extends StatelessWidget {
  final IconData icon;
  final Color? iconColor;
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final bool showDivider;

  const SettingsToggleItem({
    super.key,
    required this.icon,
    this.iconColor,
    required this.title,
    this.subtitle,
    required this.value,
    required this.onChanged,
    this.showDivider = true,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tokens = SoftGlassTokens.of(context);
    final effectiveAccent = iconColor ?? tokens.tealPrimary;
    final animDuration =
        SanadMotion.reduceMotion(context) ? Duration.zero : SanadMotion.micro;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: effectiveAccent.withValues(alpha: isDark ? 0.18 : 0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: effectiveAccent.withValues(alpha: 0.22),
                    width: 1,
                  ),
                ),
                child: Icon(icon, size: 20, color: effectiveAccent),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTypography.labelLarge.copyWith(
                        color: isDark ? Colors.white : const Color(0xFF0F2933),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        style: AppTypography.caption.copyWith(
                          color: isDark
                              ? Colors.white60
                              : const Color(0xFF56707A),
                        ),
                      ),
                  ],
                ),
              ),
              GestureDetector(
                onTap: () {
                  HapticFeedback.lightImpact();
                  onChanged(!value);
                },
                child: AnimatedContainer(
                  duration: animDuration,
                  curve: SanadMotion.calmOut,
                  width: 50,
                  height: 30,
                  decoration: BoxDecoration(
                    color: value
                        ? tokens.tealPrimary.withValues(alpha: 0.85)
                        : (isDark
                              ? Colors.white.withValues(alpha: 0.12)
                              : const Color(0xFFD5E2E6)),
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(
                      color: value
                          ? tokens.tealPrimary
                          : tokens.glassBorder,
                      width: 1,
                    ),
                  ),
                  child: AnimatedAlign(
                    duration: animDuration,
                    curve: SanadMotion.calmOut,
                    alignment: value
                        ? Alignment.centerRight
                        : Alignment.centerLeft,
                    child: Container(
                      width: 24,
                      height: 24,
                      margin: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.12),
                            blurRadius: 4,
                            offset: const Offset(0, 1),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (showDivider)
          Divider(height: 1, indent: 66, color: tokens.glassBorder),
      ],
    );
  }
}

class SettingsMenuItem extends StatelessWidget {
  final IconData icon;
  final Color? iconColor;
  final String title;
  final String? subtitle;
  final String? trailing;
  final VoidCallback onTap;
  final bool showDivider;
  final bool isDestructive;

  const SettingsMenuItem({
    super.key,
    required this.icon,
    this.iconColor,
    required this.title,
    this.subtitle,
    this.trailing,
    required this.onTap,
    this.showDivider = true,
    this.isDestructive = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tokens = SoftGlassTokens.of(context);
    final effectiveIconColor = isDestructive
        ? AppColors.error
        : (iconColor ?? tokens.tealPrimary);
    final effectiveTextColor = isDestructive
        ? AppColors.error
        : (isDark ? Colors.white : const Color(0xFF0F2933));

    return Column(
      children: [
        InkWell(
          onTap: () {
            HapticFeedback.lightImpact();
            onTap();
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: effectiveIconColor.withValues(
                      alpha: isDark ? 0.18 : 0.12,
                    ),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: effectiveIconColor.withValues(alpha: 0.22),
                      width: 1,
                    ),
                  ),
                  child: Icon(icon, size: 20, color: effectiveIconColor),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: AppTypography.labelLarge.copyWith(
                          color: effectiveTextColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (subtitle != null)
                        Text(
                          subtitle!,
                          style: AppTypography.caption.copyWith(
                            color: isDark
                                ? Colors.white60
                                : const Color(0xFF56707A),
                          ),
                        ),
                    ],
                  ),
                ),
                if (trailing != null)
                  Text(
                    trailing!,
                    style: AppTypography.labelMedium.copyWith(
                      color: isDark ? Colors.white70 : const Color(0xFF56707A),
                    ),
                  ),
                const SizedBox(width: 8),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: isDark ? Colors.white54 : const Color(0xFF56707A),
                ),
              ],
            ),
          ),
        ),
        if (showDivider)
          Divider(height: 1, indent: 66, color: tokens.glassBorder),
      ],
    );
  }
}
