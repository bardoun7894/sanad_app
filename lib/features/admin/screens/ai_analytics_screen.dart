import '../utils/report_period_picker.dart';
import '../../chat/widgets/ai_privacy_consent_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:cloud_functions/cloud_functions.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/l10n/language_provider.dart';
import '../../../routes/app_routes.dart';
import '../widgets/admin_bento_ui.dart';

// ─── Pure-Dart Helpers (top-level so they are unit-testable) ────────────────

/// Risk level → sort rank (higher = shown first).
int riskRank(String level) {
  switch (level.toLowerCase()) {
    case 'critical':
      return 4;
    case 'high':
      return 3;
    case 'moderate':
      return 2;
    case 'low':
      return 1;
    default:
      return 0;
  }
}

/// Trend → sort rank (higher = shown first).
int trendRank(String trend) {
  switch (trend.toLowerCase()) {
    case 'declining':
      return 2;
    case 'stable':
      return 1;
    case 'improving':
      return 0;
    default:
      return 0;
  }
}

/// Compare two user maps for table sort order:
/// primary: riskLevel desc, secondary: trend desc.
int compareUsers(Map<String, dynamic> a, Map<String, dynamic> b) {
  final riskA = riskRank(a['riskLevel'] as String? ?? '');
  final riskB = riskRank(b['riskLevel'] as String? ?? '');
  if (riskA != riskB) return riskB - riskA; // desc
  final trendA = trendRank(a['trend'] as String? ?? '');
  final trendB = trendRank(b['trend'] as String? ?? '');
  return trendB - trendA; // desc
}

/// How the analytics table can be ordered.
enum AiUserSort {
  /// Risk first, then trend — the original behaviour.
  risk,

  /// Most mood entries first ("أعلى نسبة إدخال").
  entries,

  /// Most recently logged mood first ("آخر مزاج").
  recent,
}

/// Parses the ISO-8601 `lastMoodAt` the callable returns. Null when the user
/// has never logged a mood, or when the value is unparseable.
DateTime? lastMoodDate(Map<String, dynamic> user) {
  final raw = user['lastMoodAt'];
  if (raw == null) return null;
  return DateTime.tryParse(raw.toString());
}

/// Keeps only users whose dominant mood matches [mood]. `'All'` keeps
/// everything. Users with no recorded mood cannot match a specific filter.
List<Map<String, dynamic>> applyMoodFilter(
  List<Map<String, dynamic>> users,
  String mood,
) {
  if (mood == 'All') return users;
  final wanted = mood.toLowerCase();
  return users
      .where((u) => (u['dominantMood'] as String? ?? '').toLowerCase() == wanted)
      .toList();
}

/// Keeps users whose last mood entry falls within [from]..[to] inclusive.
///
/// [to] covers the whole day: an admin picking "to 15 Feb" means everything up
/// to the end of the 15th, not up to midnight at its start.
///
/// Once either bound is set, users who have never logged a mood drop out —
/// they cannot satisfy a date question. With no bounds they are kept.
List<Map<String, dynamic>> applyDateRange(
  List<Map<String, dynamic>> users,
  DateTime? from,
  DateTime? to,
) {
  if (from == null && to == null) return users;
  final end = to == null
      ? null
      : DateTime(to.year, to.month, to.day, 23, 59, 59, 999);
  final start =
      from == null ? null : DateTime(from.year, from.month, from.day);
  return users.where((u) {
    final d = lastMoodDate(u);
    if (d == null) return false;
    if (start != null && d.isBefore(start)) return false;
    if (end != null && d.isAfter(end)) return false;
    return true;
  }).toList();
}

/// Returns a new list ordered by [sort]. Never mutates [users].
List<Map<String, dynamic>> sortUsersBy(
  List<Map<String, dynamic>> users,
  AiUserSort sort,
) {
  final out = [...users];
  switch (sort) {
    case AiUserSort.risk:
      out.sort(compareUsers);
    case AiUserSort.entries:
      out.sort((a, b) => ((b['totalMoodEntries'] as num?) ?? 0)
          .compareTo((a['totalMoodEntries'] as num?) ?? 0));
    case AiUserSort.recent:
      out.sort((a, b) {
        final da = lastMoodDate(a);
        final db = lastMoodDate(b);
        // Never-logged sorts last under "most recent", not first.
        if (da == null && db == null) return 0;
        if (da == null) return 1;
        if (db == null) return -1;
        return db.compareTo(da);
      });
  }
  return out;
}

/// Merges a freshly fetched page into the rows already on screen, keyed by
/// `userId`.
///
/// "Show more" used to append blindly, so an overlapping or repeated page put
/// the same person in the table twice. The later copy wins, so a re-fetch
/// refreshes a user's numbers rather than being discarded.
List<Map<String, dynamic>> mergeUserPages(
  List<Map<String, dynamic>> existing,
  List<Map<String, dynamic>> incoming,
) {
  final byId = <String, Map<String, dynamic>>{};
  for (final u in [...existing, ...incoming]) {
    byId[(u['userId'] ?? '').toString()] = u;
  }
  return byId.values.toList();
}

/// Human-readable relative time from a [DateTime].
String relativeTime(DateTime dt) {
  final diff = DateTime.now().difference(dt);
  if (diff.inSeconds < 60) return 'Just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
  if (diff.inHours < 24) return '${diff.inHours} hours ago';
  final days = diff.inDays;
  return days == 1 ? '1 day ago' : '$days days ago';
}

// ─── Mood/Trend display helpers ─────────────────────────────────────────────

IconData _moodIcon(String mood) {
  switch (mood.toLowerCase()) {
    case 'happy':
      return Icons.sentiment_very_satisfied_rounded;
    case 'calm':
      return Icons.spa_rounded;
    case 'anxious':
      return Icons.psychology_alt_rounded;
    case 'sad':
      return Icons.sentiment_dissatisfied_rounded;
    case 'angry':
      return Icons.sentiment_very_dissatisfied_rounded;
    case 'tired':
      return Icons.bedtime_rounded;
    default:
      return Icons.sentiment_neutral_rounded;
  }
}

Color _moodColor(String mood) {
  switch (mood.toLowerCase()) {
    case 'happy':
      return AppColors.success;
    case 'calm':
      return AppColors.primary;
    case 'anxious':
      return AppColors.riskHigh;
    case 'sad':
      return AppColors.statusInfo;
    case 'angry':
      return AppColors.riskCritical;
    case 'tired':
      return AppColors.warning;
    default:
      return AppColors.textMuted;
  }
}

IconData _trendIcon(String trend) {
  switch (trend.toLowerCase()) {
    case 'declining':
      return Icons.trending_down_rounded;
    case 'improving':
      return Icons.trending_up_rounded;
    default:
      return Icons.trending_flat_rounded;
  }
}

Color _trendColor(String trend) {
  switch (trend.toLowerCase()) {
    case 'declining':
      return AppColors.riskCritical;
    case 'improving':
      return AppColors.success;
    default:
      return AppColors.warning;
  }
}

Color _riskColor(String level) {
  switch (level.toLowerCase()) {
    case 'critical':
      return AppColors.riskCritical;
    case 'high':
      return AppColors.riskHigh;
    case 'moderate':
      return AppColors.riskModerate;
    case 'low':
      return AppColors.riskLow;
    default:
      return AppColors.textMuted;
  }
}

// ─── Filter options ──────────────────────────────────────────────────────────

const _filterOptions = ['All', 'Low', 'Moderate', 'High', 'Critical'];

const int kAiAnalyticsPageSize = 50;

typedef AiAnalyticsFetcher = Future<Map<String, dynamic>> Function(
  Map<String, dynamic> payload,
);

// ─── Screen ─────────────────────────────────────────────────────────────────

class AiAnalyticsScreen extends ConsumerStatefulWidget {
  final AiAnalyticsFetcher? fetcher;

  const AiAnalyticsScreen({super.key, this.fetcher});

  @override
  ConsumerState<AiAnalyticsScreen> createState() => _AiAnalyticsScreenState();
}

class _AiAnalyticsScreenState extends ConsumerState<AiAnalyticsScreen> {
  // State
  bool _loading = false;
  String? _error;
  List<Map<String, dynamic>> _allUsers = [];
  Map<String, dynamic>? _summary;
  String? _nextCursor;
  String? _generatedAt;
  bool _cached = false;
  String _activeFilter = 'All';
  bool _loadingMore = false;
  // Client asks, 2026-07-22: filter by date range and mood, and choose a sort.
  DateTime? _fromDate;
  DateTime? _toDate;
  String _moodFilter = 'All';
  AiUserSort _sort = AiUserSort.risk;

  @override
  void initState() {
    super.initState();
    _fetchUsers();
  }

  // ─── Data Fetching ─────────────────────────────────────────────────────────

  Future<void> _fetchUsers({
    bool loadMore = false,
    bool forceRefresh = false,
  }) async {
    if (loadMore) {
      setState(() => _loadingMore = true);
    } else {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    try {
      final payload = <String, dynamic>{
        'pageSize': kAiAnalyticsPageSize,
        if (forceRefresh) 'forceRefresh': true,
      };
      if (loadMore && _nextCursor != null) {
        payload['cursor'] = _nextCursor;
      }

      final Map<String, dynamic> data;
      if (widget.fetcher != null) {
        data = await widget.fetcher!(payload).timeout(
          const Duration(seconds: 15),
        );
      } else {
        final callable = FirebaseFunctions.instanceFor(region: 'us-central1')
            .httpsCallable(
              'analyzeAllUsers',
              options: HttpsCallableOptions(
                timeout: const Duration(seconds: 15),
              ),
            );
        final result = await callable
            .call(payload)
            .timeout(const Duration(seconds: 15));
        final raw = result.data;
        data = raw is Map
            ? Map<String, dynamic>.from(raw)
            : <String, dynamic>{};
      }

      if (!mounted) return;

      final incoming = (data['users'] as List<dynamic>? ?? [])
          .map((e) => e is Map ? Map<String, dynamic>.from(e) : <String, dynamic>{})
          .toList();

      // Sort incoming by risk desc, then trend desc
      incoming.sort(compareUsers);

      setState(() {
        if (loadMore) {
          // Merge by userId — a repeated or overlapping page used to put the
          // same person in the table twice.
          _allUsers = mergeUserPages(_allUsers, incoming);
          _allUsers.sort(compareUsers); // re-sort merged list
        } else {
          _allUsers = incoming;
        }
        final pageSummary = data['summary'] != null
            ? Map<String, dynamic>.from(data['summary'] as Map)
            : null;
        // The callable reports per-page counts. Replacing the summary on
        // "Show more" made the stat cards jump to describing only the newest
        // page, so accumulate instead.
        _summary = loadMore && _summary != null
            ? _mergeSummaries(_summary!, pageSummary)
            : pageSummary;
        _nextCursor = data['nextCursor'] as String?;
        _generatedAt = data['generatedAt']?.toString();
        _cached = data['cached'] == true;
        _loading = false;
        _loadingMore = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
        _loadingMore = false;
      });
    }
  }

  /// Adds a newly fetched page's counts onto the running totals.
  Map<String, dynamic> _mergeSummaries(
    Map<String, dynamic> running,
    Map<String, dynamic>? page,
  ) {
    if (page == null) return running;
    final byRisk = <String, dynamic>{
      ...(running['byRisk'] as Map?)?.cast<String, dynamic>() ?? {},
    };
    (page['byRisk'] as Map?)?.forEach((k, v) {
      byRisk[k.toString()] =
          ((byRisk[k.toString()] as num?) ?? 0) + ((v as num?) ?? 0);
    });
    return {
      ...running,
      'total': ((running['total'] as num?) ?? 0) + ((page['total'] as num?) ?? 0),
      'byRisk': byRisk,
      'activeLoggers7d': ((running['activeLoggers7d'] as num?) ?? 0) +
          ((page['activeLoggers7d'] as num?) ?? 0),
    };
  }

  /// Every mood present in the loaded rows, for the mood dropdown.
  List<String> get _availableMoods {
    final moods = _allUsers
        .map((u) => (u['dominantMood'] as String? ?? '').trim())
        .where((m) => m.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
    return ['All', ...moods];
  }

  bool get _hasActiveRefinement =>
      _fromDate != null ||
      _toDate != null ||
      _moodFilter != 'All' ||
      _sort != AiUserSort.risk;

  void _clearRefinements() => setState(() {
        _fromDate = null;
        _toDate = null;
        _moodFilter = 'All';
        _sort = AiUserSort.risk;
      });

  // ─── Filtered view ─────────────────────────────────────────────────────────

  List<Map<String, dynamic>> get _filteredUsers {
    var rows = _allUsers;
    if (_activeFilter != 'All') {
      rows = rows
          .where((u) =>
              (u['riskLevel'] as String? ?? '').toLowerCase() ==
              _activeFilter.toLowerCase())
          .toList();
    }
    rows = applyMoodFilter(rows, _moodFilter);
    rows = applyDateRange(rows, _fromDate, _toDate);
    return sortUsersBy(rows, _sort);
  }

  // ─── Generate report for a single user ─────────────────────────────────────

  Future<void> _generateReport(
    BuildContext ctx,
    String userId,
  ) async {
    final s = ref.read(stringsProvider);
    final locale = ref.read(languageProvider).locale.languageCode;

    if (!ctx.mounted) return;

    final period = await pickReportPeriod(ctx, s.reportPickPeriod);
    if (period == null || !ctx.mounted) return;
    showModalBottomSheet<void>(
      context: ctx,
      isDismissible: false,
      enableDrag: false,
      builder: (_) => Padding(
        padding: const EdgeInsets.all(32),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const CircularProgressIndicator(color: AppColors.primary),
            const SizedBox(width: 20),
            Expanded(
              child: Text(
                s.reportGenerating,
                style: const TextStyle(fontSize: 16),
              ),
            ),
          ],
        ),
      ),
    );

    try {
      final callable = FirebaseFunctions.instanceFor(region: 'us-central1')
          .httpsCallable('generateUserReport');
      await callable.call({
        'userId': userId,
        'locale': locale,
        ...reportPeriodPayload(period),
      });

      if (!ctx.mounted) return;
      Navigator.of(ctx).pop();
      ctx.push('${AppRoutes.adminPatientReports}?userId=$userId');
    } catch (e) {
      if (!ctx.mounted) return;
      Navigator.of(ctx).pop();
      ScaffoldMessenger.of(ctx).showSnackBar(
        SnackBar(
          content: Text(aiPrivacyErrorMessage(e, s, patientContext: true)),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  // ─── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    final isAr = ref.watch(languageProvider).language == AppLanguage.arabic;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary =
        isDark ? AppColors.adminTextPrimary : AppColors.textPrimary;
    final textSecondary =
        isDark ? AppColors.adminTextSecondary : AppColors.textSecondary;
    final cardBg = isDark ? AppColors.adminGlass : Colors.white;
    final borderColor =
        isDark ? AppColors.adminBorder : AppColors.borderLight;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: _loading
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircularProgressIndicator(color: AppColors.primary),
                  const SizedBox(height: 16),
                  Text(
                    isAr
                        ? 'جارٍ تحميل تحليلات الذكاء الاصطناعي...'
                        : 'Loading AI analytics...',
                    style: TextStyle(fontSize: 14, color: textSecondary),
                  ),
                ],
              ),
            )
          : _error != null
              ? _buildError(context, s, isDark, isAr, textPrimary, textSecondary)
              : _buildContent(
                  context,
                  s,
                  isDark,
                  isAr,
                  textPrimary,
                  textSecondary,
                  cardBg,
                  borderColor,
                ),
    );
  }

  Widget _buildError(
    BuildContext context,
    dynamic s,
    bool isDark,
    bool isAr,
    Color textPrimary,
    Color textSecondary,
  ) {
    return Center(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 460),
        margin: const EdgeInsets.all(24),
        padding: const EdgeInsets.all(28),
        decoration: AdminBento.cardDecoration(isDark),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.cloud_off_rounded,
              size: 48,
              color: AppColors.error.withValues(alpha: 0.8),
            ),
            const SizedBox(height: 16),
            Text(
              isAr
                  ? 'تعذر تحميل تحليلات الذكاء الاصطناعي — تحقق من الاتصال أو أعد المحاولة'
                  : 'Could not load AI analytics — check your connection and retry',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: () => _fetchUsers(forceRefresh: true),
              icon: const Icon(Icons.refresh_rounded),
              label: Text(isAr ? 'إعادة المحاولة' : (s.retry ?? 'Retry')),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent(
    BuildContext context,
    dynamic s,
    bool isDark,
    bool isAr,
    Color textPrimary,
    Color textSecondary,
    Color cardBg,
    Color borderColor,
  ) {
    return RefreshIndicator(
      onRefresh: () => _fetchUsers(forceRefresh: true),
      color: AppColors.primary,
      child: CustomScrollView(
        slivers: [
          // ── Header ──────────────────────────────────────────────────────────
          SliverToBoxAdapter(
            child: _buildHeader(context, s, isDark, isAr, textPrimary),
          ),

          // ── Summary Cards ────────────────────────────────────────────────────
          if (_summary != null)
            SliverToBoxAdapter(
              child: _buildSummaryCards(
                context,
                s,
                isDark,
                textPrimary,
                textSecondary,
                cardBg,
                borderColor,
              ),
            ),

          // ── Filter Chips ──────────────────────────────────────────────────────
          SliverToBoxAdapter(
            child: _buildFilterRow(context, s, isDark, textSecondary),
          ),

          // ── Date range / mood / sort ──────────────────────────────────────────
          SliverToBoxAdapter(
            child: _buildRefineRow(context, isDark, textPrimary, textSecondary),
          ),

          // ── Table ─────────────────────────────────────────────────────────────
          SliverToBoxAdapter(
            child: _buildTable(
              context,
              s,
              isDark,
              isAr,
              textPrimary,
              textSecondary,
              cardBg,
              borderColor,
            ),
          ),

          // ── Load more ─────────────────────────────────────────────────────────
          if (_nextCursor != null)
            SliverToBoxAdapter(
              child: _buildLoadMoreButton(context, s),
            ),

          const SliverPadding(padding: EdgeInsets.only(bottom: 32)),
        ],
      ),
    );
  }

  // ── Header ──────────────────────────────────────────────────────────────────

  Widget _buildHeader(
    BuildContext context,
    dynamic s,
    bool isDark,
    bool isAr,
    Color textPrimary,
  ) {
    final freshnessDt =
        _generatedAt != null ? DateTime.tryParse(_generatedAt!) : null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.aiAnalytics,
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: textPrimary,
                    letterSpacing: isAr ? 0 : -0.5,
                  ),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 10,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      s.analyzeAll,
                      style: TextStyle(
                        fontSize: 13,
                        color: isDark
                            ? AppColors.adminTextSecondary
                            : AppColors.textSecondary,
                      ),
                    ),
                    if (freshnessDt != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          isAr
                              ? (_cached ? 'محفوظة مؤقتاً' : 'محدّثة الآن')
                              : (_cached ? 'Cached' : 'Live'),
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          AdminHeaderIconButton(
            onTap: () => _fetchUsers(forceRefresh: true),
            icon: Icons.refresh_rounded,
            tooltip: isAr ? 'تحديث الآن' : 'Refresh',
          ),
        ],
      ),
    );
  }

  // ── Summary Cards ────────────────────────────────────────────────────────────

  Widget _buildSummaryCards(
    BuildContext context,
    dynamic s,
    bool isDark,
    Color textPrimary,
    Color textSecondary,
    Color cardBg,
    Color borderColor,
  ) {
    final byRisk = _summary?['byRisk'] as Map? ?? {};
    final high = (byRisk['high'] as num? ?? 0).toInt();
    final critical = (byRisk['critical'] as num? ?? 0).toInt();
    final total = (_summary?['total'] as num? ?? 0).toInt();
    final active7d = (_summary?['activeLoggers7d'] as num? ?? 0).toInt();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: _StatCard(
              label: 'Total Users',
              value: total.toString(),
              icon: Icons.people_rounded,
              color: AppColors.primary,
              isDark: isDark,
              cardBg: cardBg,
              borderColor: borderColor,
              textPrimary: textPrimary,
              textSecondary: textSecondary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _StatCard(
              label: s.highRiskCount,
              value: (high + critical).toString(),
              icon: Icons.warning_amber_rounded,
              color: AppColors.riskHigh,
              isDark: isDark,
              cardBg: cardBg,
              borderColor: borderColor,
              textPrimary: textPrimary,
              textSecondary: textSecondary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _StatCard(
              label: s.activeLoggers7d,
              value: active7d.toString(),
              icon: Icons.show_chart_rounded,
              color: AppColors.success,
              isDark: isDark,
              cardBg: cardBg,
              borderColor: borderColor,
              textPrimary: textPrimary,
              textSecondary: textSecondary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _StatCard(
              label: s.criticalRiskCount,
              value: critical.toString(),
              icon: Icons.crisis_alert_rounded,
              color: AppColors.riskCritical,
              isDark: isDark,
              cardBg: cardBg,
              borderColor: borderColor,
              textPrimary: textPrimary,
              textSecondary: textSecondary,
              hasCriticalBorder: true,
            ),
          ),
        ],
      ),
    );
  }

  // ── Filter Chips ─────────────────────────────────────────────────────────────

  Widget _buildFilterRow(
      BuildContext context, dynamic s, bool isDark, Color textSecondary) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      child: Row(
        children: _filterOptions.map((filter) {
          final isActive = _activeFilter == filter;
          Color chipColor;
          switch (filter) {
            case 'Low':
              chipColor = AppColors.riskLow;
              break;
            case 'Moderate':
              chipColor = AppColors.riskModerate;
              break;
            case 'High':
              chipColor = AppColors.riskHigh;
              break;
            case 'Critical':
              chipColor = AppColors.riskCritical;
              break;
            default:
              chipColor = AppColors.primary;
          }

          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilterChip(
              label: Text(filter),
              selected: isActive,
              onSelected: (_) => setState(() => _activeFilter = filter),
              selectedColor: chipColor.withValues(alpha: 0.2),
              checkmarkColor: chipColor,
              labelStyle: TextStyle(
                color: isActive ? chipColor : textSecondary,
                fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
                fontSize: 13,
              ),
              side: BorderSide(
                color: isActive
                    ? chipColor.withValues(alpha: 0.6)
                    : (isDark ? AppColors.adminBorder : AppColors.borderLight),
              ),
              backgroundColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  // ── Date range / mood / sort ────────────────────────────────────────────────

  String _fmtDate(DateTime? d) =>
      d == null ? '—' : '${d.year}-${_two(d.month)}-${_two(d.day)}';

  static String _two(int n) => n.toString().padLeft(2, '0');

  Future<void> _pickDate({required bool isFrom}) async {
    final now = DateTime.now();
    final initial = (isFrom ? _fromDate : _toDate) ?? now;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2024),
      lastDate: now,
    );
    if (picked == null) return;
    setState(() {
      if (isFrom) {
        _fromDate = picked;
        // Keep the range coherent rather than silently returning nothing.
        if (_toDate != null && _toDate!.isBefore(picked)) _toDate = picked;
      } else {
        _toDate = picked;
        if (_fromDate != null && _fromDate!.isAfter(picked)) _fromDate = picked;
      }
    });
  }

  Widget _buildRefineRow(
    BuildContext context,
    bool isDark,
    Color textPrimary,
    Color textSecondary,
  ) {
    final isAr = ref.watch(languageProvider).language == AppLanguage.arabic;
    final border = isDark ? AppColors.adminBorder : AppColors.borderLight;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          _pill(
            icon: Icons.event_rounded,
            label: isAr
                ? 'من: ${_fmtDate(_fromDate)}'
                : 'From: ${_fmtDate(_fromDate)}',
            active: _fromDate != null,
            border: border,
            textColor: textPrimary,
            onTap: () => _pickDate(isFrom: true),
          ),
          _pill(
            icon: Icons.event_available_rounded,
            label: isAr
                ? 'إلى: ${_fmtDate(_toDate)}'
                : 'To: ${_fmtDate(_toDate)}',
            active: _toDate != null,
            border: border,
            textColor: textPrimary,
            onTap: () => _pickDate(isFrom: false),
          ),
          _dropdownPill<String>(
            icon: Icons.mood_rounded,
            value: _moodFilter,
            items: _availableMoods,
            labelOf: (m) => m == 'All'
                ? (isAr ? 'المزاج: الكل' : 'Mood: All')
                : (isAr ? 'المزاج: $m' : 'Mood: $m'),
            active: _moodFilter != 'All',
            border: border,
            textColor: textPrimary,
            onChanged: (v) => setState(() => _moodFilter = v ?? 'All'),
          ),
          _dropdownPill<AiUserSort>(
            icon: Icons.sort_rounded,
            value: _sort,
            items: AiUserSort.values,
            labelOf: (v) => switch (v) {
              AiUserSort.risk => isAr ? 'الترتيب: الخطورة' : 'Sort: Risk',
              AiUserSort.entries =>
                isAr ? 'الترتيب: الأكثر تسجيلاً' : 'Sort: Most entries',
              AiUserSort.recent =>
                isAr ? 'الترتيب: أحدث مزاج' : 'Sort: Latest mood',
            },
            active: _sort != AiUserSort.risk,
            border: border,
            textColor: textPrimary,
            onChanged: (v) => setState(() => _sort = v ?? AiUserSort.risk),
          ),
          if (_hasActiveRefinement)
            TextButton.icon(
              onPressed: _clearRefinements,
              icon: const Icon(Icons.close_rounded, size: 16),
              label: Text(isAr ? 'مسح' : 'Clear'),
              style: TextButton.styleFrom(foregroundColor: textSecondary),
            ),
        ],
      ),
    );
  }

  Widget _pill({
    required IconData icon,
    required String label,
    required bool active,
    required Color border,
    required Color textColor,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: active ? AppColors.primary.withValues(alpha: 0.6) : border,
          ),
          color: active
              ? AppColors.primary.withValues(alpha: 0.10)
              : Colors.transparent,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon,
                size: 15, color: active ? AppColors.primary : textColor),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                color: active ? AppColors.primary : textColor,
                fontWeight: active ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _dropdownPill<T>({
    required IconData icon,
    required T value,
    required List<T> items,
    required String Function(T) labelOf,
    required bool active,
    required Color border,
    required Color textColor,
    required ValueChanged<T?> onChanged,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: active ? AppColors.primary.withValues(alpha: 0.6) : border,
        ),
        color: active
            ? AppColors.primary.withValues(alpha: 0.10)
            : Colors.transparent,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: active ? AppColors.primary : textColor),
          const SizedBox(width: 6),
          DropdownButton<T>(
            value: value,
            underline: const SizedBox.shrink(),
            isDense: true,
            borderRadius: BorderRadius.circular(12),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontSize: 13,
              color: active ? AppColors.primary : textColor,
              fontWeight: active ? FontWeight.w600 : FontWeight.w400,
            ),
            items: items
                .map((i) => DropdownMenuItem<T>(
                      value: i,
                      child: Text(labelOf(i)),
                    ))
                .toList(),
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }

  // ── Table ─────────────────────────────────────────────────────────────────────

  Widget _buildTable(
    BuildContext context,
    dynamic s,
    bool isDark,
    bool isAr,
    Color textPrimary,
    Color textSecondary,
    Color cardBg,
    Color borderColor,
  ) {
    final users = _filteredUsers;

    if (_allUsers.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 48),
          decoration: AdminBento.cardDecoration(isDark),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.psychology_alt_outlined,
                size: 48,
                color: textSecondary,
              ),
              const SizedBox(height: 12),
              Text(
                isAr
                    ? 'لا توجد بيانات تحليلات ذكاء اصطناعي بعد'
                    : 'No AI analytics data yet',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                isAr
                    ? 'ستظهر أنماط المستخدمين هنا فور تسجيل بيانات المزاج وتحليلها.'
                    : 'User patterns will appear here once mood entries are analyzed.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: textSecondary),
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: () => _fetchUsers(forceRefresh: true),
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: Text(isAr ? 'تحديث الآن' : 'Refresh Now'),
              ),
            ],
          ),
        ),
      );
    }

    if (users.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
          decoration: AdminBento.cardDecoration(isDark),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.filter_list_off_rounded,
                size: 40,
                color: textSecondary,
              ),
              const SizedBox(height: 12),
              Text(
                isAr
                    ? 'لا توجد نتائج مطابقة للفلاتر الحالية'
                    : 'No users match this filter.',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: textPrimary,
                ),
              ),
              const SizedBox(height: 14),
              ElevatedButton.icon(
                onPressed: () {
                  setState(() => _activeFilter = 'All');
                  _clearRefinements();
                },
                icon: const Icon(Icons.restart_alt_rounded, size: 16),
                label: Text(isAr ? 'إعادة ضبط الفلاتر' : 'Reset Filters'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      child: Container(
        decoration: AdminBento.cardDecoration(isDark),
        clipBehavior: Clip.antiAlias,
        // LayoutBuilder outside the horizontal scroll so constraints.maxWidth
        // is the Container's bounded width, not ∞.
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: constraints.maxWidth),
              child: DataTable(
            headingRowColor: WidgetStateProperty.all(
              AdminBento.surfaceMuted(isDark),
            ),
            dividerThickness: 1,
            dataRowMinHeight: 52,
            dataRowMaxHeight: 68,
            columnSpacing: 20,
            horizontalMargin: 16,
            columns: [
              DataColumn(
                label: Text(isAr ? 'الاسم' : 'Name',
                    style: _headerStyle(isDark, isAr, textSecondary)),
              ),
              DataColumn(
                label: Text(isAr ? 'البريد الإلكتروني' : 'Email',
                    style: _headerStyle(isDark, isAr, textSecondary)),
              ),
              DataColumn(
                label: Text(_stringOrKey(s, 'lastMood'),
                    style: _headerStyle(isDark, isAr, textSecondary)),
              ),
              DataColumn(
                label: Text(isAr ? 'الاتجاه' : 'Trend',
                    style: _headerStyle(isDark, isAr, textSecondary)),
              ),
              DataColumn(
                label: Text(isAr ? 'الخطورة' : 'Risk',
                    style: _headerStyle(isDark, isAr, textSecondary)),
              ),
              DataColumn(
                label: Text(
                    isAr
                        ? 'تاريخ آخر مزاج'
                        : '${_stringOrKey(s, 'lastMood')} date',
                    style: _headerStyle(isDark, isAr, textSecondary)),
              ),
              DataColumn(
                label: Text(_stringOrKey(s, 'totalEntries'),
                    style: _headerStyle(isDark, isAr, textSecondary)),
              ),
              DataColumn(
                label: Text(isAr ? 'إجراءات' : 'Actions',
                    style: _headerStyle(isDark, isAr, textSecondary)),
              ),
            ],
            rows: users.map((user) {
              return _buildRow(
                context,
                user,
                s,
                isDark,
                isAr,
                textPrimary,
                textSecondary,
              );
            }).toList(),
          ),
            ),
          ),
        ),
      ),
    );
  }

  TextStyle _headerStyle(bool isDark, bool isAr, Color textSecondary) {
    return TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w700,
      color: textSecondary,
      letterSpacing: isAr ? 0 : 0.5,
    );
  }

  // Safely grab a getter from s, fall back to the key name
  String _stringOrKey(dynamic s, String key) {
    try {
      switch (key) {
        case 'lastMood':
          return s.lastMood as String;
        case 'totalEntries':
          return s.totalEntries as String;
        default:
          return key;
      }
    } catch (_) {
      return key;
    }
  }

  DataRow _buildRow(
    BuildContext context,
    Map<String, dynamic> user,
    dynamic s,
    bool isDark,
    bool isAr,
    Color textPrimary,
    Color textSecondary,
  ) {
    final userId = user['userId'] as String? ?? '';
    final name = user['name'] as String? ?? '—';
    final email = user['email'] as String? ?? '—';
    final hasPatterns = user['hasPatterns'] != false &&
        (user['riskLevel'] != null || user['dominantMood'] != null);
    final mood = user['dominantMood'] as String? ?? '';
    final trend = user['trend'] as String? ?? '';
    final risk = user['riskLevel'] as String? ?? '';
    final totalEntries = (user['totalMoodEntries'] as num?)?.toInt() ?? 0;

    final lastMoodTs = user['lastMoodAt'];
    String lastMoodStr = '—';
    if (lastMoodTs != null) {
      try {
        final dt = lastMoodTs is num
            ? DateTime.fromMillisecondsSinceEpoch(lastMoodTs.toInt())
            : DateTime.parse(lastMoodTs as String);
        lastMoodStr = relativeTime(dt);
      } catch (_) {
        lastMoodStr = '—';
      }
    }

    final riskColor = hasPatterns && risk.isNotEmpty
        ? _riskColor(risk)
        : AppColors.textMuted;

    return DataRow(
      cells: [
        // Name
        DataCell(
          SizedBox(
            width: 120,
            child: Text(
              name,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontWeight: FontWeight.w600, color: textPrimary, fontSize: 13),
            ),
          ),
        ),

        // Email
        DataCell(
          SizedBox(
            width: 160,
            child: Text(
              email,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: textSecondary, fontSize: 12),
            ),
          ),
        ),

        // Dominant Mood
        DataCell(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(_moodIcon(mood), size: 17, color: _moodColor(mood)),
              const SizedBox(width: 6),
              Text(
                mood.isEmpty
                    ? (isAr ? 'غير متاح' : '—')
                    : _capitalize(mood),
                style: TextStyle(fontSize: 12, color: textPrimary),
              ),
            ],
          ),
        ),

        // Trend
        DataCell(
          hasPatterns && trend.isNotEmpty
              ? Icon(
                  _trendIcon(trend),
                  color: _trendColor(trend),
                  size: 20,
                )
              : Text('—', style: TextStyle(color: textSecondary, fontSize: 12)),
        ),

        // Risk Level chip
        DataCell(
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: riskColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                  color: riskColor.withValues(alpha: 0.4)),
            ),
            child: Text(
              hasPatterns && risk.isNotEmpty
                  ? _capitalize(risk)
                  : (isAr ? 'بانتظار التحليل' : 'Pending'),
              style: TextStyle(
                color: riskColor,
                fontWeight: FontWeight.w600,
                fontSize: 11,
              ),
            ),
          ),
        ),

        // Last mood date
        DataCell(
          Text(
            lastMoodStr,
            style: TextStyle(color: textSecondary, fontSize: 12),
          ),
        ),

        // Total entries
        DataCell(
          Text(
            totalEntries.toString(),
            style: TextStyle(color: textPrimary, fontSize: 13),
          ),
        ),

        // Actions
        DataCell(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Generate Report
              Tooltip(
                message: s.generateReport,
                child: TextButton.icon(
                  onPressed: () => _generateReport(context, userId),
                  icon: const Icon(Icons.summarize_rounded, size: 16),
                  label: const Text('Report'),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    textStyle: Theme.of(context)
                        .textTheme
                        .labelMedium
                        ?.copyWith(fontSize: 12, fontWeight: FontWeight.w600),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 4),
                  ),
                ),
              ),

              // View Profile
              Tooltip(
                message: s.viewProfile,
                child: TextButton.icon(
                  onPressed: () =>
                      context.push('/admin/users/$userId'),
                  icon: const Icon(Icons.person_rounded, size: 16),
                  label: const Text('Profile'),
                  style: TextButton.styleFrom(
                    foregroundColor:
                        isDark
                            ? AppColors.adminTextSecondary
                            : AppColors.textSecondary,
                    textStyle: Theme.of(context)
                        .textTheme
                        .labelMedium
                        ?.copyWith(fontSize: 12, fontWeight: FontWeight.w600),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 4),
                  ),
                ),
              ),

              // Overflow menu: Block / Unblock + Delete
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert_rounded, size: 16),
                tooltip: 'More actions',
                onSelected: (value) {
                  if (value == 'block') {
                    _confirmBlockUser(context, userId, user, s);
                  } else if (value == 'delete') {
                    _confirmDeleteUser(context, userId, user, s);
                  }
                },
                itemBuilder: (_) {
                  final isBlocked =
                      (user['is_blocked'] as bool?) ?? false;
                  return [
                    PopupMenuItem<String>(
                      value: 'block',
                      child: Row(
                        children: [
                          Icon(
                            isBlocked
                                ? Icons.lock_open_rounded
                                : Icons.block_rounded,
                            size: 16,
                            color: AppColors.warning,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            isBlocked ? s.unblockUser : s.blockUser,
                            style:
                                TextStyle(color: AppColors.warning),
                          ),
                        ],
                      ),
                    ),
                    PopupMenuItem<String>(
                      value: 'delete',
                      child: Row(
                        children: [
                          Icon(
                            Icons.delete_forever_rounded,
                            size: 16,
                            color: AppColors.error,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            s.deleteUser,
                            style: TextStyle(color: AppColors.error),
                          ),
                        ],
                      ),
                    ),
                  ];
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ── Block / Unblock user ─────────────────────────────────────────────────────

  Future<void> _confirmBlockUser(
    BuildContext ctx,
    String userId,
    Map<String, dynamic> user,
    dynamic s,
  ) async {
    final isBlocked = (user['is_blocked'] as bool?) ?? false;
    final confirmText =
        isBlocked ? s.unblockUserConfirm as String : s.blockUserConfirm as String;

    final confirmed = await showDialog<bool>(
      context: ctx,
      builder: (dialogCtx) => AlertDialog(
        title: Text(isBlocked ? s.unblockUser as String : s.blockUser as String),
        content: Text(confirmText),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: Text(s.cancel as String),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.warning,
              foregroundColor: Colors.white,
            ),
            child: Text(
                isBlocked ? s.unblockUser as String : s.blockUser as String),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      final callable = FirebaseFunctions.instanceFor(region: 'us-central1')
          .httpsCallable('setUserBlocked');
      await callable.call({'userId': userId, 'blocked': !isBlocked});

      if (!mounted) return;
      // Update local state
      setState(() {
        final idx = _allUsers.indexWhere((u) => u['userId'] == userId);
        if (idx != -1) {
          _allUsers[idx] = Map<String, dynamic>.from(_allUsers[idx])
            ..['is_blocked'] = !isBlocked;
        }
      });
      ScaffoldMessenger.of(ctx).showSnackBar(
        SnackBar(
          content: Text(
              isBlocked ? s.userUnblocked as String : s.userBlocked as String),
          backgroundColor: AppColors.success,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(ctx).showSnackBar(
        SnackBar(
          content: Text('$e'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  // ── Delete user ──────────────────────────────────────────────────────────────

  Future<void> _confirmDeleteUser(
    BuildContext ctx,
    String userId,
    Map<String, dynamic> user,
    dynamic s,
  ) async {
    bool understood = false;

    final confirmed = await showDialog<bool>(
      context: ctx,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => AlertDialog(
          title: Text(s.deleteUser as String),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(s.deleteUserConfirm as String),
              const SizedBox(height: 16),
              Row(
                children: [
                  Checkbox(
                    value: understood,
                    activeColor: AppColors.error,
                    onChanged: (v) =>
                        setDialogState(() => understood = v ?? false),
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: Text(s.iUnderstand as String)),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(false),
              child: Text(s.cancel as String),
            ),
            ElevatedButton(
              onPressed: understood
                  ? () => Navigator.of(dialogCtx).pop(true)
                  : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.error,
                foregroundColor: Colors.white,
              ),
              child: Text(s.deleteUser as String),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted) return;

    // Show progress sheet
    if (!mounted) return;
    showModalBottomSheet<void>(
      context: ctx,
      isDismissible: false,
      enableDrag: false,
      builder: (_) => Padding(
        padding: const EdgeInsets.all(32),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const CircularProgressIndicator(color: AppColors.error),
            const SizedBox(width: 20),
            Expanded(
              child: Text(
                s.deleting as String,
                style: const TextStyle(fontSize: 16),
              ),
            ),
          ],
        ),
      ),
    );

    try {
      final callable = FirebaseFunctions.instanceFor(region: 'us-central1')
          .httpsCallable('deleteUserAccount');
      await callable.call({'userId': userId});

      if (!mounted) return;
      Navigator.of(ctx).pop(); // dismiss progress sheet

      // Remove from local state
      setState(() {
        _allUsers.removeWhere((u) => u['userId'] == userId);
      });

      ScaffoldMessenger.of(ctx).showSnackBar(
        SnackBar(
          content: Text(s.userDeleted as String),
          backgroundColor: AppColors.success,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      Navigator.of(ctx).pop(); // dismiss progress sheet
      ScaffoldMessenger.of(ctx).showSnackBar(
        SnackBar(
          content: Text('$e'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  // ── Load more ─────────────────────────────────────────────────────────────────

  Widget _buildLoadMoreButton(BuildContext context, dynamic s) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: _loadingMore
            ? const CircularProgressIndicator(color: AppColors.primary)
            : OutlinedButton.icon(
                onPressed: () => _fetchUsers(loadMore: true),
                icon: const Icon(Icons.expand_more_rounded),
                label: Text(s.loadMore),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  side: const BorderSide(color: AppColors.primary),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
      ),
    );
  }
}

// ─── Stat Card Widget ────────────────────────────────────────────────────────

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final bool isDark;
  final Color cardBg;
  final Color borderColor;
  final Color textPrimary;
  final Color textSecondary;
  final bool hasCriticalBorder;

  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    required this.isDark,
    required this.cardBg,
    required this.borderColor,
    required this.textPrimary,
    required this.textSecondary,
    this.hasCriticalBorder = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      decoration: AdminBento.cardDecoration(
        isDark,
        borderColor: hasCriticalBorder
            ? AppColors.riskCritical.withValues(alpha: 0.45)
            : null,
        borderWidth: hasCriticalBorder ? 1.4 : 1.0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: color, size: 18),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            value,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: textPrimary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(fontSize: 12, color: textSecondary),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

// ─── Helpers ─────────────────────────────────────────────────────────────────

String _capitalize(String s) =>
    s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
