import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';

enum AdminTemplateCategory {
  notification('notification', 'قوالب الإشعارات', 'Notification Templates'),
  supportReply('support_reply', 'قوالب ردود الدعم', 'Support Reply Templates'),
  content('content', 'قوالب المحتوى', 'Content Templates');

  final String key;
  final String labelAr;
  final String labelEn;

  const AdminTemplateCategory(this.key, this.labelAr, this.labelEn);
}

class AdminSavedTemplate {
  final String id;
  final AdminTemplateCategory category;
  final String name;
  final String title;
  final String body;
  final bool isBuiltIn;

  const AdminSavedTemplate({
    required this.id,
    required this.category,
    required this.name,
    required this.title,
    required this.body,
    this.isBuiltIn = false,
  });

  factory AdminSavedTemplate.fromDoc(
    DocumentSnapshot<Map<String, dynamic>> doc,
    AdminTemplateCategory fallbackCategory,
  ) {
    final d = doc.data() ?? const <String, dynamic>{};
    final rawCat = (d['category'] as String? ?? '').trim();
    final cat = AdminTemplateCategory.values.firstWhere(
      (c) => c.key == rawCat,
      orElse: () => fallbackCategory,
    );
    return AdminSavedTemplate(
      id: doc.id,
      category: cat,
      name: (d['name'] as String? ?? '').trim(),
      title: (d['title'] as String? ?? '').trim(),
      body: (d['body'] as String? ?? '').trim(),
      isBuiltIn: false,
    );
  }
}

/// Built-in Arabic starter templates so the library is immediately useful
/// even before admins add custom entries to `admin_templates`.
List<AdminSavedTemplate> builtInTemplatesFor(AdminTemplateCategory category) {
  switch (category) {
    case AdminTemplateCategory.notification:
      return const [
        AdminSavedTemplate(
          id: 'builtin_notif_profile',
          category: AdminTemplateCategory.notification,
          name: 'تذكير إكمال الملف الشخصي',
          title: 'أكمل ملفك في سند لتجربة مخصصة لك',
          body:
              'خطوة واحدة متبقية لإكمال ملفك والاستفادة الكاملة من مساعد سند والتمارين اليومية.',
          isBuiltIn: true,
        ),
        AdminSavedTemplate(
          id: 'builtin_notif_challenge',
          category: AdminTemplateCategory.notification,
          name: 'تحدي اليوم جاهز',
          title: 'تحدي اليوم بانتظارك 🌿',
          body:
              'دقيقة واحدة لنفسك تصنع فرقاً — افتح تحدي اليوم واكسب عملة ذهبية جديدة.',
          isBuiltIn: true,
        ),
        AdminSavedTemplate(
          id: 'builtin_notif_content',
          category: AdminTemplateCategory.notification,
          name: 'إعلان مقال أو تمرين جديد',
          title: 'محتوى جديد لراحتك النفسية في سند',
          body:
              'أضفنا لك اليوم مادة جديدة تساعدك على الهدوء وتنظيم أفكارك — اضغط لفتحها مباشرة.',
          isBuiltIn: true,
        ),
        AdminSavedTemplate(
          id: 'builtin_notif_coins',
          category: AdminTemplateCategory.notification,
          name: 'تنبيه خصم العملات الذهبية',
          title: 'مكافأتك بالعملات الذهبية جاهزة!',
          body:
              'تقديراً لاستمرارك في سند، يمكنك الاستفادة من خصمك على جلستك القادمة مع أحد الأخصائيين.',
          isBuiltIn: true,
        ),
      ];
    case AdminTemplateCategory.supportReply:
      return const [
        AdminSavedTemplate(
          id: 'builtin_support_welcome',
          category: AdminTemplateCategory.supportReply,
          name: 'ترحيب واستلام الرسالة',
          title: 'ترحيب',
          body:
              'أهلاً بك في فريق دعم سند 🌿 وصلتنا رسالتك وسنتابعها معك خطوة بخطوة بكل سرية واهتمام.',
          isBuiltIn: true,
        ),
        AdminSavedTemplate(
          id: 'builtin_support_booking',
          category: AdminTemplateCategory.supportReply,
          name: 'توجيه لحجز جلسة أخصائي',
          title: 'حجز جلسة',
          body:
              'يسعدنا مساعدتك في اختيار الأخصائي الأنسب لك. يمكنك تصفح الأخصائيين المتاحين واختيار الوقت المناسب مباشرة من قسم الأخصائيين، أو أخبرنا بتفضيلك لنساعدك في التنسيق.',
          isBuiltIn: true,
        ),
        AdminSavedTemplate(
          id: 'builtin_support_billing',
          category: AdminTemplateCategory.supportReply,
          name: 'متابعة الدفع أو الاشتراك',
          title: 'الاشتراك والدفع',
          body:
              'شكراً لتواصلك بخصوص الاشتراك. يرجى تزويدنا برقم الإيصال أو البريد الإلكتروني المسجل في حسابك وسنقوم بالمراجعة والتفعيل في أقرب وقت.',
          isBuiltIn: true,
        ),
        AdminSavedTemplate(
          id: 'builtin_support_calm',
          category: AdminTemplateCategory.supportReply,
          name: 'طمأنة ومتابعة سريعة',
          title: 'متابعة',
          body:
              'نحن معك ولا داعي للقلق. خذ نفساً عميقاً، وسنتواصل معك فوراً لمتابعة طلبك والتأكد من حصولك على الدعم المناسب.',
          isBuiltIn: true,
        ),
      ];
    case AdminTemplateCategory.content:
      return const [
        AdminSavedTemplate(
          id: 'builtin_content_article',
          category: AdminTemplateCategory.content,
          name: 'هيكل مقال نفسي مختصر',
          title: 'كيف تتعامل مع ضغوط اليوم بهدوء؟',
          body:
              '١. الفكرة الأساسية: التوتر استجابة طبيعية يمكن تنظيمها.\n٢. خطوات عملية: تنفس بعمق لـ ٤ ثوانٍ، اكتب ما يشغلك، وقسّم المهام.\n٣. تذكير لطيف: لست وحدك، وسند معك دائماً.',
          isBuiltIn: true,
        ),
        AdminSavedTemplate(
          id: 'builtin_content_exercise',
          category: AdminTemplateCategory.content,
          name: 'تمرين تهدئة 3 دقائق',
          title: 'تمرين التأريض السريع (5-4-3-2-1)',
          body:
              'انظر حولك ولاحظ:\n• 5 أشياء تراها\n• 4 أشياء تلمسها\n• 3 أصوات تسمعها\n• شيئين تشمهما\n• شيئاً واحداً تتذوقه أو تمتن له الآن.',
          isBuiltIn: true,
        ),
      ];
  }
}

/// Opens the Saved Templates Library dialog backed by Firestore `admin_templates`.
/// Returns the selected [AdminSavedTemplate] or `null` if cancelled.
Future<AdminSavedTemplate?> showAdminTemplatesDialog(
  BuildContext context, {
  required AdminTemplateCategory category,
  required bool isAr,
  String? initialTitle,
  String? initialBody,
}) {
  return showDialog<AdminSavedTemplate>(
    context: context,
    builder: (ctx) => _AdminTemplatesDialog(
      category: category,
      isAr: isAr,
      initialTitle: initialTitle,
      initialBody: initialBody,
    ),
  );
}

class _AdminTemplatesDialog extends StatefulWidget {
  final AdminTemplateCategory category;
  final bool isAr;
  final String? initialTitle;
  final String? initialBody;

  const _AdminTemplatesDialog({
    required this.category,
    required this.isAr,
    this.initialTitle,
    this.initialBody,
  });

  @override
  State<_AdminTemplatesDialog> createState() => _AdminTemplatesDialogState();
}

class _AdminTemplatesDialogState extends State<_AdminTemplatesDialog> {
  final TextEditingController _searchCtrl = TextEditingController();
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _titleCtrl = TextEditingController();
  final TextEditingController _bodyCtrl = TextEditingController();

  List<AdminSavedTemplate> _customTemplates = const [];
  bool _loading = true;
  bool _showCreateForm = false;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _titleCtrl.text = (widget.initialTitle ?? '').trim();
    _bodyCtrl.text = (widget.initialBody ?? '').trim();
    _loadTemplates();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _nameCtrl.dispose();
    _titleCtrl.dispose();
    _bodyCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadTemplates() async {
    if (Firebase.apps.isEmpty) {
      setState(() => _loading = false);
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final snap = await FirebaseFirestore.instance
          .collection('admin_templates')
          .where('category', isEqualTo: widget.category.key)
          .get();
      final list = snap.docs
          .map((d) => AdminSavedTemplate.fromDoc(d, widget.category))
          .toList();
      if (mounted) {
        setState(() {
          _customTemplates = list;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = widget.isAr
              ? 'تعذر تحميل القوالب المحفوظة: $e'
              : 'Failed to load templates: $e';
        });
      }
    }
  }

  Future<void> _saveTemplate() async {
    final name = _nameCtrl.text.trim();
    final title = _titleCtrl.text.trim();
    final body = _bodyCtrl.text.trim();
    if (name.isEmpty || body.isEmpty) {
      setState(() {
        _error = widget.isAr
            ? 'الرجاء إدخال اسم القالب ونص القالب'
            : 'Please enter template name and body';
      });
      return;
    }
    if (Firebase.apps.isEmpty) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await FirebaseFirestore.instance.collection('admin_templates').add({
        'category': widget.category.key,
        'name': name,
        'title': title.isNotEmpty ? title : name,
        'body': body,
        'created_by': FirebaseAuth.instance.currentUser?.uid ?? 'admin',
        'created_at': FieldValue.serverTimestamp(),
        'updated_at': FieldValue.serverTimestamp(),
      });
      _nameCtrl.clear();
      if (mounted) {
        setState(() {
          _saving = false;
          _showCreateForm = false;
        });
        await _loadTemplates();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = widget.isAr ? 'فشل حفظ القالب: $e' : 'Save failed: $e';
        });
      }
    }
  }

  Future<void> _deleteTemplate(AdminSavedTemplate tpl) async {
    if (tpl.isBuiltIn || Firebase.apps.isEmpty) return;
    await FirebaseFirestore.instance
        .collection('admin_templates')
        .doc(tpl.id)
        .delete();
    await _loadTemplates();
  }

  @override
  Widget build(BuildContext context) {
    final isAr = widget.isAr;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.adminSurface : Colors.white;
    final primaryText = isDark ? Colors.white : AppColors.textPrimary;
    final secondaryText = isDark
        ? AppColors.adminTextSecondary
        : AppColors.textSecondary;
    final border = isDark ? AppColors.adminBorder : const Color(0xFFE2E8F0);

    final query = _searchCtrl.text.trim().toLowerCase();
    final all = <AdminSavedTemplate>[
      ..._customTemplates,
      ...builtInTemplatesFor(widget.category),
    ].where((t) {
      if (query.isEmpty) return true;
      return t.name.toLowerCase().contains(query) ||
          t.title.toLowerCase().contains(query) ||
          t.body.toLowerCase().contains(query);
    }).toList();

    return AlertDialog(
      backgroundColor: bg,
      title: Row(
        children: [
          const Icon(Icons.bookmarks_rounded, color: AppColors.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              isAr
                  ? 'مكتبة القوالب — ${widget.category.labelAr}'
                  : 'Templates — ${widget.category.labelEn}',
              style: TextStyle(
                color: primaryText,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          TextButton.icon(
            onPressed: () => setState(() => _showCreateForm = !_showCreateForm),
            icon: Icon(
              _showCreateForm ? Icons.close_rounded : Icons.add_rounded,
              size: 18,
            ),
            label: Text(
              _showCreateForm
                  ? (isAr ? 'إلغاء الإضافة' : 'Close')
                  : (isAr ? 'حفظ قالب جديد' : 'New Template'),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 560,
        height: 460,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_error != null) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                  color: AppColors.statusDanger.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  _error!,
                  style: const TextStyle(
                    color: AppColors.statusDanger,
                    fontSize: 12.5,
                  ),
                ),
              ),
            ],
            if (_showCreateForm) ...[
              Container(
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppColors.primary.withValues(alpha: 0.25),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: _nameCtrl,
                      decoration: InputDecoration(
                        isDense: true,
                        labelText: isAr
                            ? 'اسم القالب للرجوع إليه *'
                            : 'Template Name *',
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    if (widget.category !=
                        AdminTemplateCategory.supportReply) ...[
                      const SizedBox(height: 8),
                      TextField(
                        controller: _titleCtrl,
                        decoration: InputDecoration(
                          isDense: true,
                          labelText: isAr ? 'العنوان' : 'Title',
                          border: const OutlineInputBorder(),
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    TextField(
                      controller: _bodyCtrl,
                      maxLines: 3,
                      decoration: InputDecoration(
                        isDense: true,
                        labelText: isAr ? 'نص القالب *' : 'Template Body *',
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: FilledButton.icon(
                        onPressed: _saving ? null : _saveTemplate,
                        icon: _saving
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.save_rounded, size: 16),
                        label: Text(
                          isAr ? 'حفظ في المكتبة' : 'Save to Library',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            TextField(
              controller: _searchCtrl,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                isDense: true,
                prefixIcon: const Icon(Icons.search_rounded, size: 18),
                hintText: isAr
                    ? 'ابحث في القوالب المحفوظة والجاهزة...'
                    : 'Search saved and starter templates…',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : all.isEmpty
                      ? Center(
                          child: Text(
                            isAr ? 'لا توجد قوالب مطابقة' : 'No matching templates',
                            style: TextStyle(color: secondaryText),
                          ),
                        )
                      : ListView.separated(
                          itemCount: all.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final tpl = all[index];
                            return Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? AppColors.adminGlass
                                    : const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: border),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          tpl.name,
                                          style: TextStyle(
                                            color: primaryText,
                                            fontWeight: FontWeight.w700,
                                            fontSize: 13.5,
                                          ),
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: (tpl.isBuiltIn
                                                  ? AppColors.statusInfo
                                                  : AppColors.primary)
                                              .withValues(alpha: 0.12),
                                          borderRadius:
                                              BorderRadius.circular(999),
                                        ),
                                        child: Text(
                                          tpl.isBuiltIn
                                              ? (isAr ? 'جاهز' : 'Starter')
                                              : (isAr ? 'محفوظ' : 'Saved'),
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w700,
                                            color: tpl.isBuiltIn
                                                ? AppColors.statusInfo
                                                : AppColors.primary,
                                          ),
                                        ),
                                      ),
                                      if (!tpl.isBuiltIn)
                                        IconButton(
                                          icon: const Icon(
                                            Icons.delete_outline_rounded,
                                            size: 18,
                                            color: AppColors.statusDanger,
                                          ),
                                          tooltip: isAr ? 'حذف' : 'Delete',
                                          onPressed: () =>
                                              _deleteTemplate(tpl),
                                        ),
                                    ],
                                  ),
                                  if (tpl.title.isNotEmpty &&
                                      tpl.title != tpl.name) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      tpl.title,
                                      style: TextStyle(
                                        color: primaryText,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 4),
                                  Text(
                                    tpl.body,
                                    maxLines: 3,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: secondaryText,
                                      fontSize: 12.2,
                                      height: 1.4,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Align(
                                    alignment: AlignmentDirectional.centerEnd,
                                    child: OutlinedButton.icon(
                                      onPressed: () =>
                                          Navigator.of(context).pop(tpl),
                                      icon: const Icon(
                                        Icons.check_rounded,
                                        size: 16,
                                      ),
                                      label: Text(
                                        isAr
                                            ? 'استخدام القالب'
                                            : 'Use Template',
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(isAr ? 'إغلاق' : 'Close'),
        ),
      ],
    );
  }
}
