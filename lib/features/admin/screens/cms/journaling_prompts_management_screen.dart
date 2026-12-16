import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../providers/admin_content_provider.dart';
import '../../models/cms_models.dart';
import '../../../../core/l10n/language_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/glass_card.dart';

/// Default therapeutic journaling prompts used to populate empty `journaling_prompts`
/// in one click from the Admin CMS.
const List<({String ar, String en})> kDefaultJournalingPrompts = [
  (
    ar: 'ما الشعور الأكثر حضوراً في داخلك اليوم، وما الذي حرّكه؟',
    en: 'What feeling is most present inside you today, and what sparked it?',
  ),
  (
    ar: 'اذكر موقفاً بسيطاً اليوم تشعر بالامتنان لحدوثه مهما بدا صغيراً.',
    en: 'Name one simple moment today you feel grateful for, no matter how small.',
  ),
  (
    ar: 'ما الفكرة التي شغلت بالك اليوم؟ وهل يمكنك إعادة صياغتها بلطف أكبر؟',
    en: 'What thought occupied your mind today, and how can you reframe it more gently?',
  ),
  (
    ar: 'ما الشيء الواحد الذي تحتاجه نفسك الآن لتشعر ببعض الهدوء والأمان؟',
    en: 'What is the one thing you need right now to feel calmer and safer?',
  ),
  (
    ar: 'ما خطوة صغيرة واقعية يمكنك القيام بها غداً لدعم صحتك النفسية؟',
    en: 'What small, realistic step can you take tomorrow to support your wellbeing?',
  ),
];

/// Admin CMS for the 5 journaling prompts ("تمارين التدوين")
/// shown in the user app's مذكرتي editor.
class JournalingPromptsManagementScreen extends ConsumerStatefulWidget {
  const JournalingPromptsManagementScreen({super.key});

  @override
  ConsumerState<JournalingPromptsManagementScreen> createState() =>
      _JournalingPromptsManagementScreenState();
}

class _JournalingPromptsManagementScreenState
    extends ConsumerState<JournalingPromptsManagementScreen> {
  static const int _softCap = 5;
  bool _seeding = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(
      () => ref.read(adminContentProvider.notifier).loadJournalPrompts(),
    );
  }

  Future<void> _seedDefaultPrompts(bool isAr) async {
    if (_seeding) return;
    setState(() => _seeding = true);
    try {
      final existing = ref.read(adminContentProvider).journalPrompts;
      final existingNorm = existing
          .map((e) => e.question.trim().toLowerCase())
          .toSet();
      int added = 0;
      int order = existing.length;
      for (final item in kDefaultJournalingPrompts) {
        if (existingNorm.contains(item.ar.trim().toLowerCase())) continue;
        await ref
            .read(adminContentProvider.notifier)
            .addJournalPrompt(
              JournalPromptCms(
                id: '',
                question: item.ar,
                questionEn: item.en,
                order: order++,
                isActive: true,
              ),
            );
        added++;
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            added > 0
                ? (isAr
                      ? 'تمت إضافة $added تمارين تدوين جاهزة بنجاح'
                      : 'Added $added starter journaling prompts')
                : (isAr
                      ? 'جميع التمارين الافتراضية مضافة بالفعل'
                      : 'All default prompts are already added'),
          ),
          backgroundColor: AppColors.statusSuccess,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAr ? 'تعذر ملء تمارين التدوين: $e' : 'Failed to populate: $e',
          ),
          backgroundColor: AppColors.statusDanger,
        ),
      );
    } finally {
      if (mounted) setState(() => _seeding = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(adminContentProvider);
    final isAr = ref.watch(languageProvider).language == AppLanguage.arabic;
    final theme = Theme.of(context);
    final textColor = theme.textTheme.bodyLarge?.color ?? Colors.white;
    final prompts = state.journalPrompts;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(
          isAr ? 'تمارين التدوين اليومي' : 'Journaling Prompts',
          style: TextStyle(color: textColor),
        ),
        actions: [
          if (prompts.length < _softCap)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
              child: OutlinedButton.icon(
                onPressed: _seeding ? null : () => _seedDefaultPrompts(isAr),
                icon: _seeding
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.auto_awesome_rounded, size: 16),
                label: Text(
                  isAr ? 'ملء التمارين الجاهزة (5)' : 'Populate Starter Prompts',
                ),
              ),
            ),
          IconButton(
            icon: Icon(Icons.refresh_rounded, color: textColor),
            tooltip: isAr ? 'تحديث' : 'Refresh',
            onPressed: () =>
                ref.read(adminContentProvider.notifier).loadJournalPrompts(),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: prompts.length >= _softCap
            ? () {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      isAr
                          ? 'يُنصح بحد أقصى 5 تمارين تدوين حتى لا يزدحم محرر المذكرات.'
                          : 'Up to 5 prompts are recommended.',
                    ),
                  ),
                );
              }
            : () => _showPromptDialog(isAr: isAr),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: Text(isAr ? 'إضافة تمرين تدوين' : 'Add Prompt'),
      ),
      body: state.isLoading && prompts.isEmpty
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            )
          : prompts.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.menu_book_outlined,
                    size: 64,
                    color: textColor.withValues(alpha: 0.3),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    isAr
                        ? 'لا توجد تمارين تدوين مضافة بعد'
                        : 'No prompts yet',
                    style: TextStyle(
                      color: textColor.withValues(alpha: 0.7),
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    isAr
                        ? 'يمكنك ملء 5 تمارين تدوين نفسية جاهزة بنقرة واحدة أو إضافة تمرين يدوي'
                        : 'Populate 5 therapeutic starter prompts in one click or add your own',
                    style: TextStyle(
                      color: textColor.withValues(alpha: 0.5),
                      fontSize: 13.5,
                    ),
                  ),
                  const SizedBox(height: 18),
                  FilledButton.icon(
                    onPressed: _seeding
                        ? null
                        : () => _seedDefaultPrompts(isAr),
                    icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                    label: Text(
                      isAr
                          ? 'ملء 5 تمارين تدوين جاهزة الآن'
                          : 'Populate 5 Default Prompts Now',
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                    ),
                  ),
                ],
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(24),
              itemCount: prompts.length,
              itemBuilder: (context, index) {
                final prompt = prompts[index];
                return Padding(
                  key: ValueKey(prompt.id),
                  padding: const EdgeInsets.only(bottom: 16),
                  child: _buildPromptCard(prompt, textColor, index, isAr),
                );
              },
            ),
    );
  }

  Widget _buildPromptCard(
    JournalPromptCms prompt,
    Color textColor,
    int index,
    bool isAr,
  ) {
    return GlassCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Center(
              child: Text(
                '${index + 1}',
                style: const TextStyle(
                  color: AppColors.primary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  prompt.question,
                  textDirection: TextDirection.rtl,
                  style: TextStyle(
                    color: textColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
                if (prompt.questionEn.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    prompt.questionEn,
                    style: TextStyle(
                      color: textColor.withValues(alpha: 0.6),
                      fontSize: 13,
                    ),
                  ),
                ],
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: prompt.isActive
                        ? Colors.green.withValues(alpha: 0.1)
                        : Colors.orange.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    prompt.isActive
                        ? (isAr ? 'مفعّل' : 'Active')
                        : (isAr ? 'مخفي' : 'Inactive'),
                    style: TextStyle(
                      color: prompt.isActive ? Colors.green : Colors.orange,
                      fontSize: 10.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Column(
            children: [
              IconButton(
                icon: Icon(
                  Icons.edit_outlined,
                  color: textColor.withValues(alpha: 0.6),
                  size: 20,
                ),
                tooltip: isAr ? 'تعديل' : 'Edit',
                onPressed: () => _showPromptDialog(prompt: prompt, isAr: isAr),
              ),
              IconButton(
                icon: Icon(
                  Icons.delete_outline_rounded,
                  color: AppColors.error.withValues(alpha: 0.65),
                  size: 20,
                ),
                tooltip: isAr ? 'حذف' : 'Delete',
                onPressed: () => _deletePrompt(prompt.id, isAr),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _showPromptDialog({JournalPromptCms? prompt, required bool isAr}) {
    final isEditing = prompt != null;
    final questionController = TextEditingController(
      text: prompt?.question ?? '',
    );
    final questionEnController = TextEditingController(
      text: prompt?.questionEn ?? '',
    );
    bool isActive = prompt?.isActive ?? true;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          final isDark = Theme.of(context).brightness == Brightness.dark;
          final dialogBg = isDark ? AppColors.adminSurface : Colors.white;
          final primaryText = isDark ? Colors.white : AppColors.textPrimary;
          final secondaryText = isDark
              ? Colors.white70
              : AppColors.textSecondary;
          final hintColor = isDark ? Colors.white30 : AppColors.textMuted;
          final borderColor = isDark ? AppColors.adminBorder : AppColors.border;
          return AlertDialog(
            backgroundColor: dialogBg,
            title: Text(
              isEditing
                  ? (isAr ? 'تعديل تمرين التدوين' : 'Edit Prompt')
                  : (isAr ? 'إضافة تمرين تدوين جديد' : 'Add Prompt'),
              style: TextStyle(color: primaryText),
            ),
            content: SizedBox(
              width: 450,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: questionController,
                      style: TextStyle(color: primaryText),
                      textDirection: TextDirection.rtl,
                      maxLines: 2,
                      decoration: InputDecoration(
                        labelText: isAr
                            ? 'سؤال التدوين (بالعربية) *'
                            : 'Question (Arabic) *',
                        labelStyle: TextStyle(color: secondaryText),
                        hintText: 'ما الذي جعلك تبتسم اليوم؟',
                        hintStyle: TextStyle(color: hintColor),
                        enabledBorder: UnderlineInputBorder(
                          borderSide: BorderSide(color: borderColor),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: questionEnController,
                      style: TextStyle(color: primaryText),
                      maxLines: 2,
                      decoration: InputDecoration(
                        labelText: isAr
                            ? 'سؤال التدوين (بالإنجليزية - اختياري)'
                            : 'Question (English)',
                        labelStyle: TextStyle(color: secondaryText),
                        hintText: 'What made you smile today?',
                        hintStyle: TextStyle(color: hintColor),
                        enabledBorder: UnderlineInputBorder(
                          borderSide: BorderSide(color: borderColor),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        isAr ? 'مفعّل' : 'Active',
                        style: TextStyle(color: secondaryText),
                      ),
                      subtitle: Text(
                        isActive
                            ? (isAr
                                  ? 'يظهر هذا التمرين للمستخدمين في مذكرتي'
                                  : 'Prompt can appear to users')
                            : (isAr
                                  ? 'مخفي مؤقتاً عن المستخدمين'
                                  : 'Prompt is hidden from users'),
                        style: TextStyle(
                          color: secondaryText.withValues(alpha: 0.6),
                          fontSize: 12,
                        ),
                      ),
                      value: isActive,
                      activeThumbColor: AppColors.primary,
                      onChanged: (v) => setDialogState(() => isActive = v),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(isAr ? 'إلغاء' : 'Cancel'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                ),
                onPressed: () async {
                  if (questionController.text.trim().isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          isAr
                              ? 'يرجى كتابة سؤال التدوين بالعربية'
                              : 'Arabic question is required',
                        ),
                        backgroundColor: AppColors.error,
                      ),
                    );
                    return;
                  }
                  final currentPrompts =
                      ref.read(adminContentProvider).journalPrompts;
                  final newOrder = isEditing
                      ? prompt.order
                      : currentPrompts.length;
                  final newPrompt = JournalPromptCms(
                    id: prompt?.id ?? '',
                    question: questionController.text.trim(),
                    questionEn: questionEnController.text.trim(),
                    order: newOrder,
                    isActive: isActive,
                  );
                  if (isEditing) {
                    await ref
                        .read(adminContentProvider.notifier)
                        .updateJournalPrompt(newPrompt);
                  } else {
                    await ref
                        .read(adminContentProvider.notifier)
                        .addJournalPrompt(newPrompt);
                  }
                  if (!context.mounted) return;
                  Navigator.pop(context);
                },
                child: Text(
                  isEditing
                      ? (isAr ? 'حفظ' : 'Save')
                      : (isAr ? 'إضافة' : 'Add'),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _deletePrompt(String id, bool isAr) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final dialogBg = isDark ? AppColors.adminSurface : Colors.white;
        final primaryText = isDark ? Colors.white : AppColors.textPrimary;
        final secondaryText = isDark ? Colors.white70 : AppColors.textSecondary;
        return AlertDialog(
          backgroundColor: dialogBg,
          title: Text(
            isAr ? 'تأكيد الحذف' : 'Confirm Delete',
            style: TextStyle(color: primaryText),
          ),
          content: Text(
            isAr
                ? 'هل تريد حذف تمرين التدوين هذا؟ لا يمكن التراجع عن هذا الإجراء.'
                : 'Delete this writing prompt? This cannot be undone.',
            style: TextStyle(color: secondaryText),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(isAr ? 'إلغاء' : 'Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(
                isAr ? 'حذف' : 'Delete',
                style: const TextStyle(color: AppColors.error),
              ),
            ),
          ],
        );
      },
    );
    if (confirm == true) {
      await ref.read(adminContentProvider.notifier).deleteJournalPrompt(id);
    }
  }
}
