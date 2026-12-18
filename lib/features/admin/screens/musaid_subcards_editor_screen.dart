import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../routes/app_routes.dart';
import '../../musaid_sanad/models/musaid_models.dart';
import '../../musaid_sanad/providers/musaid_provider.dart';

/// Admin CMS Editor for the 3-level Musaid Sanad sub-card tree:
/// Level 1 (parent suggestion) -> Level 2 sub-cards (4) -> Level 3 sub-cards (4)
/// -> Final Explanation & Expanded Reply card + Next Step.
/// All sub-cards start empty so the admin authors AR & EN text freely, with
/// full add, edit, delete, toggle, and reorder support without code changes.
class MusaidSubCardsEditorScreen extends ConsumerStatefulWidget {
  final MusaidConfig initialConfig;
  final String suggestionId;

  const MusaidSubCardsEditorScreen({
    super.key,
    required this.initialConfig,
    required this.suggestionId,
  });

  @override
  ConsumerState<MusaidSubCardsEditorScreen> createState() =>
      _MusaidSubCardsEditorScreenState();
}

class _MusaidSubCardsEditorScreenState
    extends ConsumerState<MusaidSubCardsEditorScreen> {
  late List<MusaidSubCard> _level2Cards;
  late MusaidSuggestion _suggestion;
  bool _saving = false;
  bool _dirty = false;
  List<({String route, String label, bool isExercise})>? _cachedTargets;

  @override
  void initState() {
    super.initState();
    _suggestion = widget.initialConfig.suggestions.firstWhere(
      (s) => s.id == widget.suggestionId,
      orElse: () => widget.initialConfig.suggestions.first,
    );
    _level2Cards = _cloneAndSort(_suggestion.subCards);
  }

  List<MusaidSubCard> _cloneAndSort(List<MusaidSubCard> list) {
    final sorted = List<MusaidSubCard>.from(list)
      ..sort((a, b) => a.order.compareTo(b.order));
    return [
      for (var i = 0; i < sorted.length; i++)
        sorted[i].copyWith(
          order: i,
          children: _sortLeafList(sorted[i].children),
        ),
    ];
  }

  List<MusaidSubCard> _sortLeafList(List<MusaidSubCard> list) {
    final sorted = List<MusaidSubCard>.from(list)
      ..sort((a, b) => a.order.compareTo(b.order));
    return [
      for (var i = 0; i < sorted.length; i++) sorted[i].copyWith(order: i),
    ];
  }

  String _genId(String prefix) =>
      '${prefix}_${DateTime.now().microsecondsSinceEpoch}';

  Future<List<({String route, String label, bool isExercise})>>
  _loadDirectContentTargets() async {
    if (_cachedTargets != null) return _cachedTargets!;
    final results = <({String route, String label, bool isExercise})>[
      (
        route: '',
        label: 'استخدام الخطوة الافتراضية للبطاقة الرئيسية',
        isExercise: false,
      ),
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
        label: 'دعم سند (دردشة مباشرة)',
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

    _cachedTargets = results;
    return results;
  }

  void _generateEmpty4x4Template() {
    final now = DateTime.now().microsecondsSinceEpoch;
    final generated = <MusaidSubCard>[];
    for (var i = 0; i < 4; i++) {
      final l3 = <MusaidSubCard>[];
      for (var j = 0; j < 4; j++) {
        l3.add(
          MusaidSubCard(
            id: 'l3_${now}_${i}_$j',
            titleAr: '',
            titleEn: '',
            explanationAr: '',
            explanationEn: '',
            order: j,
          ),
        );
      }
      generated.add(
        MusaidSubCard(
          id: 'l2_${now}_$i',
          titleAr: '',
          titleEn: '',
          children: l3,
          order: i,
        ),
      );
    }
    setState(() {
      _level2Cards = generated;
      _dirty = true;
    });
  }

  void _addLevel2Card() {
    final nextOrder = _level2Cards.length;
    setState(() {
      _level2Cards.add(
        MusaidSubCard(
          id: _genId('l2'),
          titleAr: '',
          titleEn: '',
          order: nextOrder,
        ),
      );
      _dirty = true;
    });
  }

  void _moveLevel2(int index, int delta) {
    final target = index + delta;
    if (target < 0 || target >= _level2Cards.length) return;
    setState(() {
      final item = _level2Cards.removeAt(index);
      _level2Cards.insert(target, item);
      _level2Cards = [
        for (var i = 0; i < _level2Cards.length; i++)
          _level2Cards[i].copyWith(order: i),
      ];
      _dirty = true;
    });
  }

  void _deleteLevel2(int index) {
    setState(() {
      _level2Cards.removeAt(index);
      _level2Cards = [
        for (var i = 0; i < _level2Cards.length; i++)
          _level2Cards[i].copyWith(order: i),
      ];
      _dirty = true;
    });
  }

  void _addLevel3Card(int l2Index) {
    final l2 = _level2Cards[l2Index];
    final next = List<MusaidSubCard>.from(l2.children)
      ..add(
        MusaidSubCard(
          id: _genId('l3'),
          titleAr: '',
          titleEn: '',
          explanationAr: '',
          explanationEn: '',
          order: l2.children.length,
        ),
      );
    setState(() {
      _level2Cards[l2Index] = l2.copyWith(children: next);
      _dirty = true;
    });
  }

  void _moveLevel3(int l2Index, int l3Index, int delta) {
    final l2 = _level2Cards[l2Index];
    final list = List<MusaidSubCard>.from(l2.children);
    final target = l3Index + delta;
    if (target < 0 || target >= list.length) return;
    final item = list.removeAt(l3Index);
    list.insert(target, item);
    final reindexed = [
      for (var i = 0; i < list.length; i++) list[i].copyWith(order: i),
    ];
    setState(() {
      _level2Cards[l2Index] = l2.copyWith(children: reindexed);
      _dirty = true;
    });
  }

  void _deleteLevel3(int l2Index, int l3Index) {
    final l2 = _level2Cards[l2Index];
    final list = List<MusaidSubCard>.from(l2.children)..removeAt(l3Index);
    final reindexed = [
      for (var i = 0; i < list.length; i++) list[i].copyWith(order: i),
    ];
    setState(() {
      _level2Cards[l2Index] = l2.copyWith(children: reindexed);
      _dirty = true;
    });
  }

  Future<void> _editLevel2Dialog(int l2Index) async {
    final current = _level2Cards[l2Index];
    final titleArCtrl = TextEditingController(text: current.titleAr);
    final titleEnCtrl = TextEditingController(text: current.titleEn);
    final explArCtrl = TextEditingController(text: current.explanationAr);
    final explEnCtrl = TextEditingController(text: current.explanationEn);

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('تعديل بطاقة المستوى 2 (#${l2Index + 1})'),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleArCtrl,
                  decoration: const InputDecoration(
                    labelText: 'نص البطاقة الفرعية (عربي)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: titleEnCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Sub-Card Title (English)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: explArCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText:
                        'شرح احتياطي (عربي — اختياري، يظهر فقط إن لم تُضف بطاقات مستوى 3)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: explEnCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText:
                        'Fallback explanation (English — optional if Level 3 cards exist)',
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
            child: const Text('تطبيق'),
          ),
        ],
      ),
    );

    if (saved == true && mounted) {
      setState(() {
        _level2Cards[l2Index] = current.copyWith(
          titleAr: titleArCtrl.text.trim(),
          titleEn: titleEnCtrl.text.trim(),
          explanationAr: explArCtrl.text.trim(),
          explanationEn: explEnCtrl.text.trim(),
        );
        _dirty = true;
      });
    }
    titleArCtrl.dispose();
    titleEnCtrl.dispose();
    explArCtrl.dispose();
    explEnCtrl.dispose();
  }

  Future<void> _editLevel3Dialog(int l2Index, int l3Index) async {
    final l2 = _level2Cards[l2Index];
    final current = l2.children[l3Index];

    final titleArCtrl = TextEditingController(text: current.titleAr);
    final titleEnCtrl = TextEditingController(text: current.titleEn);
    final explArCtrl = TextEditingController(text: current.explanationAr);
    final explEnCtrl = TextEditingController(text: current.explanationEn);
    final stepTitleArCtrl = TextEditingController(
      text: current.nextStep?.titleAr ?? '',
    );
    final stepTitleEnCtrl = TextEditingController(
      text: current.nextStep?.titleEn ?? '',
    );
    final stepSubArCtrl = TextEditingController(
      text: current.nextStep?.subtitleAr ?? '',
    );
    final stepSubEnCtrl = TextEditingController(
      text: current.nextStep?.subtitleEn ?? '',
    );

    var selectedRoute = current.nextStep?.route ?? '';
    var stepIsExercise = current.nextStep?.isExercise ?? false;

    final targets = List<({String route, String label, bool isExercise})>.from(
      await _loadDirectContentTargets(),
    );
    if (!mounted) return;
    if (selectedRoute.isNotEmpty &&
        !targets.any((t) => t.route == selectedRoute)) {
      targets.insert(1, (
        route: selectedRoute,
        label: 'رابط حالي: $selectedRoute',
        isExercise: stepIsExercise,
      ));
    }

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(
            'بطاقة المستوى 3 (#${l3Index + 1}) + بطاقة الشرح والخطوة التالية',
          ),
          content: SizedBox(
            width: 580,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: titleArCtrl,
                    decoration: const InputDecoration(
                      labelText: 'عنوان بطاقة المستوى 3 (عربي)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: titleEnCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Level 3 Sub-Card Title (English)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Divider(),
                  const SizedBox(height: 6),
                  const Text(
                    'بطاقة الشرح والرد الموسّع (تظهر بعد اختيار هذه البطاقة — 0 تكلفة AI)',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: explArCtrl,
                    maxLines: 5,
                    decoration: const InputDecoration(
                      labelText: 'الشرح والرد الموسّع (عربي)',
                      alignLabelWithHint: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: explEnCtrl,
                    maxLines: 5,
                    decoration: const InputDecoration(
                      labelText: 'Expanded Explanation & Reply (English)',
                      alignLabelWithHint: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Divider(),
                  const SizedBox(height: 6),
                  const Text(
                    'الخطوة التالية المناسبة (اختياري)',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    initialValue: selectedRoute,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'الوجهة داخل التطبيق',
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
                        selectedRoute = chosen.route;
                        stepIsExercise = chosen.isExercise;
                        if (chosen.route.isNotEmpty &&
                            stepTitleArCtrl.text.trim().isEmpty) {
                          stepTitleArCtrl.text = chosen.label.contains(': ')
                              ? chosen.label.split(': ').skip(1).join(': ')
                              : chosen.label;
                        }
                      });
                    },
                  ),
                  if (selectedRoute.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: stepTitleArCtrl,
                            decoration: const InputDecoration(
                              labelText: 'عنوان زر الخطوة (عربي)',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: stepTitleEnCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Step Button Title (English)',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: stepSubArCtrl,
                            decoration: const InputDecoration(
                              labelText: 'وصف الخطوة (عربي)',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: stepSubEnCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Step Subtitle (English)',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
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
              child: const Text('تطبيق'),
            ),
          ],
        ),
      ),
    );

    if (saved == true && mounted) {
      final MusaidStepAction? nextStep = selectedRoute.isEmpty
          ? null
          : MusaidStepAction(
              id: current.nextStep?.id ?? _genId('step'),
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
              route: selectedRoute,
              iconName: selectedRoute == AppRoutes.userSupportChat
                  ? 'support_agent'
                  : (stepIsExercise ? 'self_improvement' : 'spa'),
              isExercise: stepIsExercise,
            );

      final updatedChildren = List<MusaidSubCard>.from(l2.children);
      updatedChildren[l3Index] = current.copyWith(
        titleAr: titleArCtrl.text.trim(),
        titleEn: titleEnCtrl.text.trim(),
        explanationAr: explArCtrl.text.trim(),
        explanationEn: explEnCtrl.text.trim(),
        nextStep: nextStep,
        clearNextStep: nextStep == null,
      );
      setState(() {
        _level2Cards[l2Index] = l2.copyWith(children: updatedChildren);
        _dirty = true;
      });
    }

    titleArCtrl.dispose();
    titleEnCtrl.dispose();
    explArCtrl.dispose();
    explEnCtrl.dispose();
    stepTitleArCtrl.dispose();
    stepTitleEnCtrl.dispose();
    stepSubArCtrl.dispose();
    stepSubEnCtrl.dispose();
  }

  Future<void> _saveAll() async {
    setState(() => _saving = true);
    try {
      final latestConfig =
          ref.read(musaidConfigProvider).valueOrNull ?? widget.initialConfig;
      final reindexed = _cloneAndSort(_level2Cards);
      final updatedSuggestions = latestConfig.suggestions.map((s) {
        if (s.id == widget.suggestionId) {
          return s.copyWith(subCards: reindexed);
        }
        return s;
      }).toList();

      await ref
          .read(musaidServiceProvider)
          .saveConfig(latestConfig.copyWith(suggestions: updatedSuggestions));

      if (!mounted) return;
      setState(() {
        _level2Cards = reindexed;
        _dirty = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تم حفظ البطاقات الفرعية (3 مستويات) بنجاح'),
          backgroundColor: AppColors.statusSuccess,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تعذر حفظ البطاقات الفرعية: $e'),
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
    final totalL3 = _level2Cards.fold<int>(
      0,
      (sum, item) => sum + item.children.length,
    );

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'بطاقات السلسلة (3 مستويات): ${_suggestion.titleAr}',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            Text(
              '${_suggestion.titleEn} · المستوى 2: ${_level2Cards.length} · المستوى 3: $totalL3',
              style: TextStyle(
                fontSize: 12,
                color: isDark ? Colors.grey[400] : Colors.grey[600],
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: ElevatedButton.icon(
              onPressed: _saving ? null : _saveAll,
              icon: _saving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.save_rounded, size: 18),
              label: Text(_saving ? 'جاري الحفظ...' : 'حفظ التغييرات'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
              ),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 980),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_dirty)
                  Container(
                    margin: const EdgeInsets.only(bottom: 16),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF3C7),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFF59E0B)),
                    ),
                    child: const Row(
                      children: [
                        Icon(
                          Icons.info_outline_rounded,
                          color: Color(0xFFB45309),
                          size: 18,
                        ),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'لديك تعديلات غير محفوظة — اضغط «حفظ التغييرات» بالأعلى لتثبيتها في التطبيق.',
                            style: TextStyle(
                              color: Color(0xFF92400E),
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                // Top helper card + actions
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1E293B) : Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: isDark
                          ? const Color(0xFF334155)
                          : const Color(0xFFE2E8F0),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'رحلة البطاقات الفرعية (0 تكلفة ذكاء اصطناعي)',
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'البطاقة الأولى تقود إلى 4 بطاقات في المستوى الثاني، وكل بطاقة تقود إلى 4 بطاقات في المستوى الثالث، ثم تظهر بطاقة الشرح والرد الموسّع مع الخطوة التالية المناسبة. جميع النصوص تبدأ فارغة لتكتبها بالعربية والإنجليزية بحرية.',
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.5,
                          color: isDark ? Colors.grey[300] : Colors.grey[700],
                        ),
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          ElevatedButton.icon(
                            onPressed: _addLevel2Card,
                            icon: const Icon(Icons.add_rounded, size: 18),
                            label: const Text('إضافة بطاقة مستوى 2'),
                          ),
                          if (_level2Cards.isEmpty)
                            OutlinedButton.icon(
                              onPressed: _generateEmpty4x4Template,
                              icon: const Icon(
                                Icons.grid_view_rounded,
                                size: 18,
                              ),
                              label: const Text(
                                'إنشاء هيكل 4×4 فارغ جاهز للتعبئة',
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                if (_level2Cards.isEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      vertical: 48,
                      horizontal: 24,
                    ),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF1E293B) : Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: isDark
                            ? const Color(0xFF334155)
                            : const Color(0xFFE2E8F0),
                      ),
                    ),
                    child: Column(
                      children: [
                        Icon(
                          Icons.account_tree_outlined,
                          size: 46,
                          color: isDark ? Colors.grey[500] : Colors.grey[400],
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'لا توجد بطاقات فرعية بعد (فارغة)',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'اضغط «إنشاء هيكل 4×4 فارغ» لإنشاء 4 بطاقات مستوى 2 × 4 بطاقات مستوى 3 فارغة فوراً، أو أضف بطاقة مستوى 2 يدوياً.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            color: isDark ? Colors.grey[400] : Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  ...List.generate(_level2Cards.length, (l2Idx) {
                    final l2 = _level2Cards[l2Idx];
                    final hasTitle = l2.hasTitle;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF1E293B) : Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: isDark
                              ? const Color(0xFF334155)
                              : const Color(0xFFE2E8F0),
                        ),
                      ),
                      child: ExpansionTile(
                        initiallyExpanded: true,
                        tilePadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 6,
                        ),
                        childrenPadding: const EdgeInsets.fromLTRB(
                          16,
                          0,
                          16,
                          16,
                        ),
                        leading: CircleAvatar(
                          radius: 16,
                          backgroundColor: AppColors.primary.withValues(
                            alpha: 0.14,
                          ),
                          child: Text(
                            '${l2Idx + 1}',
                            style: const TextStyle(
                              color: AppColors.primary,
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        title: Text(
                          hasTitle
                              ? '${l2.titleAr.isNotEmpty ? l2.titleAr : "(بدون عربي)"}  ·  ${l2.titleEn.isNotEmpty ? l2.titleEn : "(No EN)"}'
                              : 'بطاقة مستوى 2 فارغة (#${l2Idx + 1}) — اضغط تعديل لإضافة النص',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14.5,
                            color: hasTitle
                                ? null
                                : (isDark
                                      ? Colors.amber[300]
                                      : Colors.amber[800]),
                          ),
                        ),
                        subtitle: Text(
                          'بطاقات المستوى 3: ${l2.children.length} / 4 · ${l2.isActive ? "نشط" : "مخفي"}',
                          style: const TextStyle(fontSize: 12),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'رفع للأعلى',
                              icon: const Icon(
                                Icons.arrow_upward_rounded,
                                size: 18,
                              ),
                              onPressed: l2Idx == 0
                                  ? null
                                  : () => _moveLevel2(l2Idx, -1),
                            ),
                            IconButton(
                              tooltip: 'إنزال للأسفل',
                              icon: const Icon(
                                Icons.arrow_downward_rounded,
                                size: 18,
                              ),
                              onPressed: l2Idx == _level2Cards.length - 1
                                  ? null
                                  : () => _moveLevel2(l2Idx, 1),
                            ),
                            Switch(
                              value: l2.isActive,
                              onChanged: (v) {
                                setState(() {
                                  _level2Cards[l2Idx] = l2.copyWith(
                                    isActive: v,
                                  );
                                  _dirty = true;
                                });
                              },
                            ),
                            IconButton(
                              tooltip: 'تعديل نص بطاقة المستوى 2',
                              icon: const Icon(Icons.edit_outlined, size: 19),
                              onPressed: () => _editLevel2Dialog(l2Idx),
                            ),
                            IconButton(
                              tooltip: 'حذف بطاقة المستوى 2',
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                size: 19,
                                color: AppColors.statusDanger,
                              ),
                              onPressed: () => _deleteLevel2(l2Idx),
                            ),
                          ],
                        ),
                        children: [
                          const Divider(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'بطاقات المستوى 3 التابعة (${l2.children.length})',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                              TextButton.icon(
                                onPressed: () => _addLevel3Card(l2Idx),
                                icon: const Icon(Icons.add_rounded, size: 16),
                                label: const Text('إضافة بطاقة مستوى 3'),
                              ),
                            ],
                          ),
                          if (l2.children.isEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: Text(
                                'لا توجد بطاقات مستوى 3 بعد — أضف حتى 4 بطاقات فرعية ثم أدخل الشرح الموسّع والخطوة التالية لكل بطاقة.',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: isDark
                                      ? Colors.grey[400]
                                      : Colors.grey[600],
                                ),
                              ),
                            )
                          else
                            ...List.generate(l2.children.length, (l3Idx) {
                              final l3 = l2.children[l3Idx];
                              return Container(
                                margin: const EdgeInsets.only(top: 8),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? const Color(0xFF0F172A)
                                      : const Color(0xFFF8FAFC),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: isDark
                                        ? const Color(0xFF334155)
                                        : const Color(0xFFE2E8F0),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Text(
                                      '${l2Idx + 1}.${l3Idx + 1}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        color: Color(0xFF0EA5A4),
                                        fontSize: 12.5,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            l3.hasTitle
                                                ? '${l3.titleAr.isNotEmpty ? l3.titleAr : "(بدون عربي)"}  ·  ${l3.titleEn.isNotEmpty ? l3.titleEn : "(No EN)"}'
                                                : 'بطاقة مستوى 3 فارغة — اضغط تعديل لإضافة النص والشرح',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 13.5,
                                              color: l3.hasTitle
                                                  ? null
                                                  : (isDark
                                                        ? Colors.amber[300]
                                                        : Colors.amber[800]),
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Wrap(
                                            spacing: 8,
                                            runSpacing: 4,
                                            children: [
                                              _miniTag(
                                                l3.hasExplanation
                                                    ? 'الشرح الموسّع: جاهز ✓'
                                                    : 'الشرح الموسّع: فارغ',
                                                l3.hasExplanation
                                                    ? const Color(0xFF10B981)
                                                    : Colors.grey,
                                              ),
                                              _miniTag(
                                                l3.nextStep != null
                                                    ? 'الخطوة التالية: ${l3.nextStep!.titleAr}'
                                                    : 'الخطوة التالية: الافتراضية',
                                                const Color(0xFF0EA5A4),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: 'رفع للأعلى',
                                      icon: const Icon(
                                        Icons.arrow_upward_rounded,
                                        size: 16,
                                      ),
                                      onPressed: l3Idx == 0
                                          ? null
                                          : () => _moveLevel3(l2Idx, l3Idx, -1),
                                    ),
                                    IconButton(
                                      tooltip: 'إنزال للأسفل',
                                      icon: const Icon(
                                        Icons.arrow_downward_rounded,
                                        size: 16,
                                      ),
                                      onPressed:
                                          l3Idx == l2.children.length - 1
                                          ? null
                                          : () => _moveLevel3(l2Idx, l3Idx, 1),
                                    ),
                                    Switch(
                                      value: l3.isActive,
                                      onChanged: (v) {
                                        final next = List<MusaidSubCard>.from(
                                          l2.children,
                                        );
                                        next[l3Idx] = l3.copyWith(isActive: v);
                                        setState(() {
                                          _level2Cards[l2Idx] = l2.copyWith(
                                            children: next,
                                          );
                                          _dirty = true;
                                        });
                                      },
                                    ),
                                    IconButton(
                                      tooltip:
                                          'تعديل البطاقة والشرح والخطوة التالية',
                                      icon: const Icon(
                                        Icons.edit_outlined,
                                        size: 18,
                                      ),
                                      onPressed: () =>
                                          _editLevel3Dialog(l2Idx, l3Idx),
                                    ),
                                    IconButton(
                                      tooltip: 'حذف بطاقة المستوى 3',
                                      icon: const Icon(
                                        Icons.delete_outline_rounded,
                                        size: 18,
                                        color: AppColors.statusDanger,
                                      ),
                                      onPressed: () =>
                                          _deleteLevel3(l2Idx, l3Idx),
                                    ),
                                  ],
                                ),
                              );
                            }),
                        ],
                      ),
                    );
                  }),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _miniTag(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}
