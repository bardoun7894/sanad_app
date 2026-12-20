import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/providers/system_settings_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../routes/app_routes.dart';
import '../../musaid_sanad/models/musaid_models.dart';
import '../../musaid_sanad/providers/musaid_provider.dart';
import '../widgets/settings/admin_ai_model_types.dart';
import 'musaid_card_editor_screen.dart';
import 'musaid_subcards_editor_screen.dart';

/// Admin Dashboard Console for «مساعد سند» (Spec 013).
/// Matches 04-admin-dashboard-main.png:
/// - 4 KPI cards (Today's uses, AI calls, Monthly USD cost vs cap, Conversions)
/// - Suggestions management table + 3-level sub-card tree CMS + Add/Edit/Delete/Toggle
/// - Quotas & Monthly Cost Cap controls (Free=7/day, Premium=15/day, Cap=$50)
/// - Live-preview Card Editor button
/// - Privacy-safe Risk Alerts log (client name + timestamp + status ONLY)
class MusaidSanadAdminScreen extends ConsumerStatefulWidget {
  const MusaidSanadAdminScreen({super.key});

  @override
  ConsumerState<MusaidSanadAdminScreen> createState() =>
      _MusaidSanadAdminScreenState();
}

class _MusaidSanadAdminScreenState
    extends ConsumerState<MusaidSanadAdminScreen> {
  final TextEditingController _freeLimitCtrl = TextEditingController();
  final TextEditingController _premiumLimitCtrl = TextEditingController();
  final TextEditingController _freeChatLimitCtrl = TextEditingController();
  final TextEditingController _premiumChatLimitCtrl = TextEditingController();
  final TextEditingController _monthlyCapCtrl = TextEditingController();
  bool _quotasSyncedFromServer = false;
  bool _savingQuotas = false;

  @override
  void dispose() {
    _freeLimitCtrl.dispose();
    _premiumLimitCtrl.dispose();
    _freeChatLimitCtrl.dispose();
    _premiumChatLimitCtrl.dispose();
    _monthlyCapCtrl.dispose();
    super.dispose();
  }

  /// Syncs quota TextFields ONLY once real Firestore config data has arrived
  /// (never locking in fallback defaults during AsyncLoading).
  void _syncQuotaFieldsFromLoadedConfig(MusaidConfig? loadedConfig) {
    if (loadedConfig == null || _quotasSyncedFromServer) return;
    _freeLimitCtrl.text = loadedConfig.freeDailyAiLimit.toString();
    _premiumLimitCtrl.text = loadedConfig.premiumDailyAiLimit.toString();
    _freeChatLimitCtrl.text = loadedConfig.freeDailyChatLimit.toString();
    _premiumChatLimitCtrl.text = loadedConfig.premiumDailyChatLimit.toString();
    _monthlyCapCtrl.text = loadedConfig.monthlyCostCapUsd.toStringAsFixed(0);
    _quotasSyncedFromServer = true;
  }

  Future<void> _saveQuotaSettings(MusaidConfig config) async {
    setState(() => _savingQuotas = true);
    try {
      final freeLimit =
          (int.tryParse(_freeLimitCtrl.text.trim()) ?? config.freeDailyAiLimit)
              .clamp(0, 50);
      final premiumLimit =
          (int.tryParse(_premiumLimitCtrl.text.trim()) ??
                  config.premiumDailyAiLimit)
              .clamp(1, 200);
      final freeChatLimit =
          (int.tryParse(_freeChatLimitCtrl.text.trim()) ?? 7).clamp(0, 100);
      final premiumChatLimit =
          (int.tryParse(_premiumChatLimitCtrl.text.trim()) ?? 15)
              .clamp(1, 500);
      final capUsd =
          (double.tryParse(_monthlyCapCtrl.text.trim()) ?? 50.0)
              .clamp(5.0, 5000.0);

      await ref.read(musaidServiceProvider).saveQuotaSettings(
        freeDailyAiLimit: freeLimit,
        premiumDailyAiLimit: premiumLimit,
        freeDailyChatLimit: freeChatLimit,
        premiumDailyChatLimit: premiumChatLimit,
        monthlyCostCapUsd: capUsd,
      );
      _freeLimitCtrl.text = freeLimit.toString();
      _premiumLimitCtrl.text = premiumLimit.toString();
      _freeChatLimitCtrl.text = freeChatLimit.toString();
      _premiumChatLimitCtrl.text = premiumChatLimit.toString();
      _monthlyCapCtrl.text = capUsd.toStringAsFixed(0);
      _quotasSyncedFromServer = true;

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تم تحديث إعدادات الحصص والتكلفة بنجاح'),
          backgroundColor: AppColors.statusSuccess,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تعذر حفظ إعدادات الحصص: $e'),
          backgroundColor: AppColors.statusDanger,
        ),
      );
    } finally {
      if (mounted) setState(() => _savingQuotas = false);
    }
  }

  Future<List<({String route, String label, bool isExercise})>>
  _loadDirectContentTargets() async {
    final results = <({String route, String label, bool isExercise})>[
      (
        route: AppRoutes.exercises,
        label: 'قسم التمارين (عام)',
        isExercise: true,
      ),
      (
        route: AppRoutes.journal,
        label: 'مذكرتي (التدوين)',
        isExercise: false,
      ),
      (
        route: AppRoutes.therapists,
        label: 'حجز أخصائي',
        isExercise: false,
      ),
      (
        route: AppRoutes.community,
        label: 'المجتمع (مشاركة مجهولة)',
        isExercise: false,
      ),
      (
        route: AppRoutes.userSupportChat,
        label: 'دعم سند',
        isExercise: false,
      ),
      (
        route: AppRoutes.blog,
        label: 'المدونة والمقالات (عام)',
        isExercise: false,
      ),
      (
        route: AppRoutes.psychologicalTests,
        label: 'الاختبارات النفسية (عام)',
        isExercise: false,
      ),
    ];

    try {
      final [contentSnap, testsSnap] = await Future.wait([
        FirebaseFirestore.instance.collection('content').limit(120).get(),
        FirebaseFirestore.instance
            .collection('psychological_tests')
            .limit(60)
            .get(),
      ]);

      for (final doc in contentSnap.docs) {
        final d = doc.data();
        final type = (d['type'] as String? ?? 'article').toLowerCase();
        final title = (d['title'] as String? ?? '').trim();
        if (title.isEmpty) continue;
        final prefix = switch (type) {
          'exercise' => 'تمرين محدد',
          'article' => 'مقال محدد',
          'podcast' => 'بودكاست محدد',
          'video' => 'فيديو محدد',
          _ => 'محتوى محدد',
        };
        results.add((
          route: AppRoutes.contentItemPath(doc.id),
          label: '$prefix: $title',
          isExercise: type == 'exercise',
        ));
      }

      for (final doc in testsSnap.docs) {
        final d = doc.data();
        final title = (d['title'] as String? ?? '').trim();
        if (title.isEmpty) continue;
        results.add((
          route: AppRoutes.psychTestItemPath(doc.id),
          label: 'اختبار محدد: $title',
          isExercise: false,
        ));
      }
    } catch (e) {
      debugPrint('Failed loading direct content targets: $e');
    }

    return results;
  }

  Future<void> _moveSuggestion(
    MusaidConfig config,
    int index,
    int delta,
  ) async {
    final sorted = List<MusaidSuggestion>.from(config.suggestions)
      ..sort((a, b) => a.order.compareTo(b.order));
    final target = index + delta;
    if (target < 0 || target >= sorted.length) return;
    final item = sorted.removeAt(index);
    sorted.insert(target, item);
    final reindexed = [
      for (var i = 0; i < sorted.length; i++) sorted[i].copyWith(order: i),
    ];
    await ref
        .read(musaidServiceProvider)
        .saveConfig(config.copyWith(suggestions: reindexed));
  }

  Future<void> _openSuggestionDialog(
    MusaidConfig config, {
    MusaidSuggestion? existing,
  }) async {
    final titleArCtrl = TextEditingController(text: existing?.titleAr ?? '');
    final titleEnCtrl = TextEditingController(text: existing?.titleEn ?? '');
    final summaryArCtrl = TextEditingController(
      text: existing?.summaryAr ?? '',
    );
    final summaryEnCtrl = TextEditingController(
      text: existing?.summaryEn ?? '',
    );
    final variantsArCtrl = TextEditingController(
      text: (existing?.responseVariantsAr ?? const []).join('\n'),
    );
    final variantsEnCtrl = TextEditingController(
      text: (existing?.responseVariantsEn ?? const []).join('\n'),
    );
    final stepTitleArCtrl = TextEditingController(
      text: existing?.primaryStep.titleAr ?? 'تمرين تنفس 3 دقائق',
    );
    final stepTitleEnCtrl = TextEditingController(
      text: existing?.primaryStep.titleEn ?? '3-Minute Breathing Exercise',
    );
    final stepSubArCtrl = TextEditingController(
      text: existing?.primaryStep.subtitleAr ?? '',
    );
    final stepSubEnCtrl = TextEditingController(
      text: existing?.primaryStep.subtitleEn ?? '',
    );
    var category = existing?.category ?? MusaidCategory.anxiety;
    var schedule = existing?.scheduleWindow ?? 'all_day';
    var selectedStepRoute = existing?.primaryStep.route ?? AppRoutes.exercises;
    var stepIsExercise = existing?.primaryStep.isExercise ?? true;

    final targets = await _loadDirectContentTargets();
    if (!mounted) return;
    if (!targets.any((t) => t.route == selectedStepRoute)) {
      targets.insert(0, (
        route: selectedStepRoute,
        label: 'رابط حالي: $selectedStepRoute',
        isExercise: stepIsExercise,
      ));
    }

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(
            existing == null
                ? 'إضافة اقتراح جديد'
                : 'تعديل الاقتراح وصيغ الرد والخطوة المباشرة',
          ),
          content: SizedBox(
            width: 560,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: titleArCtrl,
                    decoration: const InputDecoration(
                      labelText: 'عنوان الاقتراح (عربي) — مثال: أشعر بالوحدة',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: titleEnCtrl,
                    decoration: const InputDecoration(
                      labelText: 'عنوان الاقتراح (English)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<MusaidCategory>(
                          initialValue: category,
                          decoration: const InputDecoration(
                            labelText: 'الفئة',
                            border: OutlineInputBorder(),
                          ),
                          items: MusaidCategory.values
                              .where((c) => c != MusaidCategory.danger)
                              .map(
                                (c) => DropdownMenuItem(
                                  value: c,
                                  child: Text(c.key),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setLocal(() => category = v);
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: schedule,
                          decoration: const InputDecoration(
                            labelText: 'وقت الظهور',
                            border: OutlineInputBorder(),
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: 'all_day',
                              child: Text('طوال اليوم'),
                            ),
                            DropdownMenuItem(
                              value: 'morning',
                              child: Text('الصباح'),
                            ),
                            DropdownMenuItem(
                              value: 'evening',
                              child: Text('المساء'),
                            ),
                            DropdownMenuItem(
                              value: 'night',
                              child: Text('الليل'),
                            ),
                            DropdownMenuItem(
                              value: 'exams',
                              child: Text('الامتحانات'),
                            ),
                          ],
                          onChanged: (v) {
                            if (v != null) setLocal(() => schedule = v);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: summaryArCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'رسالة الرد الأساسية للمستخدم (عربي)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: variantsArCtrl,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      labelText:
                          'صيغ رد إضافية للتبديل التلقائي (عربي — صيغة في كل سطر)',
                      helperText:
                          'يتم التبديل بينها تلقائياً عند كل استخدام حتى لا يتكرر نفس الرد',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: summaryEnCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'رسالة الرد الأساسية (English)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: variantsEnCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText:
                          'صيغ رد إضافية (English — one variant per line)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Divider(),
                  const SizedBox(height: 6),
                  const Text(
                    'الخطوة التالية المباشرة (تمرين محدد أو محتوى بالرابط المباشر)',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    initialValue: selectedStepRoute,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'اختر تمريناً أو مقالاً أو اختباراً محدداً بالاسم',
                      border: OutlineInputBorder(),
                    ),
                    items: targets
                        .map(
                          (t) => DropdownMenuItem(
                            value: t.route,
                            child: Text(
                              t.label,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v == null) return;
                      final chosen = targets.firstWhere((t) => t.route == v);
                      setLocal(() {
                        selectedStepRoute = chosen.route;
                        stepIsExercise = chosen.isExercise;
                        if (chosen.label.contains(': ')) {
                          stepTitleArCtrl.text =
                              chosen.label.split(': ').skip(1).join(': ');
                        }
                      });
                    },
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: stepTitleArCtrl,
                          decoration: const InputDecoration(
                            labelText: 'اسم الزر / الخطوة (عربي)',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: stepTitleEnCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Step Title (English)',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: stepSubArCtrl,
                    decoration: const InputDecoration(
                      labelText: 'وصف الخطوة المقترحة (عربي)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('حفظ التعديلات'),
            ),
          ],
        ),
      ),
    );

    if (saved != true || titleArCtrl.text.trim().isEmpty) return;

    final parsedVariantsAr = variantsArCtrl.text
        .split('\n')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    final parsedVariantsEn = variantsEnCtrl.text
        .split('\n')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();

    final primaryStep = MusaidStepAction(
      id: existing?.primaryStep.id ??
          'step_${DateTime.now().millisecondsSinceEpoch}',
      titleAr: stepTitleArCtrl.text.trim().isNotEmpty
          ? stepTitleArCtrl.text.trim()
          : 'ابدأ الخطوة المقترحة',
      titleEn: stepTitleEnCtrl.text.trim().isNotEmpty
          ? stepTitleEnCtrl.text.trim()
          : (stepTitleArCtrl.text.trim().isNotEmpty
                ? stepTitleArCtrl.text.trim()
                : 'Start suggested step'),
      subtitleAr: stepSubArCtrl.text.trim(),
      subtitleEn: stepSubEnCtrl.text.trim(),
      route: selectedStepRoute,
      iconName: stepIsExercise ? 'self_improvement' : 'spa',
      isExercise: stepIsExercise,
    );

    final list = List<MusaidSuggestion>.from(config.suggestions);
    if (existing == null) {
      final newId = 'custom_${DateTime.now().millisecondsSinceEpoch}';
      list.add(
        MusaidSuggestion(
          id: newId,
          titleAr: titleArCtrl.text.trim(),
          titleEn: titleEnCtrl.text.trim().isNotEmpty
              ? titleEnCtrl.text.trim()
              : titleArCtrl.text.trim(),
          category: category,
          scheduleWindow: schedule,
          summaryAr: summaryArCtrl.text.trim().isNotEmpty
              ? summaryArCtrl.text.trim()
              : 'سمعتك. خلينا نبدأ بخطوة بسيطة وهادية الآن.',
          summaryEn: summaryEnCtrl.text.trim().isNotEmpty
              ? summaryEnCtrl.text.trim()
              : 'I hear you. Let us start with one calm step right now.',
          responseVariantsAr: parsedVariantsAr,
          responseVariantsEn: parsedVariantsEn,
          primaryStep: primaryStep,
          alternativeSteps: [
            MusaidStepLibrary.writeInJournal(),
            MusaidStepLibrary.bookSpecialist(),
          ],
          order: list.length,
        ),
      );
    } else {
      final idx = list.indexWhere((s) => s.id == existing.id);
      if (idx != -1) {
        list[idx] = existing.copyWith(
          titleAr: titleArCtrl.text.trim(),
          titleEn: titleEnCtrl.text.trim(),
          category: category,
          scheduleWindow: schedule,
          summaryAr: summaryArCtrl.text.trim(),
          summaryEn: summaryEnCtrl.text.trim(),
          responseVariantsAr: parsedVariantsAr,
          responseVariantsEn: parsedVariantsEn,
          primaryStep: primaryStep,
        );
      }
    }

    await ref
        .read(musaidServiceProvider)
        .saveConfig(config.copyWith(suggestions: list));
  }

  @override
  Widget build(BuildContext context) {
    final configAsync = ref.watch(musaidConfigProvider);
    final statsAsync = ref.watch(musaidDashboardStatsProvider);
    final alertsAsync = ref.watch(musaidRiskAlertsProvider);
    final suggestionStats =
        ref.watch(musaidSuggestionStatsProvider).valueOrNull ??
        const <String, MusaidSuggestionStat>{};
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final loadedConfig = configAsync.valueOrNull;
    final config = loadedConfig ?? MusaidConfig.defaults();
    _syncQuotaFieldsFromLoadedConfig(loadedConfig);
    final stats = statsAsync.valueOrNull ?? const MusaidDashboardStats();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Wrap(
            spacing: 12,
            runSpacing: 12,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'مساعد سند · Musaid Sanad Control Center',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'البطاقات الجاهزة = 0 تكلفة AI وبلا حدود · الكتابة الحرة = محادثة ذكية حقيقية عبر Gemini بحد يومي قابل للتعديل',
                    style: TextStyle(
                      fontSize: 13,
                      color: isDark ? Colors.grey[400] : Colors.grey[600],
                    ),
                  ),
                ],
              ),
              ElevatedButton.icon(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) =>
                          MusaidCardEditorScreen(initialConfig: config),
                    ),
                  );
                },
                icon: const Icon(Icons.edit_note_rounded),
                label: const Text('محرر بطاقة الرئيسية · Card Editor'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 12,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // Instant Home Visibility Toggle for Musaid Sanad (Section 4)
          Builder(
            builder: (context) {
              final sysSettings =
                  ref.watch(systemSettingsProvider).valueOrNull ??
                  const SystemSettings();
              final isVisible = sysSettings.showMusaidHomeCard && config.enabled;
              return Material(
                color: isDark ? const Color(0xFF1E293B) : Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(
                    color: isVisible
                        ? const Color(0xFF0EA5A4).withValues(alpha: 0.45)
                        : (isDark
                              ? const Color(0xFF334155)
                              : const Color(0xFFE2E8F0)),
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    secondary: Icon(
                      isVisible
                          ? Icons.visibility_rounded
                          : Icons.visibility_off_rounded,
                      color: isVisible ? const Color(0xFF0EA5A4) : Colors.grey,
                    ),
                    title: const Text(
                      'إظهار بطاقة مساعد سند في الصفحة الرئيسية',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                    ),
                    subtitle: Text(
                      isVisible
                          ? 'ظاهرة الآن — مفتاح تشغيل/إيقاف فوري الأثر دون حذف الاقتراحات'
                          : 'مخفية حالياً من الرئيسية — يمكنك إظهارها فوراً في أي وقت',
                      style: TextStyle(
                        fontSize: 12,
                        color: isDark ? Colors.grey[400] : Colors.grey[600],
                      ),
                    ),
                    value: isVisible,
                    onChanged: (v) async {
                      await Future.wait([
                        ref
                            .read(systemSettingsProvider.notifier)
                            .updateSetting('show_musaid_home_card', v),
                        ref
                            .read(musaidServiceProvider)
                            .saveConfig(config.copyWith(enabled: v)),
                      ]);
                    },
                  ),
                ),
              );
            },
          ),

          const SizedBox(height: 20),

          // 4 KPI Cards
          Wrap(
            spacing: 14,
            runSpacing: 14,
            children: [
              _kpiCard(
                'استخدامات اليوم',
                '${stats.todayUses}',
                Icons.today_rounded,
                AppColors.primary,
                isDark,
              ),
              _kpiCard(
                'استدعاءات الكتابة الحرة (AI)',
                '${stats.aiFreeTextCalls}',
                Icons.auto_awesome_rounded,
                const Color(0xFF0EA5A4),
                isDark,
              ),
              _kpiCard(
                'التكلفة الشهرية / السقف',
                '\$${stats.estimatedMonthlyCostUsd.toStringAsFixed(2)} / \$${config.monthlyCostCapUsd.toStringAsFixed(0)}',
                Icons.savings_rounded,
                const Color(0xFF10B981),
                isDark,
              ),
              _kpiCard(
                'التحويلات (A: ${stats.conversionsVariantA} · B: ${stats.conversionsVariantB})',
                '${stats.conversions}',
                Icons.trending_up_rounded,
                const Color(0xFFF59E0B),
                isDark,
              ),
            ],
          ),

          const SizedBox(height: 24),

          // Risk Alerts Section (Privacy-safe: Name + Timestamp + Status ONLY)
          _sectionCard(
            isDark: isDark,
            title: 'تنبيهات الخطر الفورية · Crisis Risk Alerts (بدون نص الرسالة)',
            trailing: const Chip(
              avatar: Icon(Icons.privacy_tip_rounded, size: 16),
              label: Text('خصوصية تامة — الاسم والوقت فقط'),
            ),
            child: alertsAsync.when(
              data: (alerts) {
                if (alerts.isEmpty) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Text('لا توجد تنبيهات خطر حالياً ✅'),
                  );
                }
                return Column(
                  children: alerts.map((alert) {
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        backgroundColor: alert.status == 'new'
                            ? const Color(0xFFDC2626).withValues(alpha: 0.14)
                            : Colors.grey.withValues(alpha: 0.15),
                        child: Icon(
                          Icons.health_and_safety_rounded,
                          color: alert.status == 'new'
                              ? const Color(0xFFDC2626)
                              : Colors.grey,
                        ),
                      ),
                      title: Text(
                        alert.userName,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        DateFormat('yyyy-MM-dd HH:mm').format(alert.createdAt),
                      ),
                      trailing: DropdownButton<String>(
                        value: alert.status,
                        items: const [
                          DropdownMenuItem(value: 'new', child: Text('جديد · New')),
                          DropdownMenuItem(
                            value: 'contacted',
                            child: Text('تم التواصل · Contacted'),
                          ),
                          DropdownMenuItem(
                            value: 'contained',
                            child: Text('تم الاحتواء · Contained'),
                          ),
                        ],
                        onChanged: (next) {
                          if (next != null) {
                            ref
                                .read(musaidServiceProvider)
                                .updateRiskAlertStatus(alert.id, next);
                          }
                        },
                      ),
                    );
                  }).toList(),
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Text('تعذر تحميل التنبيهات: $e'),
            ),
          ),

          const SizedBox(height: 20),

          // Suggestions Management Table
          _sectionCard(
            isDark: isDark,
            title: 'إدارة الاقتراحات الجاهزة (0 تكلفة AI) · Pre-Built Suggestions',
            trailing: ElevatedButton.icon(
              onPressed: () => _openSuggestionDialog(config),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('إضافة اقتراح'),
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columns: const [
                  DataColumn(label: Text('الترتيب')),
                  DataColumn(label: Text('الاقتراح')),
                  DataColumn(label: Text('البطاقات الفرعية (3 مستويات)')),
                  DataColumn(label: Text('صيغ الرد')),
                  DataColumn(label: Text('الخطوة المباشرة')),
                  DataColumn(label: Text('النقرات')),
                  DataColumn(label: Text('فادتني %')),
                  DataColumn(label: Text('نشط')),
                  DataColumn(label: Text('إجراءات')),
                ],
                rows: () {
                  final sorted = List<MusaidSuggestion>.from(config.suggestions)
                    ..sort((a, b) => a.order.compareTo(b.order));
                  return List.generate(sorted.length, (idx) {
                    final s = sorted[idx];
                    final stat = suggestionStats[s.id];
                    final clicks = stat?.clicks ?? 0;
                    final rate = stat?.helpfulRate;
                    final helpfulDisplay = rate != null
                        ? '${rate.round()}% (${stat!.helpfulYes}/${stat.totalFeedback})'
                        : '${s.helpfulPercent}%';
                    final variantsCount = s.effectiveVariants(true).length;
                    final l2Count = s.subCards.length;
                    final l3Count = s.totalLevel3Count;
                    return DataRow(
                      cells: [
                        DataCell(
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'رفع للأعلى',
                                icon: const Icon(
                                  Icons.arrow_upward_rounded,
                                  size: 16,
                                ),
                                onPressed: idx == 0
                                    ? null
                                    : () => _moveSuggestion(config, idx, -1),
                              ),
                              IconButton(
                                tooltip: 'إنزال للأسفل',
                                icon: const Icon(
                                  Icons.arrow_downward_rounded,
                                  size: 16,
                                ),
                                onPressed: idx == sorted.length - 1
                                    ? null
                                    : () => _moveSuggestion(config, idx, 1),
                              ),
                            ],
                          ),
                        ),
                        DataCell(Text('${s.titleAr}\n${s.titleEn}')),
                        DataCell(
                          OutlinedButton.icon(
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => MusaidSubCardsEditorScreen(
                                    initialConfig: config,
                                    suggestionId: s.id,
                                  ),
                                ),
                              );
                            },
                            icon: const Icon(
                              Icons.account_tree_rounded,
                              size: 16,
                            ),
                            label: Text(
                              l2Count == 0
                                  ? 'إضافة (فارغة)'
                                  : 'م2: $l2Count · م3: $l3Count',
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        ),
                        DataCell(Text('$variantsCount صيغ')),
                        DataCell(
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 180),
                            child: Text(
                              '${s.primaryStep.titleAr}\n(${s.primaryStep.route})',
                              overflow: TextOverflow.ellipsis,
                              maxLines: 2,
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        ),
                        DataCell(Text('$clicks')),
                        DataCell(Text(helpfulDisplay)),
                        DataCell(
                          Switch(
                            value: s.isActive,
                            onChanged: (v) async {
                              final updated = config.suggestions
                                  .map(
                                    (e) => e.id == s.id
                                        ? e.copyWith(isActive: v)
                                        : e,
                                  )
                                  .toList();
                              await ref
                                  .read(musaidServiceProvider)
                                  .saveConfig(
                                    config.copyWith(suggestions: updated),
                                  );
                            },
                          ),
                        ),
                        DataCell(
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'إدارة البطاقات الفرعية (3 مستويات)',
                                icon: const Icon(
                                  Icons.account_tree_outlined,
                                  size: 19,
                                  color: Color(0xFF0EA5A4),
                                ),
                                onPressed: () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          MusaidSubCardsEditorScreen(
                                            initialConfig: config,
                                            suggestionId: s.id,
                                          ),
                                    ),
                                  );
                                },
                              ),
                              IconButton(
                                tooltip: 'تعديل الاقتراح والصيغ',
                                icon: const Icon(Icons.edit_outlined, size: 19),
                                onPressed: () =>
                                    _openSuggestionDialog(config, existing: s),
                              ),
                              IconButton(
                                tooltip: 'حذف الاقتراح',
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  size: 19,
                                  color: AppColors.statusDanger,
                                ),
                                onPressed: () async {
                                  final updated = config.suggestions
                                      .where((e) => e.id != s.id)
                                      .toList();
                                  await ref
                                      .read(musaidServiceProvider)
                                      .saveConfig(
                                        config.copyWith(suggestions: updated),
                                      );
                                },
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  });
                }(),
              ),
            ),
          ),

          const SizedBox(height: 20),

          // Quota & Cost Settings
          _sectionCard(
            isDark: isDark,
            title: 'إعدادات الحصص وسقف التكلفة · Quotas & Cost Cap',
            trailing: ElevatedButton(
              onPressed: (_savingQuotas || loadedConfig == null)
                  ? null
                  : () => _saveQuotaSettings(loadedConfig),
              child: Text(
                _savingQuotas
                    ? 'جاري الحفظ...'
                    : (loadedConfig == null
                          ? 'جاري التحميل...'
                          : 'حفظ الإعدادات'),
              ),
            ),
            child: Wrap(
              spacing: 16,
              runSpacing: 14,
              children: [
                SizedBox(
                  width: 245,
                  child: TextField(
                    key: const ValueKey('admin_free_chat_limit_field'),
                    controller: _freeChatLimitCtrl,
                    enabled: loadedConfig != null,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'حد رسائل AI اليومي للمجاني (افتراضي 7)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                SizedBox(
                  width: 245,
                  child: TextField(
                    key: const ValueKey('admin_premium_chat_limit_field'),
                    controller: _premiumChatLimitCtrl,
                    enabled: loadedConfig != null,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'حد رسائل AI اليومي لبريميوم (افتراضي 15)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                SizedBox(
                  width: 220,
                  child: TextField(
                    controller: _monthlyCapCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'السقف الشهري بالدولار (\$)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                SizedBox(
                  width: 240,
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'موديل محادثة مساعد سند (AI)',
                      border: OutlineInputBorder(),
                    ),
                    child: Text(
                      ref.watch(musaidActiveAiModelProvider).valueOrNull ??
                          kDefaultPrimaryGeminiModel,
                      key: const ValueKey('admin_musaid_active_ai_model'),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _kpiCard(
    String label,
    String value,
    IconData icon,
    Color color,
    bool isDark,
  ) {
    return Container(
      width: 235,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(height: 10),
          Text(
            value,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              color: isDark ? Colors.grey[400] : Colors.grey[600],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionCard({
    required bool isDark,
    required String title,
    Widget? trailing,
    required Widget child,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (trailing != null) trailing,
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}
