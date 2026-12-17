import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/l10n/language_provider.dart';
import '../../../../core/theme/app_colors.dart';

/// Canonical YYYY-MM-DD key for daily admin checklists.
String adminDailyTaskDateKey([DateTime? now]) {
  final d = now ?? DateTime.now();
  final y = d.year.toString().padLeft(4, '0');
  final m = d.month.toString().padLeft(2, '0');
  final day = d.day.toString().padLeft(2, '0');
  return '$y-$m-$day';
}

/// Starter operational checklist items for Sanad admins.
const List<({String ar, String en})> kDefaultAdminDailyTasks = [
  (
    ar: 'مراجعة تنبيهات الخطر والمحادثات العاجلة في دردشة الدعم',
    en: 'Review risk alerts and urgent support conversations',
  ),
  (
    ar: 'التحقق من تنبيهات العملات الذهبية (15 / 30 / 60 عملة)',
    en: 'Check gold coin milestone alerts (15 / 30 / 60 coins)',
  ),
  (
    ar: 'متابعة الملفات غير المكتملة وإرسال التذكيرات',
    en: 'Follow up on incomplete profiles and reminders',
  ),
  (
    ar: 'التأكد من اكتمال جدول الاقتباس والتحدي اليومي لهذا الشهر',
    en: 'Verify daily quote & challenge schedule for this month',
  ),
  (
    ar: 'مراجعة تقييمات الأخصائيين وطلبات الحجز الجديدة',
    en: 'Review therapist ratings and new booking requests',
  ),
];

class AdminDailyTask {
  final String id;
  final String title;
  final bool done;
  final String dateKey;
  final int order;

  const AdminDailyTask({
    required this.id,
    required this.title,
    required this.done,
    required this.dateKey,
    this.order = 0,
  });

  factory AdminDailyTask.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const <String, dynamic>{};
    return AdminDailyTask(
      id: doc.id,
      title: (d['title'] as String? ?? '').trim(),
      done: d['done'] == true,
      dateKey: (d['date_key'] as String? ?? '').trim(),
      order: (d['order'] as num?)?.toInt() ?? 0,
    );
  }
}

final adminDailyTasksProvider = StreamProvider<List<AdminDailyTask>>((ref) {
  if (Firebase.apps.isEmpty) {
    return Stream.value(const <AdminDailyTask>[]);
  }
  final today = adminDailyTaskDateKey();
  return FirebaseFirestore.instance
      .collection('admin_daily_tasks')
      .where('date_key', isEqualTo: today)
      .snapshots()
      .map((snap) {
        final items = snap.docs.map(AdminDailyTask.fromDoc).toList()
          ..sort((a, b) => a.order.compareTo(b.order));
        return items;
      });
});

/// Bento checklist card on the Admin Dashboard backed by `admin_daily_tasks`.
class DailyTasksCard extends ConsumerStatefulWidget {
  const DailyTasksCard({super.key});

  @override
  ConsumerState<DailyTasksCard> createState() => _DailyTasksCardState();
}

class _DailyTasksCardState extends ConsumerState<DailyTasksCard> {
  final TextEditingController _inputController = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _inputController.dispose();
    super.dispose();
  }

  Future<void> _addTask(int nextOrder, bool isAr) async {
    final text = _inputController.text.trim();
    if (text.isEmpty || Firebase.apps.isEmpty) return;
    setState(() => _saving = true);
    try {
      await FirebaseFirestore.instance.collection('admin_daily_tasks').add({
        'title': text,
        'done': false,
        'date_key': adminDailyTaskDateKey(),
        'order': nextOrder,
        'created_by': FirebaseAuth.instance.currentUser?.uid ?? 'admin',
        'created_at': FieldValue.serverTimestamp(),
      });
      _inputController.clear();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(isAr ? 'تعذر إضافة المهمة: $e' : 'Failed to add: $e'),
            backgroundColor: AppColors.statusDanger,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _seedDefaults(bool isAr) async {
    if (Firebase.apps.isEmpty) return;
    setState(() => _saving = true);
    try {
      final batch = FirebaseFirestore.instance.batch();
      final col = FirebaseFirestore.instance.collection('admin_daily_tasks');
      final today = adminDailyTaskDateKey();
      final uid = FirebaseAuth.instance.currentUser?.uid ?? 'admin';
      for (var i = 0; i < kDefaultAdminDailyTasks.length; i++) {
        final item = kDefaultAdminDailyTasks[i];
        batch.set(col.doc(), {
          'title': isAr ? item.ar : item.en,
          'done': false,
          'date_key': today,
          'order': i,
          'created_by': uid,
          'created_at': FieldValue.serverTimestamp(),
        });
      }
      await batch.commit();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isAr ? 'تعذر إنشاء قائمة المهام: $e' : 'Failed to seed tasks: $e',
            ),
            backgroundColor: AppColors.statusDanger,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _toggleTask(AdminDailyTask task) async {
    if (Firebase.apps.isEmpty) return;
    await FirebaseFirestore.instance
        .collection('admin_daily_tasks')
        .doc(task.id)
        .update({
          'done': !task.done,
          'completed_at': !task.done ? FieldValue.serverTimestamp() : null,
        });
  }

  Future<void> _deleteTask(AdminDailyTask task) async {
    if (Firebase.apps.isEmpty) return;
    await FirebaseFirestore.instance
        .collection('admin_daily_tasks')
        .doc(task.id)
        .delete();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isAr = ref.watch(languageProvider).language == AppLanguage.arabic;
    final tasksAsync = ref.watch(adminDailyTasksProvider);
    final tasks = tasksAsync.valueOrNull ?? const <AdminDailyTask>[];
    final doneCount = tasks.where((t) => t.done).length;
    final textPrimary = isDark ? Colors.white : AppColors.textPrimary;
    final textSecondary = isDark
        ? AppColors.adminTextSecondary
        : AppColors.textSecondary;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? AppColors.adminSurface : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark ? AppColors.adminBorder : const Color(0xFFE6ECF1),
        ),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: const Color(0xFF0F172A).withValues(alpha: 0.035),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.checklist_rounded,
                  size: 18,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isAr ? 'قائمة المهام اليومية' : 'Daily Admin Tasks',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isAr
                          ? 'مهام التشغيل اليومية للوحة التحكم (${adminDailyTaskDateKey()})'
                          : 'Daily operations checklist (${adminDailyTaskDateKey()})',
                      style: TextStyle(fontSize: 12, color: textSecondary),
                    ),
                  ],
                ),
              ),
              if (tasks.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: (doneCount == tasks.length
                            ? AppColors.statusSuccess
                            : AppColors.primary)
                        .withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    isAr
                        ? '$doneCount / ${tasks.length} مكتملة'
                        : '$doneCount / ${tasks.length} done',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: doneCount == tasks.length
                          ? AppColors.statusSuccess
                          : AppColors.primary,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _inputController,
                  enabled: !_saving,
                  onSubmitted: (_) => _addTask(tasks.length, isAr),
                  style: TextStyle(color: textPrimary, fontSize: 13.5),
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: isAr
                        ? 'أضف مهمة تشغيلية لليوم...'
                        : 'Add a daily admin task…',
                    hintStyle: TextStyle(color: textSecondary, fontSize: 13),
                    filled: true,
                    fillColor: isDark
                        ? AppColors.adminGlass
                        : const Color(0xFFF8FAFC),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide(
                        color: isDark
                            ? AppColors.adminBorder
                            : const Color(0xFFE2E8F0),
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide(
                        color: isDark
                            ? AppColors.adminBorder
                            : const Color(0xFFE2E8F0),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                onPressed: _saving ? null : () => _addTask(tasks.length, isAr),
                icon: const Icon(Icons.add_rounded, size: 17),
                label: Text(isAr ? 'إضافة' : 'Add'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (tasksAsync.isLoading && tasks.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            )
          else if (tasks.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isDark
                    ? AppColors.adminGlass
                    : const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isDark
                      ? AppColors.adminBorder
                      : const Color(0xFFE2E8F0),
                ),
              ),
              child: Wrap(
                spacing: 12,
                runSpacing: 8,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    isAr
                        ? 'لا توجد مهام مضافة لليوم بعد.'
                        : 'No tasks added for today yet.',
                    style: TextStyle(fontSize: 13, color: textSecondary),
                  ),
                  OutlinedButton.icon(
                    onPressed: _saving ? null : () => _seedDefaults(isAr),
                    icon: const Icon(Icons.auto_awesome_rounded, size: 16),
                    label: Text(
                      isAr
                          ? 'تعبئة مهام اليوم الافتراضية (5)'
                          : 'Load Default Tasks (5)',
                    ),
                  ),
                ],
              ),
            )
          else
            Column(
              children: tasks.map((task) {
                return Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  decoration: BoxDecoration(
                    color: task.done
                        ? AppColors.statusSuccess.withValues(alpha: 0.06)
                        : (isDark
                              ? AppColors.adminGlass
                              : const Color(0xFFF8FAFC)),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: task.done
                          ? AppColors.statusSuccess.withValues(alpha: 0.25)
                          : (isDark
                                ? AppColors.adminBorder
                                : const Color(0xFFE2E8F0)),
                    ),
                  ),
                  child: ListTile(
                    dense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 0,
                    ),
                    leading: Checkbox(
                      value: task.done,
                      activeColor: AppColors.statusSuccess,
                      onChanged: (_) => _toggleTask(task),
                    ),
                    title: Text(
                      task.title,
                      style: TextStyle(
                        fontSize: 13.5,
                        color: task.done ? textSecondary : textPrimary,
                        decoration: task.done
                            ? TextDecoration.lineThrough
                            : null,
                        fontWeight: task.done
                            ? FontWeight.w400
                            : FontWeight.w600,
                      ),
                    ),
                    trailing: IconButton(
                      icon: Icon(
                        Icons.delete_outline_rounded,
                        size: 18,
                        color: textSecondary,
                      ),
                      tooltip: isAr ? 'حذف المهمة' : 'Delete task',
                      onPressed: () => _deleteTask(task),
                    ),
                    onTap: () => _toggleTask(task),
                  ),
                );
              }).toList(),
            ),
        ],
      ),
    );
  }
}
