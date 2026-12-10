import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/l10n/language_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/responsive.dart';
import '../../widgets/admin_bento_ui.dart';
import '../../widgets/seasonal_splash_settings_card.dart';

/// Dedicated Admin screen for managing the Seasonal Pre-Splash screen
/// (`شاشة الترحيب الموسمية`) without needing an app store update.
class SeasonalSplashManagementScreen extends ConsumerWidget {
  const SeasonalSplashManagementScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isAr = ref.watch(languageProvider).language == AppLanguage.arabic;
    final isMobile = AdminResponsive.isMobile(context);
    final textColor = AdminBento.textPrimary(isDark);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SingleChildScrollView(
        padding: AdminResponsive.pagePadding(context),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.celebration_rounded,
                        color: AppColors.primary,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isAr
                                ? 'شاشة الترحيب الموسمية'
                                : 'Seasonal Welcome Splash',
                            style: TextStyle(
                              fontSize: isMobile ? 21 : 25,
                              fontWeight: FontWeight.w800,
                              color: textColor,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            isAr
                                ? 'تفعيل وتخصيص صورة ترحيبية للمناسبات والأعياد تظهر قبل شاشة البداية المعتادة وتُحدَّث فوراً دون الحاجة لتحديث التطبيق.'
                                : 'Enable and schedule a seasonal welcome image shown before the standard splash screen — updates live with no app store release.',
                            style: TextStyle(
                              fontSize: 13.5,
                              color: AdminBento.textSecondary(isDark),
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                SeasonalSplashSettingsCard(textColor: textColor),
                const SizedBox(height: 32),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
