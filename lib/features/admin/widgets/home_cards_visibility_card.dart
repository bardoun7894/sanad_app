import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/language_provider.dart';
import '../../../core/providers/system_settings_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/glass_card.dart';

/// Instant-effect Admin controls to show/hide Home Screen cards
/// (Daily Quotes card and Musaid Sanad card) without deleting content or schedules.
class HomeCardsVisibilityCard extends ConsumerStatefulWidget {
  final Color? textColor;

  const HomeCardsVisibilityCard({super.key, this.textColor});

  @override
  ConsumerState<HomeCardsVisibilityCard> createState() =>
      _HomeCardsVisibilityCardState();
}

class _HomeCardsVisibilityCardState
    extends ConsumerState<HomeCardsVisibilityCard> {
  bool _updatingQuotes = false;
  bool _updatingMusaid = false;

  Future<void> _toggleDailyQuotes(bool value, bool isAr) async {
    setState(() => _updatingQuotes = true);
    try {
      await ref
          .read(systemSettingsProvider.notifier)
          .updateSetting('show_daily_quote_card', value);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              value
                  ? (isAr
                        ? 'تم إظهار بطاقة الاقتباسات اليومية في الرئيسية فوراً'
                        : 'Daily Quote card is now visible on Home')
                  : (isAr
                        ? 'تم إخفاء بطاقة الاقتباسات اليومية مؤقتاً دون حذف محتواها أو جدولها'
                        : 'Daily Quote card hidden without deleting quotes or schedule'),
            ),
            backgroundColor: AppColors.statusSuccess,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(isAr ? 'فشل تحديث الإعداد: $e' : 'Update failed: $e'),
            backgroundColor: AppColors.statusDanger,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _updatingQuotes = false);
    }
  }

  Future<void> _toggleMusaidCard(bool value, bool isAr) async {
    setState(() => _updatingMusaid = true);
    try {
      await Future.wait([
        ref
            .read(systemSettingsProvider.notifier)
            .updateSetting('show_musaid_home_card', value),
        FirebaseFirestore.instance
            .collection('musaid_config')
            .doc('default')
            .set({
              'enabled': value,
              'updated_at': FieldValue.serverTimestamp(),
            }, SetOptions(merge: true)),
      ]);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              value
                  ? (isAr
                        ? 'تم إظهار بطاقة مساعد سند في الرئيسية فوراً'
                        : 'Musaid Sanad card is now visible on Home')
                  : (isAr
                        ? 'تم إخفاء بطاقة مساعد سند من الرئيسية مؤقتاً دون حذف إعداداتها'
                        : 'Musaid Sanad card hidden without deleting settings'),
            ),
            backgroundColor: AppColors.statusSuccess,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(isAr ? 'فشل تحديث الإعداد: $e' : 'Update failed: $e'),
            backgroundColor: AppColors.statusDanger,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _updatingMusaid = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isAr = ref.watch(languageProvider).language == AppLanguage.arabic;
    final settings =
        ref.watch(systemSettingsProvider).valueOrNull ?? const SystemSettings();
    final primaryText =
        widget.textColor ?? (isDark ? Colors.white : AppColors.textPrimary);
    final secondaryText = isDark
        ? AppColors.adminTextSecondary
        : AppColors.textSecondary;

    return GlassCard(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.visibility_rounded,
                    color: AppColors.primary,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isAr
                            ? 'إظهار وإخفاء بطاقات الصفحة الرئيسية'
                            : 'Home Screen Cards Visibility',
                        style: AppTypography.labelLarge.copyWith(
                          color: primaryText,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        isAr
                            ? 'تأثير فوري على التطبيق دون حذف أي محتوى أو جداول'
                            : 'Immediate effect in the app without deleting content or schedules',
                        style: TextStyle(fontSize: 12, color: secondaryText),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Divider(height: 1),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              secondary: Icon(
                Icons.format_quote_rounded,
                color: settings.showDailyQuoteCard
                    ? AppColors.primary
                    : secondaryText,
              ),
              title: Text(
                isAr
                    ? 'إظهار بطاقة الاقتباسات اليومية'
                    : 'Show Daily Quotes Card',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: primaryText,
                ),
              ),
              subtitle: Text(
                settings.showDailyQuoteCard
                    ? (isAr
                          ? 'ظاهرة حالياً للمستخدمين في الصفحة الرئيسية'
                          : 'Currently visible on Home')
                    : (isAr
                          ? 'مخفية مؤقتاً لتقليل ازدحام الرئيسية (المحتوى والجدول محفوظان)'
                          : 'Temporarily hidden to reduce clutter (content preserved)'),
                style: TextStyle(fontSize: 12, color: secondaryText),
              ),
              value: settings.showDailyQuoteCard,
              onChanged: _updatingQuotes
                  ? null
                  : (v) => _toggleDailyQuotes(v, isAr),
            ),
            const Divider(height: 1),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              secondary: Icon(
                Icons.assistant_navigation,
                color: settings.showMusaidHomeCard
                    ? const Color(0xFF0EA5A4)
                    : secondaryText,
              ),
              title: Text(
                isAr ? 'إظهار بطاقة مساعد سند' : 'Show Musaid Sanad Card',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: primaryText,
                ),
              ),
              subtitle: Text(
                settings.showMusaidHomeCard
                    ? (isAr
                          ? 'ظاهرة حالياً في الصفحة الرئيسية باللون الفيروزي المميز'
                          : 'Currently visible on Home')
                    : (isAr
                          ? 'مخفية مؤقتاً من الصفحة الرئيسية دون حذف الاقتراحات'
                          : 'Temporarily hidden from Home (suggestions preserved)'),
                style: TextStyle(fontSize: 12, color: secondaryText),
              ),
              value: settings.showMusaidHomeCard,
              onChanged: _updatingMusaid
                  ? null
                  : (v) => _toggleMusaidCard(v, isAr),
            ),
          ],
        ),
      ),
    );
  }
}
