import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../musaid_sanad/models/musaid_models.dart';
import '../../musaid_sanad/providers/musaid_provider.dart';

/// Admin Card Editor with live Arabic + English mobile preview so Mohaned
/// can edit copy, switch dialects (Sudanese / MSA / English), choose the 3
/// Home quick chips, and update schedule/toggles without an app release.
class MusaidCardEditorScreen extends ConsumerStatefulWidget {
  final MusaidConfig initialConfig;

  const MusaidCardEditorScreen({
    super.key,
    required this.initialConfig,
  });

  @override
  ConsumerState<MusaidCardEditorScreen> createState() =>
      _MusaidCardEditorScreenState();
}

class _MusaidCardEditorScreenState
    extends ConsumerState<MusaidCardEditorScreen> {
  late final TextEditingController _titleArCtrl;
  late final TextEditingController _titleEnCtrl;
  late final TextEditingController _questionArCtrl;
  late final TextEditingController _questionEnCtrl;
  late final TextEditingController _placeholderArCtrl;
  late final TextEditingController _placeholderEnCtrl;
  late final TextEditingController _privacyArCtrl;
  late final TextEditingController _privacyEnCtrl;

  late List<String> _homeSuggestionIds;
  late bool _enabled;
  late bool _postMoodEnabled;
  late bool _nextDayFollowUpEnabled;
  late bool _firstUseCoinEnabled;
  late String _displaySchedule;
  late String _seasonalTag;
  late String _conversionCopyVariant;
  bool _previewArabic = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final c = widget.initialConfig;
    _titleArCtrl = TextEditingController(text: c.titleAr);
    _titleEnCtrl = TextEditingController(text: c.titleEn);
    _questionArCtrl = TextEditingController(text: c.questionAr);
    _questionEnCtrl = TextEditingController(text: c.questionEn);
    _placeholderArCtrl = TextEditingController(text: c.placeholderAr);
    _placeholderEnCtrl = TextEditingController(text: c.placeholderEn);
    _privacyArCtrl = TextEditingController(text: c.privacyLineAr);
    _privacyEnCtrl = TextEditingController(text: c.privacyLineEn);
    _homeSuggestionIds = List<String>.from(c.homeSuggestionIds);
    _enabled = c.enabled;
    _postMoodEnabled = c.postMoodEnabled;
    _nextDayFollowUpEnabled = c.nextDayFollowUpEnabled;
    _firstUseCoinEnabled = c.firstUseCoinEnabled;
    _displaySchedule = c.displaySchedule;
    _seasonalTag = c.seasonalTag;
    _conversionCopyVariant = c.conversionCopyVariant;
  }

  @override
  void dispose() {
    _titleArCtrl.dispose();
    _titleEnCtrl.dispose();
    _questionArCtrl.dispose();
    _questionEnCtrl.dispose();
    _placeholderArCtrl.dispose();
    _placeholderEnCtrl.dispose();
    _privacyArCtrl.dispose();
    _privacyEnCtrl.dispose();
    super.dispose();
  }

  MusaidConfig _buildDraft() {
    return widget.initialConfig.copyWith(
      titleAr: _titleArCtrl.text.trim(),
      titleEn: _titleEnCtrl.text.trim(),
      questionAr: _questionArCtrl.text.trim(),
      questionEn: _questionEnCtrl.text.trim(),
      placeholderAr: _placeholderArCtrl.text.trim(),
      placeholderEn: _placeholderEnCtrl.text.trim(),
      privacyLineAr: _privacyArCtrl.text.trim(),
      privacyLineEn: _privacyEnCtrl.text.trim(),
      homeSuggestionIds: _homeSuggestionIds,
      enabled: _enabled,
      postMoodEnabled: _postMoodEnabled,
      nextDayFollowUpEnabled: _nextDayFollowUpEnabled,
      firstUseCoinEnabled: _firstUseCoinEnabled,
      displaySchedule: _displaySchedule,
      seasonalTag: _seasonalTag,
      conversionCopyVariant: _conversionCopyVariant,
    );
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await ref.read(musaidServiceProvider).saveConfig(_buildDraft());
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تم حفظ ونشر بطاقة مساعد سند بنجاح / Card published'),
          backgroundColor: AppColors.statusSuccess,
        ),
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('فشل الحفظ: $e'),
          backgroundColor: AppColors.statusDanger,
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isWide = MediaQuery.sizeOf(context).width >= 960;

    return Scaffold(
      appBar: AppBar(
        title: const Text('محرر بطاقة مساعد سند · Card Editor'),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: ElevatedButton.icon(
              onPressed: _saving ? null : _save,
              icon: _saving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.publish_rounded, size: 18),
              label: const Text('حفظ ونشر · Publish'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
              ),
            ),
          ),
        ],
      ),
      body: isWide
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 6, child: _buildForm(isDark)),
                const VerticalDivider(width: 1),
                Expanded(flex: 4, child: _buildLivePreview(isDark)),
              ],
            )
          : ListView(
              children: [
                _buildLivePreview(isDark),
                const Divider(height: 1),
                _buildForm(isDark),
              ],
            ),
    );
  }

  Widget _buildForm(bool isDark) {
    final activeSuggestions = widget.initialConfig.suggestions
        .where((s) => s.isActive)
        .toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'نصوص البطاقة (عربي + إنجليزي) · Copy (AR + EN)',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
          ),
          const SizedBox(height: 4),
          const Text(
            'عدّل اللهجة (سوداني / فصحى / إنجليزي) في أي وقت بدون تحديث للتطبيق.',
            style: TextStyle(fontSize: 12.5, color: Colors.grey),
          ),
          const SizedBox(height: 14),
          _field(_titleArCtrl, 'العنوان (عربي)', 'مساعد سند'),
          _field(_titleEnCtrl, 'Title (English)', 'Sanad Assistant'),
          _field(
            _questionArCtrl,
            'السؤال الرئيسي (عربي)',
            'شنو محتاج هسي؟ اكتب إحساسك',
          ),
          _field(
            _questionEnCtrl,
            'Main Question (English)',
            'What do you need right now? Write how you feel',
          ),
          _field(
            _placeholderArCtrl,
            'النص التوضيحي داخل المربع (عربي)',
            'مثال: قلقان وما قادر أنوم...',
          ),
          _field(
            _placeholderEnCtrl,
            'Input Placeholder (English)',
            "Example: I'm anxious and can't sleep...",
          ),
          _field(
            _privacyArCtrl,
            'سطر الخصوصية (عربي)',
            'كلامك ما بيتنشر ولا بيظهر باسمك',
          ),
          _field(
            _privacyEnCtrl,
            'Privacy Line (English)',
            'Your words are never posted or shown with your name',
          ),

          const SizedBox(height: 18),
          const Text(
            'الاقتراحات الثلاثة الظاهرة في الرئيسية · 3 Home Quick Chips',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: activeSuggestions.map((s) {
              final selected = _homeSuggestionIds.contains(s.id);
              return FilterChip(
                label: Text('${s.titleAr} · ${s.titleEn}'),
                selected: selected,
                onSelected: (value) {
                  setState(() {
                    if (value) {
                      if (_homeSuggestionIds.length < 3) {
                        _homeSuggestionIds.add(s.id);
                      } else {
                        _homeSuggestionIds
                          ..removeAt(0)
                          ..add(s.id);
                      }
                    } else {
                      _homeSuggestionIds.remove(s.id);
                    }
                  });
                },
              );
            }).toList(),
          ),

          const SizedBox(height: 18),
          DropdownButtonFormField<String>(
            initialValue: _displaySchedule,
            decoration: const InputDecoration(
              labelText: 'جدول الظهور · Display Schedule',
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(value: 'all_day', child: Text('طوال اليوم · All day')),
              DropdownMenuItem(value: 'morning', child: Text('الصباح · Morning')),
              DropdownMenuItem(value: 'evening', child: Text('المساء · Evening')),
              DropdownMenuItem(value: 'night', child: Text('الليل · Night')),
              DropdownMenuItem(value: 'exams', child: Text('فترة الامتحانات · Exams')),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _displaySchedule = v);
            },
          ),

          const SizedBox(height: 14),
          DropdownButtonFormField<String>(
            initialValue: _seasonalTag,
            decoration: const InputDecoration(
              labelText: 'الموسم الحالي · Seasonal Boost',
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(value: 'none', child: Text('عادي · Standard')),
              DropdownMenuItem(value: 'exams', child: Text('موسم الامتحانات · Exam Season')),
              DropdownMenuItem(value: 'ramadan', child: Text('رمضان · Ramadan')),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _seasonalTag = v);
            },
          ),

          const SizedBox(height: 14),
          DropdownButtonFormField<String>(
            initialValue: _conversionCopyVariant,
            decoration: const InputDecoration(
              labelText: 'اختبار نص التحويل (A/B) · Conversion Copy Variant',
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(
                value: 'A',
                child: Text('النسخة A — عايز خطة أسبوع كاملة؟'),
              ),
              DropdownMenuItem(
                value: 'B',
                child: Text('النسخة B — خلّي الهدوء ده يستمر (خطة 7 أيام)'),
              ),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _conversionCopyVariant = v);
            },
          ),

          const SizedBox(height: 16),
          SwitchListTile(
            title: const Text('تفعيل بطاقة مساعد سند · Enable Card'),
            value: _enabled,
            onChanged: (v) => setState(() => _enabled = v),
          ),
          SwitchListTile(
            title: const Text('بطاقة ما بعد تسجيل المزاج · Post-Mood Follow-Up'),
            value: _postMoodEnabled,
            onChanged: (v) => setState(() => _postMoodEnabled = v),
          ),
          SwitchListTile(
            title: const Text('إشعار متابعة اليوم التالي (بدون AI) · Next-Day Template Follow-Up'),
            value: _nextDayFollowUpEnabled,
            onChanged: (v) => setState(() => _nextDayFollowUpEnabled = v),
          ),
          SwitchListTile(
            title: const Text('عملة ذهبية (+1) لأول استخدام · First-Use Gold Coin'),
            value: _firstUseCoinEnabled,
            onChanged: (v) => setState(() => _firstUseCoinEnabled = v),
          ),
          const ListTile(
            leading: Icon(Icons.mic_off_rounded, color: Colors.grey),
            title: Text('الإدخال الصوتي · Voice Input'),
            subtitle: Text(
              'مغلق حالياً لتوفير مساحة قاعدة البيانات والتكلفة (قرار الإدارة)',
            ),
            trailing: Switch(value: false, onChanged: null),
          ),
        ],
      ),
    );
  }

  Widget _field(TextEditingController ctrl, String label, String hint) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: ctrl,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          border: const OutlineInputBorder(),
          isDense: true,
        ),
      ),
    );
  }

  Widget _buildLivePreview(bool isDark) {
    final draft = _buildDraft();
    final chips = draft.suggestions
        .where((s) => draft.homeSuggestionIds.contains(s.id))
        .take(3)
        .toList();

    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'معاينة فورية · Live Mobile Preview',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                ),
              ),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: true, label: Text('عربي')),
                  ButtonSegment(value: false, label: Text('EN')),
                ],
                selected: {_previewArabic},
                onSelectionChanged: (s) =>
                    setState(() => _previewArabic = s.first),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Directionality(
            textDirection: _previewArabic
                ? TextDirection.rtl
                : TextDirection.ltr,
            child: Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: isDark
                      ? const [Color(0xFF13262E), Color(0xFF16202A)]
                      : const [Color(0xFFECF9F8), Color(0xFFF3F8FF)],
                ),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: const Color(0xFFBEE5E3)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    draft.title(_previewArabic),
                    style: const TextStyle(
                      color: Color(0xFF0F766E),
                      fontWeight: FontWeight.w800,
                      fontSize: 13.5,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    draft.question(_previewArabic),
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 17,
                      color: isDark ? Colors.white : const Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF0F1B22) : Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFD3E7E6)),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            draft.placeholder(_previewArabic),
                            style: const TextStyle(
                              color: Color(0xFF64748B),
                              fontSize: 13,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primary,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            _previewArabic ? 'ابدأ' : 'Start',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: chips
                        .map(
                          (c) => Chip(
                            label: Text(
                              c.title(_previewArabic),
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      const Icon(
                        Icons.lock_outline_rounded,
                        size: 13,
                        color: Color(0xFF64748B),
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          draft.privacyLine(_previewArabic),
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
