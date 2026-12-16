import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../musaid_sanad/models/musaid_models.dart';
import '../../musaid_sanad/providers/musaid_provider.dart';
import 'musaid_card_editor_screen.dart';

/// Admin Dashboard Console for «مساعد سند» (Spec 013).
/// Matches 04-admin-dashboard-main.png:
/// - 4 KPI cards (Today's uses, AI calls, Monthly USD cost vs cap, Conversions)
/// - Suggestions management table + Add/Edit/Delete/Toggle
/// - Quotas & Monthly Cost Cap controls (Free=1/day, Premium=5/day, Cap=$50)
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
  final TextEditingController _monthlyCapCtrl = TextEditingController();
  bool _quotasSynced = false;
  bool _savingQuotas = false;

  @override
  void dispose() {
    _freeLimitCtrl.dispose();
    _premiumLimitCtrl.dispose();
    _monthlyCapCtrl.dispose();
    super.dispose();
  }

  void _syncQuotaFields(MusaidConfig config) {
    if (_quotasSynced) return;
    _freeLimitCtrl.text = config.freeDailyAiLimit.toString();
    _premiumLimitCtrl.text = config.premiumDailyAiLimit.toString();
    _monthlyCapCtrl.text = config.monthlyCostCapUsd.toStringAsFixed(0);
    _quotasSynced = true;
  }

  Future<void> _saveQuotaSettings(MusaidConfig config) async {
    setState(() => _savingQuotas = true);
    try {
      final freeLimit = int.tryParse(_freeLimitCtrl.text.trim()) ?? 1;
      final premiumLimit = int.tryParse(_premiumLimitCtrl.text.trim()) ?? 5;
      final capUsd = double.tryParse(_monthlyCapCtrl.text.trim()) ?? 50.0;
      await ref.read(musaidServiceProvider).saveConfig(
        config.copyWith(
          freeDailyAiLimit: freeLimit.clamp(0, 20),
          premiumDailyAiLimit: premiumLimit.clamp(1, 50),
          monthlyCostCapUsd: capUsd.clamp(5.0, 5000.0),
        ),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تم تحديث إعدادات الحصص والتكلفة بنجاح'),
          backgroundColor: AppColors.statusSuccess,
        ),
      );
    } finally {
      if (mounted) setState(() => _savingQuotas = false);
    }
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
    var category = existing?.category ?? MusaidCategory.anxiety;
    var schedule = existing?.scheduleWindow ?? 'all_day';

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(
            existing == null
                ? 'إضافة اقتراح جديد · Add Suggestion'
                : 'تعديل الاقتراح · Edit Suggestion',
          ),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: titleArCtrl,
                    decoration: const InputDecoration(
                      labelText: 'عنوان الاقتراح (عربي)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: titleEnCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Suggestion Title (English)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<MusaidCategory>(
                    initialValue: category,
                    decoration: const InputDecoration(
                      labelText: 'الفئة · Category',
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
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: schedule,
                    decoration: const InputDecoration(
                      labelText: 'وقت الظهور · Schedule',
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(value: 'all_day', child: Text('طوال اليوم')),
                      DropdownMenuItem(value: 'morning', child: Text('الصباح')),
                      DropdownMenuItem(value: 'evening', child: Text('المساء')),
                      DropdownMenuItem(value: 'night', child: Text('الليل')),
                      DropdownMenuItem(value: 'exams', child: Text('الامتحانات')),
                    ],
                    onChanged: (v) {
                      if (v != null) setLocal(() => schedule = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: summaryArCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'ملخص التوجيه (عربي)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: summaryEnCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Guidance Summary (English)',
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
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );

    if (saved != true || titleArCtrl.text.trim().isEmpty) return;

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
              : 'سمعتك. خلينا نبدأ بخطوة بسيطة وهادية هسي.',
          summaryEn: summaryEnCtrl.text.trim().isNotEmpty
              ? summaryEnCtrl.text.trim()
              : 'I hear you. Let us start with one calm step right now.',
          primaryStep: MusaidStepLibrary.breathing3Min(),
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

    final config = configAsync.valueOrNull ?? MusaidConfig.defaults();
    _syncQuotaFields(config);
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
                    'البطاقات الجاهزة = 0 تكلفة AI · الكتابة الحرة مصنّفة بحد أقصى 80 توكن فقط',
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
                  DataColumn(label: Text('الاقتراح')),
                  DataColumn(label: Text('الفئة')),
                  DataColumn(label: Text('الوقت')),
                  DataColumn(label: Text('النقرات')),
                  DataColumn(label: Text('فادتني %')),
                  DataColumn(label: Text('نشط')),
                  DataColumn(label: Text('إجراءات')),
                ],
                rows: config.suggestions.map((s) {
                  final stat = suggestionStats[s.id];
                  final clicks = stat?.clicks ?? 0;
                  final rate = stat?.helpfulRate;
                  final helpfulDisplay = rate != null
                      ? '${rate.round()}% (${stat!.helpfulYes}/${stat.totalFeedback})'
                      : '${s.helpfulPercent}%';
                  return DataRow(
                    cells: [
                      DataCell(Text('${s.titleAr}\n${s.titleEn}')),
                      DataCell(Text(s.category.key)),
                      DataCell(Text(s.scheduleWindow)),
                      DataCell(Text('$clicks')),
                      DataCell(Text(helpfulDisplay)),
                      DataCell(
                        Switch(
                          value: s.isActive,
                          onChanged: (v) async {
                            final updated = config.suggestions
                                .map((e) => e.id == s.id ? e.copyWith(isActive: v) : e)
                                .toList();
                            await ref
                                .read(musaidServiceProvider)
                                .saveConfig(config.copyWith(suggestions: updated));
                          },
                        ),
                      ),
                      DataCell(
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.edit_outlined, size: 19),
                              onPressed: () =>
                                  _openSuggestionDialog(config, existing: s),
                            ),
                            IconButton(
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
                }).toList(),
              ),
            ),
          ),

          const SizedBox(height: 20),

          // Quota & Cost Settings
          _sectionCard(
            isDark: isDark,
            title: 'إعدادات الحصص وسقف التكلفة · Quotas & Cost Cap',
            trailing: ElevatedButton(
              onPressed: _savingQuotas ? null : () => _saveQuotaSettings(config),
              child: Text(_savingQuotas ? 'جاري الحفظ...' : 'حفظ الإعدادات'),
            ),
            child: Wrap(
              spacing: 16,
              runSpacing: 14,
              children: [
                SizedBox(
                  width: 220,
                  child: TextField(
                    controller: _freeLimitCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'الحد اليومي للمجاني (افتراضي 1)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                SizedBox(
                  width: 220,
                  child: TextField(
                    controller: _premiumLimitCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'الحد اليومي لبريميوم (افتراضي 5)',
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
                  width: 260,
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'موديل التصنيف (JSON 80 tokens max)',
                      border: OutlineInputBorder(),
                    ),
                    child: Text(config.classifierModel),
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
