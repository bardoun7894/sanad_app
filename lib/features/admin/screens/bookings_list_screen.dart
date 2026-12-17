import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/l10n/language_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../providers/admin_booking_provider.dart';
import '../../therapist_portal/models/therapist_booking.dart';
import '../../therapists/models/therapist.dart';
import 'package:intl/intl.dart' hide TextDirection;
import '../../../core/utils/responsive.dart';
import '../widgets/admin_bento_ui.dart';
import '../widgets/booking_detail_sheet.dart';

// Filter state provider
final bookingsFilterProvider = StateProvider<BookingsFilter>(
  (ref) => BookingsFilter(),
);

class BookingsFilter {
  final String searchQuery;
  final DateTime? startDate;
  final DateTime? endDate;
  final String? sessionTypeFilter;

  BookingsFilter({
    this.searchQuery = '',
    this.startDate,
    this.endDate,
    this.sessionTypeFilter,
  });

  BookingsFilter copyWith({
    String? searchQuery,
    DateTime? startDate,
    DateTime? endDate,
    String? sessionTypeFilter,
    bool clearStartDate = false,
    bool clearEndDate = false,
    bool clearSessionType = false,
  }) {
    return BookingsFilter(
      searchQuery: searchQuery ?? this.searchQuery,
      startDate: clearStartDate ? null : (startDate ?? this.startDate),
      endDate: clearEndDate ? null : (endDate ?? this.endDate),
      sessionTypeFilter: clearSessionType
          ? null
          : (sessionTypeFilter ?? this.sessionTypeFilter),
    );
  }
}

class BookingsListScreen extends ConsumerStatefulWidget {
  const BookingsListScreen({super.key});

  @override
  ConsumerState<BookingsListScreen> createState() => _BookingsListScreenState();
}

class _BookingsListScreenState extends ConsumerState<BookingsListScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final _searchController = TextEditingController();
  bool _isTableView = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    Future.microtask(() => ref.read(adminBookingProvider.notifier).refresh());
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(adminBookingProvider);
    final filter = ref.watch(bookingsFilterProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isAr = ref.watch(languageProvider).language == AppLanguage.arabic;
    final allBookingsSorted = [...state.allBookings]
      ..sort((a, b) => b.scheduledTime.compareTo(a.scheduledTime));
    final upcomingSorted = [...state.upcomingBookings]
      ..sort((a, b) => b.scheduledTime.compareTo(a.scheduledTime));
    final completedSorted = [...state.completedBookings]
      ..sort((a, b) => b.scheduledTime.compareTo(a.scheduledTime));
    final cancelledSorted = [...state.cancelledBookings]
      ..sort((a, b) => b.scheduledTime.compareTo(a.scheduledTime));

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Padding(
        padding: AdminResponsive.pagePadding(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            _buildHeader(isDark, isAr, state),
            const SizedBox(height: 24),

            // Search and Filters
            _buildSearchAndFilters(isDark, isAr, filter),
            const SizedBox(height: 20),

            // Tabs with counts
            _buildTabs(isDark, isAr, state),
            const SizedBox(height: 16),

            // Content
            Expanded(
              child: state.isLoading && state.bookings.isEmpty
                  ? _buildLoadingState(isDark, isAr)
                  : state.error != null && state.bookings.isEmpty
                  ? _buildErrorState(state.error!, isDark, isAr)
                  : TabBarView(
                      controller: _tabController,
                      children: [
                        _buildBookingsView(
                          sourceBookings: allBookingsSorted,
                          filteredBookings: _filterBookings(
                            allBookingsSorted,
                            filter,
                          ),
                          filter: filter,
                          isAllTab: true,
                          state: state,
                          isDark: isDark,
                          isAr: isAr,
                        ),
                        _buildBookingsView(
                          sourceBookings: upcomingSorted,
                          filteredBookings: _filterBookings(
                            upcomingSorted,
                            filter,
                          ),
                          filter: filter,
                          isAllTab: false,
                          state: state,
                          isDark: isDark,
                          isAr: isAr,
                        ),
                        _buildBookingsView(
                          sourceBookings: completedSorted,
                          filteredBookings: _filterBookings(
                            completedSorted,
                            filter,
                          ),
                          filter: filter,
                          isAllTab: false,
                          state: state,
                          isDark: isDark,
                          isAr: isAr,
                        ),
                        _buildBookingsView(
                          sourceBookings: cancelledSorted,
                          filteredBookings: _filterBookings(
                            cancelledSorted,
                            filter,
                          ),
                          filter: filter,
                          isAllTab: false,
                          state: state,
                          isDark: isDark,
                          isAr: isAr,
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  List<TherapistBooking> _filterBookings(
    List<TherapistBooking> bookings,
    BookingsFilter filter,
  ) {
    return bookings.where((booking) {
      // Search filter
      if (filter.searchQuery.isNotEmpty) {
        final query = filter.searchQuery.toLowerCase();
        final clientMatch = booking.clientName.toLowerCase().contains(query);
        if (!clientMatch) return false;
      }

      // Date range filter
      if (filter.startDate != null) {
        if (booking.scheduledTime.isBefore(filter.startDate!)) return false;
      }
      if (filter.endDate != null) {
        if (booking.scheduledTime.isAfter(filter.endDate!)) return false;
      }

      // Session type filter
      if (filter.sessionTypeFilter != null) {
        if (booking.sessionType.firestoreValue != filter.sessionTypeFilter)
          return false;
      }

      return true;
    }).toList();
  }

  bool _hasActiveFilters(BookingsFilter filter) =>
      filter.searchQuery.trim().isNotEmpty ||
      filter.startDate != null ||
      filter.endDate != null ||
      filter.sessionTypeFilter != null;

  void _resetFilters() {
    _searchController.clear();
    ref.read(bookingsFilterProvider.notifier).state = BookingsFilter();
  }

  Widget _buildHeader(bool isDark, bool isAr, AdminBookingState state) {
    final isMobile = AdminResponsive.isMobile(context);
    final loadedCount = state.allBookings.length;
    final serverTotal = state.totalCount;
    final upcomingCount = state.upcomingBookings.length;
    final todayCount = state.allBookings.where((b) {
      final today = DateTime.now();
      return b.scheduledTime.year == today.year &&
          b.scheduledTime.month == today.month &&
          b.scheduledTime.day == today.day;
    }).length;

    final totalLabel = (serverTotal != null && serverTotal > loadedCount)
        ? (isAr
              ? '$serverTotal إجمالي ($loadedCount محمّل)'
              : '$serverTotal total ($loadedCount loaded)')
        : (isAr ? '$loadedCount إجمالي' : '$loadedCount total');

    final titleAndStats = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          isAr ? 'المواعيد والحجوزات' : AppStrings.adminAppointments,
          style: TextStyle(
            fontSize: isMobile ? 22 : 28,
            fontWeight: FontWeight.bold,
            color: isDark ? Colors.white : AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              totalLabel,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: isDark
                    ? AppColors.adminTextSecondary
                    : AppColors.textSecondary,
              ),
            ),
            _StatDot(
              label: isAr ? '$todayCount اليوم' : '$todayCount today',
              color: AppColors.statusInfo,
            ),
            _StatDot(
              label: isAr ? '$upcomingCount قادمة' : '$upcomingCount upcoming',
              color: AppColors.statusSuccess,
            ),
          ],
        ),
      ],
    );

    final actions = Wrap(
      spacing: 12,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Container(
          decoration: BoxDecoration(
            color: isDark
                ? AppColors.adminGlass.withValues(alpha: 0.3)
                : Colors.white,
            borderRadius: BorderRadius.circular(AppTheme.radiusMd),
            border: Border.all(
              color: isDark ? AppColors.adminBorder : AppColors.border,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _ViewToggleButton(
                icon: Icons.table_chart_outlined,
                isActive: _isTableView,
                isDark: isDark,
                onTap: () => setState(() => _isTableView = true),
              ),
              _ViewToggleButton(
                icon: Icons.view_agenda_outlined,
                isActive: !_isTableView,
                isDark: isDark,
                onTap: () => setState(() => _isTableView = false),
              ),
            ],
          ),
        ),
        Tooltip(
          message: AppStrings.adminNewBookingComingSoon,
          child: _ActionButton(
            icon: Icons.add_rounded,
            label: AppStrings.adminNewBooking,
            isPrimary: true,
            isDark: isDark,
            onPressed: null,
            isDisabled: true,
          ),
        ),
        _ActionButton(
          icon: Icons.refresh_rounded,
          label: AppStrings.adminRefresh,
          isDark: isDark,
          onPressed: () => ref.read(adminBookingProvider.notifier).refresh(),
        ),
      ],
    );

    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          titleAndStats,
          const SizedBox(height: 12),
          actions,
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(child: titleAndStats),
        actions,
      ],
    );
  }

  Widget _buildSearchAndFilters(
    bool isDark,
    bool isAr,
    BookingsFilter filter,
  ) {
    final isMobile = AdminResponsive.isMobile(context);
    final searchHint =
        isAr ? 'ابحث باسم العميل...' : 'Search by client name...';
    final typeLabel = isAr ? 'النوع' : 'Type';
    final typeItems = <DropdownMenuItem<String?>>[
      DropdownMenuItem(
        value: null,
        child: Text(isAr ? 'كل الأنواع' : 'All Types'),
      ),
      DropdownMenuItem(
        value: 'audio',
        child: Text(isAr ? 'مكالمة صوتية' : 'Audio'),
      ),
      DropdownMenuItem(
        value: 'chat',
        child: Text(isAr ? 'محادثة' : 'Chat'),
      ),
      DropdownMenuItem(
        value: 'in_person',
        child: Text(isAr ? 'حضوري' : 'In Person'),
      ),
    ];

    if (isMobile) {
      return Column(
        children: [
          Container(
            height: 44,
            decoration: BoxDecoration(
              color: isDark
                  ? AppColors.adminGlass.withValues(alpha: 0.3)
                  : Colors.white,
              borderRadius: BorderRadius.circular(AppTheme.radiusMd),
              border: Border.all(
                color: isDark ? AppColors.adminBorder : AppColors.border,
              ),
            ),
            child: TextField(
              controller: _searchController,
              onChanged: (value) {
                ref.read(bookingsFilterProvider.notifier).state = filter
                    .copyWith(searchQuery: value);
              },
              style: TextStyle(
                color: isDark ? Colors.white : AppColors.textPrimary,
                fontSize: 14,
              ),
              decoration: InputDecoration(
                hintText: searchHint,
                hintStyle: TextStyle(
                  color: isDark
                      ? AppColors.adminTextSecondary
                      : AppColors.textMuted,
                  fontSize: 14,
                ),
                prefixIcon: Icon(
                  Icons.search_rounded,
                  color: isDark
                      ? AppColors.adminTextSecondary
                      : AppColors.textMuted,
                  size: 20,
                ),
                suffixIcon: filter.searchQuery.isNotEmpty
                    ? IconButton(
                        icon: Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: isDark
                              ? AppColors.adminTextSecondary
                              : AppColors.textMuted,
                        ),
                        onPressed: () {
                          _searchController.clear();
                          ref.read(bookingsFilterProvider.notifier).state =
                              filter.copyWith(searchQuery: '');
                        },
                      )
                    : null,
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          _DateRangeButton(
            isDark: isDark,
            startDate: filter.startDate,
            endDate: filter.endDate,
            onDateRangeSelected: (start, end) {
              ref.read(bookingsFilterProvider.notifier).state = filter.copyWith(
                startDate: start,
                endDate: end,
              );
            },
            onClear: () {
              ref.read(bookingsFilterProvider.notifier).state = filter.copyWith(
                clearStartDate: true,
                clearEndDate: true,
              );
            },
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _FilterDropdown(
                  label: typeLabel,
                  value: filter.sessionTypeFilter,
                  isDark: isDark,
                  items: typeItems,
                  onChanged: (value) {
                    ref
                        .read(bookingsFilterProvider.notifier)
                        .state = value == null
                        ? filter.copyWith(clearSessionType: true)
                        : filter.copyWith(sessionTypeFilter: value);
                  },
                ),
              ),
            ],
          ),
        ],
      );
    }

    return Row(
      children: [
        // Search Bar
        Expanded(
          flex: 2,
          child: Container(
            height: 44,
            decoration: BoxDecoration(
              color: isDark
                  ? AppColors.adminGlass.withValues(alpha: 0.3)
                  : Colors.white,
              borderRadius: BorderRadius.circular(AppTheme.radiusMd),
              border: Border.all(
                color: isDark ? AppColors.adminBorder : AppColors.border,
              ),
            ),
            child: TextField(
              controller: _searchController,
              onChanged: (value) {
                ref.read(bookingsFilterProvider.notifier).state = filter
                    .copyWith(searchQuery: value);
              },
              style: TextStyle(
                color: isDark ? Colors.white : AppColors.textPrimary,
                fontSize: 14,
              ),
              decoration: InputDecoration(
                hintText: searchHint,
                hintStyle: TextStyle(
                  color: isDark
                      ? AppColors.adminTextSecondary
                      : AppColors.textMuted,
                  fontSize: 14,
                ),
                prefixIcon: Icon(
                  Icons.search_rounded,
                  color: isDark
                      ? AppColors.adminTextSecondary
                      : AppColors.textMuted,
                  size: 20,
                ),
                suffixIcon: filter.searchQuery.isNotEmpty
                    ? IconButton(
                        icon: Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: isDark
                              ? AppColors.adminTextSecondary
                              : AppColors.textMuted,
                        ),
                        onPressed: () {
                          _searchController.clear();
                          ref.read(bookingsFilterProvider.notifier).state =
                              filter.copyWith(searchQuery: '');
                        },
                      )
                    : null,
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 16),

        // Date Range Picker
        _DateRangeButton(
          isDark: isDark,
          startDate: filter.startDate,
          endDate: filter.endDate,
          onDateRangeSelected: (start, end) {
            ref.read(bookingsFilterProvider.notifier).state = filter.copyWith(
              startDate: start,
              endDate: end,
            );
          },
          onClear: () {
            ref.read(bookingsFilterProvider.notifier).state = filter.copyWith(
              clearStartDate: true,
              clearEndDate: true,
            );
          },
        ),
        const SizedBox(width: 12),

        // Session Type Filter
        _FilterDropdown(
          label: typeLabel,
          value: filter.sessionTypeFilter,
          isDark: isDark,
          items: typeItems,
          onChanged: (value) {
            ref.read(bookingsFilterProvider.notifier).state = value == null
                ? filter.copyWith(clearSessionType: true)
                : filter.copyWith(sessionTypeFilter: value);
          },
        ),
        if (_hasActiveFilters(filter)) ...[
          const SizedBox(width: 10),
          TextButton.icon(
            onPressed: _resetFilters,
            icon: const Icon(Icons.filter_alt_off_rounded, size: 16),
            label: Text(isAr ? 'إعادة ضبط الفلاتر' : 'Reset Filters'),
          ),
        ],
      ],
    );
  }

  Widget _buildTabs(bool isDark, bool isAr, AdminBookingState state) {
    return Container(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: isDark ? AppColors.adminBorder : AppColors.borderLight,
          ),
        ),
      ),
      child: TabBar(
        controller: _tabController,
        isScrollable: true,
        labelColor: AppColors.primary,
        unselectedLabelColor: isDark
            ? AppColors.adminTextSecondary
            : AppColors.textSecondary,
        indicatorColor: AppColors.primary,
        indicatorWeight: 2,
        labelStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        unselectedLabelStyle: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
        tabs: [
          _TabWithBadge(
            label: isAr ? 'الكل' : 'All',
            count: state.allBookings.length,
            color: AppColors.primary,
          ),
          _TabWithBadge(
            label: isAr ? 'القادمة' : 'Upcoming',
            count: state.upcomingBookings.length,
            color: AppColors.statusInfo,
          ),
          _TabWithBadge(
            label: isAr ? 'المكتملة والسابقة' : 'Completed & Past',
            count: state.completedBookings.length,
            color: AppColors.statusSuccess,
          ),
          _TabWithBadge(
            label: isAr ? 'الملغاة' : 'Cancelled',
            count: state.cancelledBookings.length,
            color: AppColors.statusDanger,
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingState(bool isDark, bool isAr) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const CircularProgressIndicator(color: AppColors.primary),
          const SizedBox(height: 16),
          Text(
            isAr ? 'جارٍ تحميل المواعيد...' : 'Loading appointments...',
            style: TextStyle(
              fontSize: 14,
              color: isDark
                  ? AppColors.adminTextSecondary
                  : AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState(String error, bool isDark, bool isAr) {
    return Center(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 460),
        padding: const EdgeInsets.all(28),
        decoration: AdminBento.cardDecoration(isDark),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline_rounded,
              size: 44,
              color: AppColors.statusDanger,
            ),
            const SizedBox(height: 14),
            Text(
              isAr
                  ? 'تعذر تحميل المواعيد — تحقق من الاتصال أو أعد المحاولة'
                  : 'Could not load appointments — check your connection and retry',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: isDark ? Colors.white : AppColors.textPrimary,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 18),
            ElevatedButton.icon(
              onPressed: () =>
                  ref.read(adminBookingProvider.notifier).refresh(),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: Text(isAr ? 'إعادة المحاولة' : 'Retry'),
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

  Widget _buildBookingsView({
    required List<TherapistBooking> sourceBookings,
    required List<TherapistBooking> filteredBookings,
    required BookingsFilter filter,
    required bool isAllTab,
    required AdminBookingState state,
    required bool isDark,
    required bool isAr,
  }) {
    if (filteredBookings.isEmpty) {
      final isFilteredEmpty =
          sourceBookings.isNotEmpty && _hasActiveFilters(filter);
      return _buildEmptyState(
        isDark: isDark,
        isAr: isAr,
        isAllTab: isAllTab,
        isFilteredEmpty: isFilteredEmpty,
      );
    }

    return Column(
      children: [
        Expanded(
          child: _isTableView
              ? _buildTableView(filteredBookings, isDark, isAr)
              : _buildCardView(filteredBookings, isDark, isAr),
        ),
        if (state.hasMore)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Center(
              child: OutlinedButton.icon(
                onPressed: state.isLoadingMore
                    ? null
                    : () => ref.read(adminBookingProvider.notifier).loadMore(),
                icon: state.isLoadingMore
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.expand_more_rounded, size: 18),
                label: Text(
                  state.isLoadingMore
                      ? (isAr ? 'جارٍ التحميل...' : 'Loading...')
                      : (isAr ? 'تحميل المزيد' : 'Load More'),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildEmptyState({
    required bool isDark,
    required bool isAr,
    required bool isAllTab,
    required bool isFilteredEmpty,
  }) {
    final title = isFilteredEmpty
        ? (isAr
              ? 'لا توجد مواعيد مطابقة للفلاتر'
              : 'No appointments match the active filters')
        : isAllTab
        ? (isAr ? 'لا توجد مواعيد مسجلة حالياً' : 'No appointments recorded yet')
        : (isAr
              ? 'لا توجد مواعيد في هذا القسم'
              : 'No appointments in this category');

    final subtitle = isFilteredEmpty
        ? (isAr
              ? 'جرّب تعديل معايير البحث أو إعادة ضبط الفلاتر لعرض جميع المواعيد.'
              : 'Try adjusting your search or reset filters to view all appointments.')
        : (isAr
              ? 'ستظهر المواعيد الجديدة هنا فور إنشائها من التطبيق.'
              : 'New appointments will appear here as soon as clients book.');

    return Center(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 440),
        padding: const EdgeInsets.all(28),
        decoration: AdminBento.cardDecoration(isDark),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isFilteredEmpty
                  ? Icons.filter_list_off_rounded
                  : Icons.calendar_today_outlined,
              size: 52,
              color: isDark ? AppColors.adminTextSecondary : AppColors.textMuted,
            ),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: isDark ? Colors.white : AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.5,
                color: isDark
                    ? AppColors.adminTextSecondary
                    : AppColors.textMuted,
              ),
            ),
            if (isFilteredEmpty) ...[
              const SizedBox(height: 18),
              ElevatedButton.icon(
                onPressed: _resetFilters,
                icon: const Icon(Icons.restart_alt_rounded, size: 18),
                label: Text(isAr ? 'إعادة ضبط الفلاتر' : 'Reset Filters'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildTableView(
    List<TherapistBooking> bookings,
    bool isDark,
    bool isAr,
  ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final tableMinWidth = constraints.maxWidth < 700
            ? 700.0
            : constraints.maxWidth;
        return Container(
          decoration: AdminBento.cardDecoration(isDark),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              // Table Header
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SizedBox(
                  width: tableMinWidth,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: AdminBento.surfaceMuted(isDark),
                    ),
                    child: Row(
                      children: [
                        _TableHeader(
                          isAr ? 'العميل' : 'Client',
                          flex: 2,
                          isDark: isDark,
                          isAr: isAr,
                        ),
                        _TableHeader(
                          isAr ? 'النوع' : 'Type',
                          flex: 1,
                          isDark: isDark,
                          isAr: isAr,
                        ),
                        _TableHeader(
                          isAr ? 'التاريخ والوقت' : 'Date & Time',
                          flex: 2,
                          isDark: isDark,
                          isAr: isAr,
                        ),
                        _TableHeader(
                          isAr ? 'الحالة' : 'Status',
                          flex: 1,
                          isDark: isDark,
                          isAr: isAr,
                        ),
                        _TableHeader(
                          isAr ? 'الإجراءات' : 'Actions',
                          flex: 1,
                          isDark: isDark,
                          isAr: isAr,
                          centered: true,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Divider(
                height: 1,
                color: AdminBento.border(isDark),
              ),

              // Table Body
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(
                    width: tableMinWidth,
                    child: ListView.separated(
                      itemCount: bookings.length,
                      separatorBuilder: (_, __) => Divider(
                        height: 1,
                        color: AdminBento.border(isDark),
                      ),
                      itemBuilder: (context, index) {
                        final booking = bookings[index];
                        return _BookingRow(
                          booking: booking,
                          isDark: isDark,
                          isAr: isAr,
                          onTap: () => _showBookingDetails(booking),
                          onCancel:
                              booking.status == BookingStatus.pending ||
                                  booking.status == BookingStatus.confirmed
                              ? () => _handleCancelBooking(booking)
                              : null,
                        );
                      },
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCardView(
    List<TherapistBooking> bookings,
    bool isDark,
    bool isAr,
  ) {
    return ListView.builder(
      padding: const EdgeInsets.only(top: 8),
      itemCount: bookings.length,
      itemBuilder: (context, index) {
        final booking = bookings[index];
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: _BookingCard(
            booking: booking,
            isDark: isDark,
            isAr: isAr,
            onTap: () => _showBookingDetails(booking),
            onCancel:
                booking.status == BookingStatus.pending ||
                    booking.status == BookingStatus.confirmed
                ? () => _handleCancelBooking(booking)
                : null,
          ),
        );
      },
    );
  }

  // New booking feature removed - button is disabled with tooltip

  void _showBookingDetails(TherapistBooking booking) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) =>
          BookingDetailSheet(booking: booking, isDark: isDark),
    );
  }

  void _handleCancelBooking(TherapistBooking booking) async {
    final isAr = ref.read(languageProvider).language == AppLanguage.arabic;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(isAr ? 'إلغاء الموعد' : 'Cancel Appointment'),
        content: Text(
          isAr
              ? 'هل أنت متأكد من إلغاء موعد ${booking.clientName}؟'
              : 'Are you sure you want to cancel the appointment with ${booking.clientName}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(isAr ? 'تراجع' : 'No'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.statusDanger,
              foregroundColor: Colors.white,
            ),
            child: Text(isAr ? 'نعم، إلغاء' : 'Yes, Cancel'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await ref
          .read(adminBookingProvider.notifier)
          .cancelBooking(booking.id, isAr ? 'ملغى بواسطة الإدارة' : 'Cancelled by admin');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(isAr ? 'تم إلغاء الموعد' : 'Appointment cancelled'),
            backgroundColor: AppColors.statusDanger,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }
}

// Table Header Widget
class _TableHeader extends StatelessWidget {
  final String label;
  final int flex;
  final bool isDark;
  final bool isAr;
  final bool centered;

  const _TableHeader(
    this.label, {
    required this.flex,
    required this.isDark,
    required this.isAr,
    this.centered = false,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      flex: flex,
      child: Text(
        label,
        textAlign: centered ? TextAlign.center : TextAlign.start,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: isDark
              ? AppColors.adminTextSecondary
              : AppColors.textSecondary,
          letterSpacing: isAr ? 0 : 0.5,
        ),
      ),
    );
  }
}

// Booking Row Widget
class _BookingRow extends StatelessWidget {
  final TherapistBooking booking;
  final bool isDark;
  final bool isAr;
  final VoidCallback onTap;
  final VoidCallback? onCancel;

  const _BookingRow({
    required this.booking,
    required this.isDark,
    required this.isAr,
    required this.onTap,
    this.onCancel,
  });

  String _sessionTypeLabel() {
    switch (booking.sessionType) {
      case SessionType.chat:
        return isAr ? 'محادثة' : 'CHAT';
      case SessionType.audio:
        return isAr ? 'مكالمة صوتية' : 'AUDIO';
      case SessionType.inPerson:
        return isAr ? 'حضوري' : 'IN PERSON';
    }
  }

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('yyyy-MM-dd');
    final timeFormat = DateFormat('HH:mm');

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        hoverColor: AppColors.primary.withValues(alpha: 0.05),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          child: Row(
            children: [
              // Client Info
              Expanded(
                flex: 2,
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: _getSessionTypeColor().withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        _getSessionTypeIcon(),
                        size: 18,
                        color: _getSessionTypeColor(),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        booking.clientName,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: isDark ? Colors.white : AppColors.textPrimary,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),

              // Type
              Expanded(
                flex: 1,
                child: Text(
                  _sessionTypeLabel(),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: _getSessionTypeColor(),
                  ),
                ),
              ),

              // Date & Time
              Expanded(
                flex: 2,
                child: Row(
                  children: [
                    Icon(
                      Icons.calendar_today_rounded,
                      size: 14,
                      color: isDark
                          ? AppColors.adminTextSecondary
                          : AppColors.textSecondary,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(
                          dateFormat.format(booking.scheduledTime),
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: 13,
                            color: isDark
                                ? AppColors.adminTextPrimary
                                : AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Icon(
                      Icons.access_time_rounded,
                      size: 14,
                      color: isDark
                          ? AppColors.adminTextSecondary
                          : AppColors.textSecondary,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(
                          timeFormat.format(booking.scheduledTime),
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: isDark
                                ? Colors.white
                                : AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Status
              Expanded(
                flex: 1,
                child: _StatusBadge(
                  status: booking.status,
                  isPastConfirmed:
                      booking.status == BookingStatus.confirmed &&
                      booking.isPast,
                  isAr: isAr,
                ),
              ),

              // Actions
              Expanded(
                flex: 1,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      icon: Icon(
                        Icons.visibility_outlined,
                        size: 18,
                        color: isDark
                            ? AppColors.adminTextSecondary
                            : AppColors.textSecondary,
                      ),
                      onPressed: onTap,
                      tooltip: isAr ? 'عرض التفاصيل' : 'View Details',
                    ),
                    if (onCancel != null)
                      IconButton(
                        icon: const Icon(
                          Icons.cancel_outlined,
                          size: 18,
                          color: AppColors.statusDanger,
                        ),
                        onPressed: onCancel,
                        tooltip: isAr ? 'إلغاء' : 'Cancel',
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  IconData _getSessionTypeIcon() {
    switch (booking.sessionType) {
      case SessionType.chat:
        return Icons.chat_bubble_outline_rounded;
      case SessionType.audio:
        return Icons.phone_rounded;
      case SessionType.inPerson:
        return Icons.person_outline_rounded;
    }
  }

  Color _getSessionTypeColor() {
    switch (booking.sessionType) {
      case SessionType.chat:
        return AppColors.primary;
      case SessionType.audio:
        return Colors.orange;
      case SessionType.inPerson:
        return AppColors.statusSuccess;
    }
  }
}

// Booking Card Widget
class _BookingCard extends StatelessWidget {
  final TherapistBooking booking;
  final bool isDark;
  final bool isAr;
  final VoidCallback onTap;
  final VoidCallback? onCancel;

  const _BookingCard({
    required this.booking,
    required this.isDark,
    required this.isAr,
    required this.onTap,
    this.onCancel,
  });

  String _sessionTypeLabel() {
    switch (booking.sessionType) {
      case SessionType.chat:
        return isAr ? 'محادثة' : 'CHAT';
      case SessionType.audio:
        return isAr ? 'مكالمة صوتية' : 'AUDIO';
      case SessionType.inPerson:
        return isAr ? 'حضوري' : 'IN PERSON';
    }
  }

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('yyyy-MM-dd');
    final timeFormat = DateFormat('HH:mm');

    return Container(
      decoration: AdminBento.cardDecoration(isDark),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(AdminBento.cardRadius),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AdminBento.cardRadius),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header Row
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: _getSessionTypeColor().withValues(
                              alpha: 0.1,
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(
                            _getSessionTypeIcon(),
                            size: 20,
                            color: _getSessionTypeColor(),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                booking.clientName,
                                overflow: TextOverflow.ellipsis,
                                maxLines: 1,
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: isDark
                                      ? Colors.white
                                      : AppColors.textPrimary,
                                ),
                              ),
                              Text(
                                _sessionTypeLabel(),
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: _getSessionTypeColor(),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  _StatusBadge(
                    status: booking.status,
                    isPastConfirmed:
                        booking.status == BookingStatus.confirmed &&
                        booking.isPast,
                    isAr: isAr,
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Date & Time
              Row(
                children: [
                  Icon(
                    Icons.calendar_today_rounded,
                    size: 14,
                    color: isDark
                        ? AppColors.adminTextSecondary
                        : AppColors.textSecondary,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    dateFormat.format(booking.scheduledTime),
                    style: TextStyle(
                      fontSize: 13,
                      color: isDark
                          ? AppColors.adminTextPrimary
                          : AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Icon(
                    Icons.access_time_rounded,
                    size: 14,
                    color: isDark
                        ? AppColors.adminTextSecondary
                        : AppColors.textSecondary,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    timeFormat.format(booking.scheduledTime),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: isDark ? Colors.white : AppColors.textPrimary,
                    ),
                  ),
                ],
              ),

              // Notes or Cancellation Reason
              if (booking.notes != null || booking.cancellationReason != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isDark
                          ? AppColors.adminSurface.withValues(alpha: 0.5)
                          : AppColors.background,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (booking.notes != null)
                          Text(
                            'Notes: ${booking.notes}',
                            style: TextStyle(
                              fontSize: 12,
                              color: isDark
                                  ? AppColors.adminTextSecondary
                                  : AppColors.textSecondary,
                            ),
                          ),
                        if (booking.cancellationReason != null) ...[
                          if (booking.notes != null) const SizedBox(height: 4),
                          Row(
                            children: [
                              const Icon(
                                Icons.error_outline,
                                size: 14,
                                color: AppColors.statusDanger,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Cancellation: ${booking.cancellationReason}',
                                  style: const TextStyle(
                                    color: AppColors.statusDanger,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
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

              // Actions
              if (onCancel != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      OutlinedButton.icon(
                        onPressed: onCancel,
                        icon: const Icon(Icons.cancel_outlined, size: 16),
                        label: const Text('Cancel'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.statusDanger,
                          side: const BorderSide(color: AppColors.statusDanger),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
            ),
          ),
        ),
      ),
    );
  }

  IconData _getSessionTypeIcon() {
    switch (booking.sessionType) {
      case SessionType.chat:
        return Icons.chat_bubble_outline_rounded;
      case SessionType.audio:
        return Icons.phone_rounded;
      case SessionType.inPerson:
        return Icons.person_outline_rounded;
    }
  }

  Color _getSessionTypeColor() {
    switch (booking.sessionType) {
      case SessionType.chat:
        return AppColors.primary;
      case SessionType.audio:
        return Colors.orange;
      case SessionType.inPerson:
        return AppColors.statusSuccess;
    }
  }
}

// Status Badge Widget
class _StatusBadge extends StatelessWidget {
  final BookingStatus status;
  final bool isPastConfirmed;
  final bool isAr;

  const _StatusBadge({
    required this.status,
    this.isPastConfirmed = false,
    this.isAr = true,
  });

  String _label() {
    switch (status) {
      case BookingStatus.awaitingPayment:
        return isAr ? 'بانتظار الدفع' : 'AWAITING PAYMENT';
      case BookingStatus.confirmed:
        if (isPastConfirmed) {
          return isAr ? 'مؤكد (منقضٍ)' : 'CONFIRMED (PAST)';
        }
        return isAr ? 'مؤكد' : 'CONFIRMED';
      case BookingStatus.pending:
        return isAr ? 'قيد الانتظار' : 'PENDING';
      case BookingStatus.completed:
        return isAr ? 'مكتمل' : 'COMPLETED';
      case BookingStatus.cancelled:
        return isAr ? 'ملغي' : 'CANCELLED';
      case BookingStatus.rejected:
        return isAr ? 'مرفوض' : 'REJECTED';
      case BookingStatus.noShow:
        return isAr ? 'لم يحضر' : 'NO-SHOW';
    }
  }

  @override
  Widget build(BuildContext context) {
    Color color;
    switch (status) {
      case BookingStatus.awaitingPayment:
        color = AppColors.statusWarning;
        break;
      case BookingStatus.confirmed:
        color = isPastConfirmed ? AppColors.statusInfo : AppColors.statusSuccess;
        break;
      case BookingStatus.pending:
        color = AppColors.statusWarning;
        break;
      case BookingStatus.completed:
        color = AppColors.statusInfo;
        break;
      case BookingStatus.cancelled:
      case BookingStatus.rejected:
      case BookingStatus.noShow:
        color = AppColors.statusDanger;
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        _label(),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

// Helper Widgets
class _StatDot extends StatelessWidget {
  final String label;
  final Color color;

  const _StatDot({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 8),
          width: 4,
          height: 4,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        Text(label, style: TextStyle(fontSize: 14, color: color)),
      ],
    );
  }
}

class _ViewToggleButton extends StatelessWidget {
  final IconData icon;
  final bool isActive;
  final bool isDark;
  final VoidCallback onTap;

  const _ViewToggleButton({
    required this.icon,
    required this.isActive,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppTheme.radiusMd),
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: isActive
              ? AppColors.primary.withValues(alpha: 0.1)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(AppTheme.radiusMd - 2),
        ),
        child: Icon(
          icon,
          size: 18,
          color: isActive
              ? AppColors.primary
              : (isDark
                    ? AppColors.adminTextSecondary
                    : AppColors.textSecondary),
        ),
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isDark;
  final bool isPrimary;
  final VoidCallback? onPressed;
  final bool isDisabled;

  const _ActionButton({
    required this.icon,
    required this.label,
    required this.isDark,
    this.isPrimary = false,
    this.onPressed,
    this.isDisabled = false,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isPrimary
          ? AppColors.primary
          : (isDark
                ? AppColors.adminGlass.withValues(alpha: 0.5)
                : Colors.white),
      borderRadius: BorderRadius.circular(AppTheme.radiusMd),
      child: InkWell(
        onTap: isDisabled ? null : onPressed,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        child: Opacity(
          opacity: isDisabled ? 0.5 : 1.0,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppTheme.radiusMd),
              border: isPrimary
                  ? null
                  : Border.all(
                      color: isDark ? AppColors.adminBorder : AppColors.border,
                    ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: 16,
                  color: isPrimary
                      ? Colors.white
                      : (isDark
                            ? AppColors.adminTextSecondary
                            : AppColors.textSecondary),
                ),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: isPrimary
                        ? Colors.white
                        : (isDark
                              ? AppColors.adminTextPrimary
                              : AppColors.textPrimary),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TabWithBadge extends StatelessWidget {
  final String label;
  final int count;
  final Color color;

  const _TabWithBadge({
    required this.label,
    required this.count,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Tab(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label),
          if (count > 0) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '$count',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _FilterDropdown extends StatelessWidget {
  final String label;
  final String? value;
  final bool isDark;
  final List<DropdownMenuItem<String?>> items;
  final Function(String?) onChanged;

  const _FilterDropdown({
    required this.label,
    required this.value,
    required this.isDark,
    required this.items,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: isDark
            ? AppColors.adminGlass.withValues(alpha: 0.3)
            : Colors.white,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        border: Border.all(
          color: isDark ? AppColors.adminBorder : AppColors.border,
        ),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String?>(
          value: value,
          hint: Text(
            label,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontSize: 13,
              color: isDark
                  ? AppColors.adminTextSecondary
                  : AppColors.textMuted,
            ),
          ),
          icon: Icon(
            Icons.keyboard_arrow_down_rounded,
            color: isDark ? AppColors.adminTextSecondary : AppColors.textMuted,
          ),
          dropdownColor: isDark ? AppColors.adminSurface : Colors.white,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            fontSize: 13,
            color: isDark ? Colors.white : AppColors.textPrimary,
          ),
          items: items,
          onChanged: onChanged,
        ),
      ),
    );
  }
}

class _DateRangeButton extends StatelessWidget {
  final bool isDark;
  final DateTime? startDate;
  final DateTime? endDate;
  final Function(DateTime?, DateTime?) onDateRangeSelected;
  final VoidCallback onClear;

  const _DateRangeButton({
    required this.isDark,
    this.startDate,
    this.endDate,
    required this.onDateRangeSelected,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final hasDateRange = startDate != null || endDate != null;
    final dateFormat = DateFormat('MMM dd');
    final isRtl = Directionality.of(context) == TextDirection.rtl;

    return Material(
      color: isDark
          ? AppColors.adminGlass.withValues(alpha: 0.3)
          : Colors.white,
      borderRadius: BorderRadius.circular(AppTheme.radiusMd),
      child: InkWell(
        onTap: () => _showDateRangePicker(context),
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        child: Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppTheme.radiusMd),
            border: Border.all(
              color: isDark ? AppColors.adminBorder : AppColors.border,
            ),
          ),
          child: Row(
            children: [
              Icon(
                Icons.date_range_rounded,
                size: 18,
                color: hasDateRange
                    ? AppColors.primary
                    : (isDark
                          ? AppColors.adminTextSecondary
                          : AppColors.textMuted),
              ),
              const SizedBox(width: 8),
              Text(
                hasDateRange
                    ? '${startDate != null ? dateFormat.format(startDate!) : (isRtl ? 'البداية' : 'Start')} - ${endDate != null ? dateFormat.format(endDate!) : (isRtl ? 'النهاية' : 'End')}'
                    : (isRtl ? 'نطاق التاريخ' : 'Date Range'),
                style: TextStyle(
                  fontSize: 13,
                  color: hasDateRange
                      ? (isDark ? Colors.white : AppColors.textPrimary)
                      : (isDark
                            ? AppColors.adminTextSecondary
                            : AppColors.textMuted),
                ),
              ),
              if (hasDateRange) ...[
                const SizedBox(width: 4),
                GestureDetector(
                  onTap: onClear,
                  child: Icon(
                    Icons.close_rounded,
                    size: 16,
                    color: isDark
                        ? AppColors.adminTextSecondary
                        : AppColors.textMuted,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showDateRangePicker(BuildContext context) async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
      initialDateRange: startDate != null && endDate != null
          ? DateTimeRange(start: startDate!, end: endDate!)
          : null,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: AppColors.primary,
              onPrimary: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      onDateRangeSelected(picked.start, picked.end);
    }
  }
}
