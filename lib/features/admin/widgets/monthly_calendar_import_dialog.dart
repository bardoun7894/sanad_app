import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../services/monthly_content_calendar_service.dart';

/// Opens the unified Monthly Content Calendar (missing-day audit + JSON/CSV
/// bulk import) backed by [MonthlyContentCalendarService].
Future<void> showMonthlyCalendarAndImportDialog(
  BuildContext context, {
  required bool isAr,
  VoidCallback? onImported,
}) async {
  await showDialog<void>(
    context: context,
    builder: (ctx) => _MonthlyCalendarImportDialog(
      isAr: isAr,
      onImported: onImported,
    ),
  );
}

class _MonthlyCalendarImportDialog extends StatefulWidget {
  final bool isAr;
  final VoidCallback? onImported;

  const _MonthlyCalendarImportDialog({
    required this.isAr,
    this.onImported,
  });

  @override
  State<_MonthlyCalendarImportDialog> createState() =>
      _MonthlyCalendarImportDialogState();
}

class _MonthlyCalendarImportDialogState
    extends State<_MonthlyCalendarImportDialog>
    with SingleTickerProviderStateMixin {
  final _service = MonthlyContentCalendarService();
  final _importCtrl = TextEditingController();
  late final TabController _tabCtrl;

  DateTime _selectedMonth = DateTime(DateTime.now().year, DateTime.now().month);
  MonthlyCalendarAudit? _audit;
  bool _loading = true;
  String? _error;

  MonthlyImportBundle? _parsedBundle;
  bool _importing = false;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 2, vsync: this);
    _loadAudit();
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    _importCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadAudit() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final audit = await _service.loadMonthlyAudit(
        firestore: FirebaseFirestore.instance,
        year: _selectedMonth.year,
        month: _selectedMonth.month,
      );
      if (mounted) {
        setState(() {
          _audit = audit;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  void _shiftMonth(int delta) {
    setState(() {
      _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month + delta);
    });
    _loadAudit();
  }

  void _parseInput() {
    final raw = _importCtrl.text.trim();
    if (raw.isEmpty) {
      setState(() => _parsedBundle = null);
      return;
    }
    setState(() {
      _parsedBundle = MonthlyContentCalendarService.parseMonthlyPayload(raw);
    });
  }

  Future<void> _commitImport() async {
    final bundle = _parsedBundle;
    if (bundle == null || _importing) return;
    setState(() => _importing = true);
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid ?? 'admin';
      final written = await _service.commitImportBundle(
        firestore: FirebaseFirestore.instance,
        bundle: bundle,
        adminUid: uid,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.isAr
                ? 'تم استيراد $written عنصراً بنجاح وتحديث التقويم الشهري'
                : 'Imported $written items successfully',
          ),
          backgroundColor: AppColors.statusSuccess,
        ),
      );
      widget.onImported?.call();
      await _loadAudit();
      _tabCtrl.animateTo(0);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(widget.isAr ? 'فشل الاستيراد: $e' : 'Import failed: $e'),
          backgroundColor: AppColors.statusDanger,
        ),
      );
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAr = widget.isAr;
    final monthLabel =
        '${_selectedMonth.year}-${_selectedMonth.month.toString().padLeft(2, '0')}';

    return AlertDialog(
      titlePadding: const EdgeInsets.fromLTRB(20, 16, 16, 0),
      title: Row(
        children: [
          const Icon(Icons.calendar_month_rounded, color: AppColors.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              isAr
                  ? 'التقويم الشهري واستيراد المحتوى'
                  : 'Monthly Calendar & Bulk Import',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
          ),
          IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close_rounded),
          ),
        ],
      ),
      content: SizedBox(
        width: 720,
        height: 520,
        child: Column(
          children: [
            TabBar(
              controller: _tabCtrl,
              labelColor: AppColors.primary,
              tabs: [
                Tab(
                  icon: const Icon(Icons.grid_view_rounded, size: 18),
                  text: isAr ? 'التقويم والأيام الناقصة' : 'Calendar & Gaps',
                ),
                Tab(
                  icon: const Icon(Icons.upload_file_rounded, size: 18),
                  text: isAr ? 'استيراد JSON / CSV' : 'JSON / CSV Import',
                ),
              ],
            ),
            const SizedBox(height: 12),
            Expanded(
              child: TabBarView(
                controller: _tabCtrl,
                children: [
                  _buildCalendarTab(isAr, monthLabel),
                  _buildImportTab(isAr),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCalendarTab(bool isAr, String monthLabel) {
    final audit = _audit;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              onPressed: () => _shiftMonth(-1),
              icon: const Icon(Icons.chevron_left_rounded),
            ),
            Text(
              monthLabel,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            IconButton(
              onPressed: () => _shiftMonth(1),
              icon: const Icon(Icons.chevron_right_rounded),
            ),
            const Spacer(),
            IconButton(
              onPressed: _loadAudit,
              icon: const Icon(Icons.refresh_rounded),
              tooltip: isAr ? 'تحديث' : 'Refresh',
            ),
          ],
        ),
        if (_loading)
          const Expanded(
            child: Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            ),
          )
        else if (_error != null)
          Expanded(
            child: Center(
              child: Text(
                isAr ? 'تعذر تحميل التقويم: $_error' : 'Error: $_error',
                style: const TextStyle(color: AppColors.statusDanger),
              ),
            ),
          )
        else if (audit != null) ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _summaryChip(
                label: isAr
                    ? 'أيام ناقصة التحدي: ${audit.missingChallengeDays.length}'
                    : 'Missing challenges: ${audit.missingChallengeDays.length}',
                isWarn: audit.missingChallengeDays.isNotEmpty,
              ),
              _summaryChip(
                label: isAr
                    ? 'أيام ناقصة الاقتباس: ${audit.missingQuoteDays.length}'
                    : 'Missing quotes: ${audit.missingQuoteDays.length}',
                isWarn: audit.missingQuoteDays.isNotEmpty,
              ),
              _summaryChip(
                label: isAr
                    ? 'أيام بدون إشعار: ${audit.missingNotificationDays.length}'
                    : 'No notifications: ${audit.missingNotificationDays.length}',
                isWarn: false,
              ),
              if (audit.missingMoodAdvice.isNotEmpty)
                _summaryChip(
                  label: isAr
                      ? 'نصائح مزاج ناقصة: ${audit.missingMoodAdvice.join('، ')}'
                      : 'Missing moods: ${audit.missingMoodAdvice.join(', ')}',
                  isWarn: true,
                ),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: GridView.builder(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 7,
                mainAxisSpacing: 6,
                crossAxisSpacing: 6,
                childAspectRatio: 1.15,
              ),
              itemCount: audit.days.length,
              itemBuilder: (context, i) {
                final day = audit.days[i];
                final bg = day.isMissingContent
                    ? AppColors.statusWarning.withValues(alpha: 0.14)
                    : AppColors.statusSuccess.withValues(alpha: 0.14);
                final border = day.isMissingContent
                    ? AppColors.statusWarning
                    : AppColors.statusSuccess;
                return Tooltip(
                  message: day.missingLabels.isEmpty
                      ? '${day.dateKey}: ${isAr ? 'مكتمل' : 'Complete'}'
                      : '${day.dateKey}: ${isAr ? 'ناقص' : 'Missing'} (${day.missingLabels.join('، ')})',
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: bg,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: border.withValues(alpha: 0.5)),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          '${day.date.day}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            _dot(day.hasChallenge, 'ت'),
                            const SizedBox(width: 3),
                            _dot(day.hasQuote, 'ق'),
                            const SizedBox(width: 3),
                            _dot(day.hasNotification, 'إ'),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildImportTab(bool isAr) {
    final bundle = _parsedBundle;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            OutlinedButton.icon(
              onPressed: () {
                _importCtrl.text =
                    MonthlyContentCalendarService.sampleJsonTemplate(
                      _selectedMonth.year,
                      _selectedMonth.month,
                    );
                _parseInput();
              },
              icon: const Icon(Icons.code_rounded, size: 16),
              label: Text(isAr ? 'تعبئة قالب JSON جاهز' : 'Load JSON Template'),
            ),
            const SizedBox(width: 8),
            FilledButton.tonalIcon(
              onPressed: _parseInput,
              icon: const Icon(Icons.fact_check_outlined, size: 16),
              label: Text(isAr ? 'فحص الملف قبل الحفظ' : 'Validate Payload'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Expanded(
          child: TextField(
            controller: _importCtrl,
            maxLines: null,
            expands: true,
            textAlignVertical: TextAlignVertical.top,
            style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
            decoration: InputDecoration(
              hintText: isAr
                  ? 'الصق محتوى JSON أو CSV هنا (quotes, challenges, mood_advice, notifications)...'
                  : 'Paste JSON or CSV payload here...',
              border: const OutlineInputBorder(),
            ),
          ),
        ),
        if (bundle != null) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isAr
                      ? 'جاهز للاستيراد: ${bundle.challenges.length} تحديات · ${bundle.quotes.length} اقتباسات · ${bundle.moodAdvice.length} نصائح مزاج · ${bundle.notifications.length} إشعارات'
                      : 'Ready: ${bundle.challenges.length} challenges · ${bundle.quotes.length} quotes · ${bundle.moodAdvice.length} mood tips · ${bundle.notifications.length} notifications',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                if (bundle.warnings.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      bundle.warnings.take(3).join(' | '),
                      style: const TextStyle(
                        color: AppColors.statusWarning,
                        fontSize: 12,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 10),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: FilledButton.icon(
            onPressed: (bundle == null || _importing) ? null : _commitImport,
            icon: _importing
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.cloud_upload_rounded, size: 18),
            label: Text(
              isAr ? 'استيراد وحفظ في قاعدة البيانات' : 'Import to Firestore',
            ),
          ),
        ),
      ],
    );
  }

  Widget _summaryChip({required String label, required bool isWarn}) {
    final color = isWarn ? AppColors.statusWarning : AppColors.statusSuccess;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _dot(bool ok, String letter) {
    return Container(
      width: 14,
      height: 14,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: ok
            ? AppColors.statusSuccess.withValues(alpha: 0.25)
            : Colors.grey.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        letter,
        style: TextStyle(
          fontSize: 9,
          fontWeight: FontWeight.w700,
          color: ok ? AppColors.statusSuccess : Colors.grey,
        ),
      ),
    );
  }
}
