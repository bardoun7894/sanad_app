import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/l10n/language_provider.dart';
import '../../../../core/theme/app_colors.dart';

const Duration _kRiyadhUtcOffset = Duration(hours: 3);

/// Canonical YYYY-MM-DD key for daily admin checklists aligned to Asia/Riyadh
/// (UTC+3) so client and scheduled Cloud Function (`5 0 * * * Asia/Riyadh`)
/// always rotate on the exact same day boundary.
String adminDailyTaskDateKey([DateTime? now]) {
  final utc = (now ?? DateTime.now()).toUtc();
  final riyadh = utc.add(_kRiyadhUtcOffset);
  final y = riyadh.year.toString().padLeft(4, '0');
  final m = riyadh.month.toString().padLeft(2, '0');
  final day = riyadh.day.toString().padLeft(2, '0');
  return '$y-$m-$day';
}

/// Duration until the next 00:00:05 Asia/Riyadh rollover.
Duration durationUntilNextRiyadhMidnight([DateTime? now]) {
  final utc = (now ?? DateTime.now()).toUtc();
  final riyadh = utc.add(_kRiyadhUtcOffset);
  final nextMidnight = DateTime.utc(
    riyadh.year,
    riyadh.month,
    riyadh.day + 1,
    0,
    0,
    5,
  );
  final diff = nextMidnight.difference(riyadh);
  return diff.isNegative ? const Duration(seconds: 10) : diff;
}

/// Automatically rotates the date key at Riyadh midnight without reloading.
final adminDailyTaskDateKeyProvider = StateProvider<String>((ref) {
  final timer = Timer(durationUntilNextRiyadhMidnight(), () {
    ref.invalidateSelf();
  });
  ref.onDispose(timer.cancel);
  return adminDailyTaskDateKey();
});

class AdminDailyTask {
  final String id;
  final String title;
  final String? titleAr;
  final String? titleEn;
  final String? subtitleAr;
  final String? subtitleEn;
  final bool done;
  final bool dismissed;
  final String dateKey;
  final int order;
  final String source; // 'auto' | 'manual'
  final String? category;
  final String priority; // 'critical' | 'high' | 'normal'
  final String? route;
  final int? count;
  final String? entityId;
  final bool editedManually;
  final Map<String, dynamic> rawData;

  const AdminDailyTask({
    required this.id,
    required this.title,
    this.titleAr,
    this.titleEn,
    this.subtitleAr,
    this.subtitleEn,
    required this.done,
    this.dismissed = false,
    required this.dateKey,
    this.order = 0,
    this.source = 'manual',
    this.category,
    this.priority = 'normal',
    this.route,
    this.count,
    this.entityId,
    this.editedManually = false,
    this.rawData = const <String, dynamic>{},
  });

  bool get isAuto => source == 'auto';
  bool get hasRoute => route != null && route!.trim().isNotEmpty;

  String displayTitle(bool isAr) {
    if (editedManually && title.trim().isNotEmpty) return title.trim();
    if (isAr) {
      if (titleAr != null && titleAr!.trim().isNotEmpty) return titleAr!.trim();
      return title.trim();
    }
    if (titleEn != null && titleEn!.trim().isNotEmpty) return titleEn!.trim();
    return title.trim();
  }

  String? displaySubtitle(bool isAr) {
    final s = isAr ? subtitleAr : subtitleEn;
    if (s != null && s.trim().isNotEmpty) return s.trim();
    return null;
  }

  factory AdminDailyTask.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const <String, dynamic>{};
    return AdminDailyTask.fromMap(doc.id, d);
  }

  factory AdminDailyTask.fromMap(String id, Map<String, dynamic> d) {
    return AdminDailyTask(
      id: id,
      title: (d['title'] as String? ?? '').trim(),
      titleAr: (d['title_ar'] as String?)?.trim(),
      titleEn: (d['title_en'] as String?)?.trim(),
      subtitleAr: (d['subtitle_ar'] as String?)?.trim(),
      subtitleEn: (d['subtitle_en'] as String?)?.trim(),
      done: d['done'] == true,
      dismissed: d['dismissed'] == true,
      dateKey: (d['date_key'] as String? ?? '').trim(),
      order: (d['order'] as num?)?.toInt() ?? 0,
      source: (d['source'] as String? ?? 'manual').trim(),
      category: (d['category'] as String?)?.trim(),
      priority: (d['priority'] as String? ?? 'normal').trim(),
      route: (d['route'] as String?)?.trim(),
      count: (d['count'] as num?)?.toInt(),
      entityId: (d['entity_id'] as String?)?.trim(),
      editedManually: d['edited_manually'] == true,
      rawData: Map<String, dynamic>.from(d),
    );
  }
}

/// Shared Firestore stream of today's visible daily tasks (bounded to 50 items).
final adminDailyTasksProvider = StreamProvider<List<AdminDailyTask>>((ref) {
  if (Firebase.apps.isEmpty) {
    return Stream.value(const <AdminDailyTask>[]);
  }
  final today = ref.watch(adminDailyTaskDateKeyProvider);
  return FirebaseFirestore.instance
      .collection('admin_daily_tasks')
      .where('date_key', isEqualTo: today)
      .limit(50)
      .snapshots()
      .map((snap) {
        final items = snap.docs
            .map(AdminDailyTask.fromDoc)
            .where((t) => !t.dismissed && t.title.isNotEmpty)
            .toList()
          ..sort((a, b) {
            // Auto tasks first by order, then manual tasks by order.
            if (a.isAuto != b.isAuto) return a.isAuto ? -1 : 1;
            return a.order.compareTo(b.order);
          });
        return items;
      });
});

/// Bento checklist card on the Admin Dashboard backed by shared Firestore
/// `admin_daily_tasks` + live server-generated tasks (`refreshAdminDailyTasks`).
class DailyTasksCard extends ConsumerStatefulWidget {
  final Future<void> Function(String dateKey)? onRefreshLiveTasks;

  const DailyTasksCard({super.key, this.onRefreshLiveTasks});

  @override
  ConsumerState<DailyTasksCard> createState() => _DailyTasksCardState();
}

class _DailyTasksCardState extends ConsumerState<DailyTasksCard> {
  final TextEditingController _inputController = TextEditingController();
  bool _saving = false;
  bool _refreshingLive = false;
  String? _autoTriggeredDateKey;

  @override
  void dispose() {
    _inputController.dispose();
    super.dispose();
  }

  Future<void> _refreshLiveTasks(String dateKey, {bool showFeedback = false}) async {
    if (_refreshingLive) return;
    if (widget.onRefreshLiveTasks == null && Firebase.apps.isEmpty) return;

    setState(() => _refreshingLive = true);
    try {
      if (widget.onRefreshLiveTasks != null) {
        await widget.onRefreshLiveTasks!(dateKey);
      } else {
        await FirebaseFunctions.instance
            .httpsCallable('refreshAdminDailyTasks')
            .call(<String, dynamic>{'dateKey': dateKey})
            .timeout(const Duration(seconds: 20));
      }
      if (showFeedback && mounted) {
        final isAr = ref.read(languageProvider).language == AppLanguage.arabic;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isAr
                  ? 'تم تحديث المهام اليومية من البيانات الحية.'
                  : 'Daily tasks refreshed from live data.',
            ),
            backgroundColor: AppColors.statusSuccess,
          ),
        );
      }
    } catch (e) {
      if (showFeedback && mounted) {
        final isAr = ref.read(languageProvider).language == AppLanguage.arabic;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isAr
                  ? 'تعذر تحديث المهام من الخادم: $e'
                  : 'Failed to refresh live tasks: $e',
            ),
            backgroundColor: AppColors.statusDanger,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _refreshingLive = false);
    }
  }

  Future<void> _addTask(int nextOrder, String dateKey, bool isAr) async {
    final text = _inputController.text.trim();
    if (text.isEmpty || Firebase.apps.isEmpty) return;
    setState(() => _saving = true);
    try {
      await FirebaseFirestore.instance.collection('admin_daily_tasks').add({
        'title': text,
        'title_ar': text,
        'title_en': text,
        'source': 'manual',
        'done': false,
        'dismissed': false,
        'date_key': dateKey,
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

  Future<void> _toggleTask(AdminDailyTask task) async {
    if (Firebase.apps.isEmpty) return;
    final uid = FirebaseAuth.instance.currentUser?.uid ?? 'admin';
    await FirebaseFirestore.instance
        .collection('admin_daily_tasks')
        .doc(task.id)
        .update({
          'done': !task.done,
          'completed_at': !task.done ? FieldValue.serverTimestamp() : null,
          'completed_by': !task.done ? uid : null,
        });
  }

  Future<void> _editTask(AdminDailyTask task, bool isAr) async {
    final controller = TextEditingController(text: task.displayTitle(isAr));
    final updatedTitle = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isAr ? 'تعديل المهمة' : 'Edit Task'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLines: 2,
          decoration: InputDecoration(
            hintText: isAr ? 'نص المهمة...' : 'Task title...',
            border: const OutlineInputBorder(),
          ),
          onSubmitted: (v) => Navigator.pop(ctx, v.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(isAr ? 'إلغاء' : 'Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: Text(isAr ? 'حفظ' : 'Save'),
          ),
        ],
      ),
    );
    controller.dispose();

    if (updatedTitle == null ||
        updatedTitle.isEmpty ||
        updatedTitle == task.displayTitle(isAr) ||
        Firebase.apps.isEmpty) {
      return;
    }

    final uid = FirebaseAuth.instance.currentUser?.uid ?? 'admin';
    try {
      await FirebaseFirestore.instance
          .collection('admin_daily_tasks')
          .doc(task.id)
          .update({
            'title': updatedTitle,
            'title_ar': updatedTitle,
            'title_en': updatedTitle,
            'edited_manually': true,
            'updated_by': uid,
            'updated_at': FieldValue.serverTimestamp(),
          });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isAr ? 'تعذر تعديل المهمة: $e' : 'Failed to update task: $e',
            ),
            backgroundColor: AppColors.statusDanger,
          ),
        );
      }
    }
  }

  Future<void> _confirmAndDeleteTask(AdminDailyTask task, bool isAr) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(
          Icons.delete_outline_rounded,
          color: AppColors.statusDanger,
          size: 32,
        ),
        title: Text(isAr ? 'تأكيد حذف المهمة' : 'Confirm Task Deletion'),
        content: Text(
          isAr
              ? 'هل أنت متأكد من حذف هذه المهمة؟\n«${task.displayTitle(true)}»'
              : 'Are you sure you want to delete this task?\n"${task.displayTitle(false)}"',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(isAr ? 'إلغاء' : 'Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.statusDanger,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(isAr ? 'حذف' : 'Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || Firebase.apps.isEmpty) return;

    final col = FirebaseFirestore.instance.collection('admin_daily_tasks');
    final uid = FirebaseAuth.instance.currentUser?.uid ?? 'admin';

    try {
      if (task.isAuto) {
        await col.doc(task.id).update({
          'dismissed': true,
          'dismissed_by': uid,
          'dismissed_at': FieldValue.serverTimestamp(),
        });
      } else {
        await col.doc(task.id).delete();
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(isAr ? 'تم حذف المهمة.' : 'Task deleted.'),
            action: SnackBarAction(
              label: isAr ? 'تراجع' : 'Undo',
              onPressed: () async {
                try {
                  if (task.isAuto) {
                    await col.doc(task.id).update({
                      'dismissed': false,
                      'dismissed_by': null,
                      'dismissed_at': null,
                    });
                  } else {
                    final restored = Map<String, dynamic>.from(task.rawData);
                    restored['title'] = task.title;
                    restored['done'] = task.done;
                    restored['dismissed'] = false;
                    restored['date_key'] = task.dateKey;
                    restored['order'] = task.order;
                    restored['source'] = 'manual';
                    await col.doc(task.id).set(restored);
                  }
                } catch (_) {
                  // Best-effort undo.
                }
              },
            ),
          ),
        );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isAr ? 'تعذر حذف المهمة: $e' : 'Failed to delete task: $e',
            ),
            backgroundColor: AppColors.statusDanger,
          ),
        );
      }
    }
  }

  Color _priorityColor(AdminDailyTask task) {
    if (task.done) return AppColors.statusSuccess;
    switch (task.priority) {
      case 'critical':
        return AppColors.statusDanger;
      case 'high':
        return AppColors.statusWarning;
      default:
        return AppColors.primary;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isAr = ref.watch(languageProvider).language == AppLanguage.arabic;
    final dateKey = ref.watch(adminDailyTaskDateKeyProvider);
    final tasksAsync = ref.watch(adminDailyTasksProvider);
    final tasks = tasksAsync.valueOrNull ?? const <AdminDailyTask>[];
    final doneCount = tasks.where((t) => t.done).length;
    final textPrimary = isDark ? Colors.white : AppColors.textPrimary;
    final textSecondary = isDark
        ? AppColors.adminTextSecondary
        : AppColors.textSecondary;

    // Trigger initial live generation once per day if no auto tasks exist yet.
    if (!tasksAsync.isLoading &&
        _autoTriggeredDateKey != dateKey &&
        !tasks.any((t) => t.isAuto)) {
      _autoTriggeredDateKey = dateKey;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _refreshLiveTasks(dateKey, showFeedback: false);
        }
      });
    }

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
                          ? 'مولّدة تلقائياً من البيانات الحية ($dateKey) • مشتركة بين حسابات الإدارة وتتجدد يومياً'
                          : 'Auto-generated from live data ($dateKey) • shared across admins & refreshed daily',
                      style: TextStyle(fontSize: 11.5, color: textSecondary),
                    ),
                  ],
                ),
              ),
              Tooltip(
                message: isAr
                    ? 'تحديث المهام من البيانات الحية الآن'
                    : 'Refresh tasks from live data now',
                child: IconButton(
                  onPressed: _refreshingLive
                      ? null
                      : () => _refreshLiveTasks(dateKey, showFeedback: true),
                  icon: _refreshingLive
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Icon(
                          Icons.sync_rounded,
                          size: 18,
                          color: textSecondary,
                        ),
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
                  onSubmitted: (_) => _addTask(tasks.length, dateKey, isAr),
                  style: TextStyle(color: textPrimary, fontSize: 13.5),
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: isAr
                        ? 'أضف مهمة تشغيلية مخصصة لليوم...'
                        : 'Add a custom daily admin task…',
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
                onPressed: _saving
                    ? null
                    : () => _addTask(tasks.length, dateKey, isAr),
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
          if ((tasksAsync.isLoading || _refreshingLive) && tasks.isEmpty)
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
                color: AppColors.statusSuccess.withValues(alpha: 0.07),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppColors.statusSuccess.withValues(alpha: 0.25),
                ),
              ),
              child: Wrap(
                spacing: 12,
                runSpacing: 8,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(top: 1),
                        child: Icon(
                          Icons.verified_rounded,
                          size: 18,
                          color: AppColors.statusSuccess,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          isAr
                              ? 'لا توجد مهام تشغيلية عاجلة لليوم — جميع المؤشرات سليمة.'
                              : 'No urgent operational tasks for today — all queues clear.',
                          style: TextStyle(fontSize: 13, color: textPrimary),
                        ),
                      ),
                    ],
                  ),
                  OutlinedButton.icon(
                    onPressed: _refreshingLive
                        ? null
                        : () => _refreshLiveTasks(dateKey, showFeedback: true),
                    icon: const Icon(Icons.sync_rounded, size: 16),
                    label: Text(
                      isAr ? 'فحص البيانات الحية الآن' : 'Scan Live Data Now',
                    ),
                  ),
                ],
              ),
            )
          else
            Column(
              children: tasks.map((task) {
                final accent = _priorityColor(task);
                final subtitle = task.displaySubtitle(isAr);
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
                          : (task.priority == 'critical'
                                ? AppColors.statusDanger.withValues(alpha: 0.45)
                                : (isDark
                                      ? AppColors.adminBorder
                                      : const Color(0xFFE2E8F0))),
                    ),
                  ),
                  child: ListTile(
                    dense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    leading: Checkbox(
                      value: task.done,
                      activeColor: AppColors.statusSuccess,
                      onChanged: (_) => _toggleTask(task),
                    ),
                    title: Row(
                      children: [
                        if (task.isAuto)
                          Container(
                            margin: const EdgeInsetsDirectional.only(end: 6),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              isAr ? 'مباشر' : 'Live',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: accent,
                              ),
                            ),
                          ),
                        Expanded(
                          child: Text(
                            task.displayTitle(isAr),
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
                        ),
                      ],
                    ),
                    subtitle: subtitle != null
                        ? Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              subtitle,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: textSecondary,
                              ),
                            ),
                          )
                        : null,
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (task.hasRoute)
                          IconButton(
                            icon: Icon(
                              Icons.open_in_new_rounded,
                              size: 17,
                              color: accent,
                            ),
                            tooltip: isAr
                                ? 'فتح القسم أو الملف المعني'
                                : 'Open target screen',
                            onPressed: () => context.go(task.route!),
                          ),
                        IconButton(
                          icon: Icon(
                            Icons.edit_outlined,
                            size: 17,
                            color: textSecondary,
                          ),
                          tooltip: isAr ? 'تعديل المهمة' : 'Edit task',
                          onPressed: () => _editTask(task, isAr),
                        ),
                        IconButton(
                          icon: Icon(
                            Icons.delete_outline_rounded,
                            size: 18,
                            color: textSecondary,
                          ),
                          tooltip: isAr ? 'حذف المهمة' : 'Delete task',
                          onPressed: () => _confirmAndDeleteTask(task, isAr),
                        ),
                      ],
                    ),
                    onTap: () {
                      if (task.hasRoute) {
                        context.go(task.route!);
                      } else {
                        _toggleTask(task);
                      }
                    },
                  ),
                );
              }).toList(),
            ),
        ],
      ),
    );
  }
}
