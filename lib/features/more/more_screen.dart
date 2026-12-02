import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/l10n/language_provider.dart';
import '../../core/services/app_version_gate.dart';
import '../../core/services/sanad_sound_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/theme/soft_glass_tokens.dart';
import '../../core/widgets/glass_card.dart';
import '../../core/widgets/sanad_glass_background.dart';
import '../../core/widgets/sanad_glass_icon_tile.dart';
import '../../features/auth/providers/auth_provider.dart';
import '../../routes/app_routes.dart';

/// Soft-Glass More screen featuring bespoke zero-emoji duotone SVG tiles
/// (3-col Services, 2-col Content incl. Sanad Reels, Gold VIP row) (Spec 012).
class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tokens = SoftGlassTokens.of(context);
    final isAr = ref.watch(languageProvider).language == AppLanguage.arabic;

    void openRoute(String route) {
      ref.read(sanadSoundServiceProvider).play(SanadSoundCue.tap);
      context.push(route);
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SanadGlassBackground(
        child: SafeArea(
          bottom: false,
          child: CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              SliverAppBar(
                pinned: false,
                floating: true,
                backgroundColor: Colors.transparent,
                elevation: 0,
                centerTitle: true,
                title: Text(
                  s.navMore,
                  style: AppTypography.displayMedium.copyWith(
                    color: isDark ? Colors.white : const Color(0xFF0F2933),
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    // Services Section (3-column Soft-Glass SVG tiles)
                    _buildSectionHeader(s.services, isDark),
                    Row(
                      children: [
                        Expanded(
                          child: SanadGlassIconTile(
                            svgAsset: 'assets/icons/soft_glass/therapists.svg',
                            label: s.navTherapists,
                            tintColor: tokens.tealPrimary,
                            onTap: () => openRoute(AppRoutes.therapists),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: SanadGlassIconTile(
                            svgAsset: 'assets/icons/soft_glass/tests.svg',
                            label: s.psychTests,
                            tintColor: const Color(0xFF3A8FB7),
                            onTap: () =>
                                openRoute(AppRoutes.psychologicalTests),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: SanadGlassIconTile(
                            svgAsset: 'assets/icons/soft_glass/calls.svg',
                            label: s.callHistory,
                            tintColor: const Color(0xFF2D9C8F),
                            onTap: () => openRoute(AppRoutes.callHistory),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 24),

                    // Content Section (2-column Soft-Glass horizontal tiles + Sanad Reels)
                    _buildSectionHeader(s.content, isDark),
                    _buildTwoColumnGrid([
                      SanadGlassIconTile(
                        svgAsset: 'assets/icons/soft_glass/blog.svg',
                        label: s.blog,
                        tintColor: const Color(0xFFD97B66),
                        horizontal: true,
                        squircleSize: 44,
                        iconSize: 24,
                        onTap: () => openRoute(AppRoutes.blog),
                      ),
                      SanadGlassIconTile(
                        svgAsset: 'assets/icons/soft_glass/podcast.svg',
                        label: s.podcast,
                        tintColor: const Color(0xFF4B84B4),
                        horizontal: true,
                        squircleSize: 44,
                        iconSize: 24,
                        onTap: () => openRoute(AppRoutes.sanadPodcast),
                      ),
                      SanadGlassIconTile(
                        svgAsset: 'assets/icons/soft_glass/exercises.svg',
                        label: s.exercises,
                        tintColor: const Color(0xFF2B9A87),
                        horizontal: true,
                        squircleSize: 44,
                        iconSize: 24,
                        onTap: () => openRoute(AppRoutes.exercises),
                      ),
                      SanadGlassIconTile(
                        svgAsset: 'assets/icons/soft_glass/youtube.svg',
                        label: isAr ? 'سند تيوب' : 'Sanad Tube',
                        tintColor: const Color(0xFFE06D53),
                        horizontal: true,
                        squircleSize: 44,
                        iconSize: 24,
                        onTap: () => openRoute(AppRoutes.sanadTube),
                      ),
                      SanadGlassIconTile(
                        svgAsset: 'assets/icons/soft_glass/reels.svg',
                        label: isAr ? 'سند ريلز' : 'Sanad Reels',
                        tintColor: tokens.tealPrimary,
                        horizontal: true,
                        squircleSize: 44,
                        iconSize: 24,
                        onTap: () => openRoute(AppRoutes.reels),
                      ),
                      SanadGlassIconTile(
                        svgAsset: 'assets/icons/soft_glass/header_journal.svg',
                        label: isAr ? 'مذكرتي' : 'My Journal',
                        tintColor: AppColors.journalAccent,
                        horizontal: true,
                        squircleSize: 44,
                        iconSize: 24,
                        onTap: () => openRoute(AppRoutes.journal),
                      ),
                    ]),

                    const SizedBox(height: 24),

                    // Subscription Section (Warm Gold VIP Soft-Glass Row)
                    _buildSectionHeader(s.subscription, isDark),
                    SanadGlassIconTile(
                      svgAsset: 'assets/icons/soft_glass/vip_crown.svg',
                      label: s.subscriptionPackages,
                      subtitle: isAr
                          ? 'وصول كامل للجلسات والاختبارات ومحتوى سند'
                          : 'Full access to sessions, tests, and premium wellness',
                      tintColor: const Color(0xFFD49A2A),
                      horizontal: true,
                      squircleSize: 52,
                      iconSize: 28,
                      trailing: Icon(
                        Directionality.of(context) == TextDirection.rtl
                            ? Icons.chevron_left_rounded
                            : Icons.chevron_right_rounded,
                        color: const Color(0xFFD49A2A),
                      ),
                      onTap: () => openRoute(AppRoutes.subscription),
                    ),

                    const SizedBox(height: 24),

                    // App Settings Section
                    _buildSectionHeader(s.appSettings, isDark),
                    GlassCard(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      borderRadius: 22,
                      child: Column(
                        children: [
                          _buildSettingsItem(
                            context,
                            icon: Icons.person_outline_rounded,
                            title: s.navProfile,
                            onTap: () => openRoute(AppRoutes.profile),
                            isDark: isDark,
                          ),
                          _buildSettingsItem(
                            context,
                            icon: Icons.workspace_premium_outlined,
                            title: isAr ? 'خزينة الأوسمة' : 'Badge Cabinet',
                            onTap: () => openRoute(AppRoutes.badges),
                            isDark: isDark,
                          ),
                          _buildSettingsItem(
                            context,
                            icon: Icons.language_rounded,
                            title: s.languageLabel,
                            onTap: () {
                              ref
                                  .read(sanadSoundServiceProvider)
                                  .play(SanadSoundCue.tap);
                              ref
                                  .read(languageProvider.notifier)
                                  .toggleLanguage();
                            },
                            isDark: isDark,
                          ),
                          _buildSettingsItem(
                            context,
                            icon: Icons.insights_rounded,
                            title: s.myInsights,
                            onTap: () => openRoute(AppRoutes.insights),
                            isDark: isDark,
                          ),
                          _buildSettingsItem(
                            context,
                            icon: Icons.info_outline_rounded,
                            title: s.aboutSanad,
                            onTap: () => openRoute(AppRoutes.aboutSanad),
                            isDark: isDark,
                          ),
                          _buildSettingsItem(
                            context,
                            icon: Icons.privacy_tip_outlined,
                            title: s.privacyPolicy,
                            onTap: () => openRoute(AppRoutes.privacyPolicy),
                            isDark: isDark,
                          ),
                          _buildSettingsItem(
                            context,
                            icon: Icons.description_outlined,
                            title: s.termsOfService,
                            onTap: () => openRoute(AppRoutes.termsOfService),
                            isDark: isDark,
                          ),
                          _buildSettingsItem(
                            context,
                            icon: Icons.gavel_outlined,
                            title: s.knowYourRights,
                            onTap: () => openRoute(AppRoutes.knowYourRights),
                            isDark: isDark,
                          ),
                          _buildSettingsItem(
                            context,
                            icon: Icons.help_outline_rounded,
                            title: s.faqs,
                            onTap: () => openRoute(AppRoutes.faqs),
                            isDark: isDark,
                          ),
                          _buildSettingsItem(
                            context,
                            icon: Icons.logout_rounded,
                            title: s.logOut,
                            onTap: () => _confirmLogout(context, ref),
                            isDark: isDark,
                            isDestructive: true,
                            showDivider: false,
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 24),
                    Center(
                      child: Text(
                        '${s.appName} v${ref.watch(appVersionProvider).valueOrNull ?? ''}',
                        style: AppTypography.bodySmall.copyWith(
                          color: isDark
                              ? Colors.white54
                              : const Color(0xFF536E77),
                        ),
                      ),
                    ),
                  ]),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTwoColumnGrid(List<Widget> items) {
    final rows = <Widget>[];
    for (int i = 0; i < items.length; i += 2) {
      final first = items[i];
      final second = i + 1 < items.length ? items[i + 1] : null;
      rows.add(
        Padding(
          padding: EdgeInsets.only(bottom: i + 2 < items.length ? 10 : 0),
          child: Row(
            children: [
              Expanded(child: first),
              const SizedBox(width: 10),
              if (second != null)
                Expanded(child: second)
              else
                const Expanded(child: SizedBox.shrink()),
            ],
          ),
        ),
      );
    }
    return Column(children: rows);
  }

  Widget _buildSectionHeader(String title, bool isDark) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        title,
        style: AppTypography.headingSmall.copyWith(
          color: isDark ? Colors.white : const Color(0xFF0F2933),
          fontSize: 17.5,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  Widget _buildSettingsItem(
    BuildContext context, {
    required IconData icon,
    required String title,
    required VoidCallback onTap,
    required bool isDark,
    bool isDestructive = false,
    bool showDivider = true,
  }) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final tokens = SoftGlassTokens.of(context);
    return Column(
      children: [
        ListTile(
          onTap: onTap,
          dense: true,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 2,
          ),
          leading: Icon(
            icon,
            size: 21,
            color: isDestructive
                ? AppColors.error
                : (isDark ? Colors.white70 : tokens.tealPrimary),
          ),
          title: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.bodyMedium.copyWith(
              fontWeight: FontWeight.w600,
              color: isDestructive
                  ? AppColors.error
                  : (isDark ? Colors.white : const Color(0xFF0F2933)),
            ),
          ),
          trailing: Icon(
            isRtl ? Icons.chevron_left_rounded : Icons.chevron_right_rounded,
            size: 20,
            color: isDark ? Colors.white54 : const Color(0xFF6B848D),
          ),
        ),
        if (showDivider)
          Divider(
            height: 1,
            indent: 52,
            endIndent: 16,
            color: tokens.glassBorder.withValues(alpha: 0.6),
          ),
      ],
    );
  }

  void _confirmLogout(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final s = ref.read(stringsProvider);

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        bool isLoggingOut = false;
        return StatefulBuilder(
          builder: (ctx, setState) {
            return AlertDialog(
              backgroundColor: isDark ? AppColors.surfaceDark : Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: Text(
                s.logOut,
                style: AppTypography.headingSmall.copyWith(
                  color: isDark ? Colors.white : AppColors.textPrimary,
                ),
              ),
              content: isLoggingOut
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation(
                              AppColors.primary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Text(
                            s.loggingOut,
                            style: AppTypography.bodyMedium.copyWith(
                              color: isDark
                                  ? Colors.white
                                  : AppColors.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    )
                  : Text(
                      s.logOutConfirm,
                      style: AppTypography.bodyMedium.copyWith(
                        color: isDark ? Colors.white : AppColors.textPrimary,
                      ),
                    ),
              actions: isLoggingOut
                  ? null
                  : [
                      TextButton(
                        onPressed: () => Navigator.pop(dialogContext),
                        child: Text(
                          s.cancel,
                          style: AppTypography.labelLarge.copyWith(
                            color: AppColors.textMuted,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () async {
                          setState(() => isLoggingOut = true);
                          try {
                            await ref.read(signOutAndCleanupProvider)();
                            if (dialogContext.mounted) {
                              Navigator.of(dialogContext).pop();
                            }
                            if (context.mounted) {
                              context.go(AppRoutes.login);
                            }
                          } catch (e, st) {
                            debugPrint('Sign-out failed: $e\n$st');
                            if (dialogContext.mounted) {
                              Navigator.of(dialogContext).pop();
                            }
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(s.errorOccurred),
                                  backgroundColor: AppColors.error,
                                ),
                              );
                            }
                          }
                        },
                        child: Text(
                          s.logOut,
                          style: AppTypography.labelLarge.copyWith(
                            color: AppColors.error,
                          ),
                        ),
                      ),
                    ],
            );
          },
        );
      },
    );
  }
}
