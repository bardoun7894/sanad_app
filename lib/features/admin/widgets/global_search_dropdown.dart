import 'dart:async';
import 'package:flutter/material.dart';
import '../../../core/l10n/language_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../services/admin_global_search_service.dart';

class SearchResultsDropdown extends StatelessWidget {
  final List<SearchResult> results;
  final bool isSearching;
  final bool isDark;
  final bool isAr;
  final S s;
  final ValueChanged<SearchResult> onResultTap;

  const SearchResultsDropdown({
    super.key,
    required this.results,
    required this.isSearching,
    required this.isDark,
    this.isAr = true,
    required this.s,
    required this.onResultTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxHeight: 460),
      decoration: BoxDecoration(
        color: isDark ? AppColors.adminSurface : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? AppColors.adminBorder : const Color(0xFFE6ECF1),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.14),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: isSearching && results.isEmpty
          ? const Padding(
              padding: EdgeInsets.all(24),
              child: Center(
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            )
          : results.isEmpty
          ? Padding(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: Text(
                  s.noResultsFound,
                  style: TextStyle(
                    color: isDark
                        ? AppColors.adminTextSecondary
                        : AppColors.textSecondary,
                  ),
                ),
              ),
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isSearching)
                  const LinearProgressIndicator(minHeight: 2),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    itemCount: results.length,
                    separatorBuilder: (_, __) => Divider(
                      height: 1,
                      indent: 56,
                      color: isDark
                          ? AppColors.adminBorder
                          : const Color(0xFFE6ECF1),
                    ),
                    itemBuilder: (context, index) {
                      final result = results[index];
                      return _SearchResultItem(
                        result: result,
                        isDark: isDark,
                        isAr: isAr,
                        s: s,
                        onTap: () => onResultTap(result),
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }
}

class _SearchResultItem extends StatelessWidget {
  final SearchResult result;
  final bool isDark;
  final bool isAr;
  final S s;
  final VoidCallback onTap;

  const _SearchResultItem({
    required this.result,
    required this.isDark,
    required this.isAr,
    required this.s,
    required this.onTap,
  });

  IconData get _icon {
    switch (result.type) {
      case SearchResultType.patient:
        return Icons.person_rounded;
      case SearchResultType.clinician:
        return Icons.medical_services_rounded;
      case SearchResultType.appointment:
        return Icons.calendar_today_rounded;
      case SearchResultType.content:
        return Icons.article_rounded;
      case SearchResultType.quote:
        return Icons.format_quote_rounded;
      case SearchResultType.officialPost:
        return Icons.verified_rounded;
      case SearchResultType.chat:
        return Icons.support_agent_rounded;
      case SearchResultType.page:
        return Icons.dashboard_customize_rounded;
    }
  }

  Color get _iconColor {
    switch (result.type) {
      case SearchResultType.patient:
        return AppColors.primary;
      case SearchResultType.clinician:
        return AppColors.success;
      case SearchResultType.appointment:
        return AppColors.warning;
      case SearchResultType.content:
        return const Color(0xFF0EA5E9);
      case SearchResultType.quote:
        return const Color(0xFF8B5CF6);
      case SearchResultType.officialPost:
        return const Color(0xFF14B8A6);
      case SearchResultType.chat:
        return const Color(0xFFF97316);
      case SearchResultType.page:
        return const Color(0xFF64748B);
    }
  }

  String get _typeLabel {
    switch (result.type) {
      case SearchResultType.patient:
        return isAr ? 'مستخدم' : s.labelPatient;
      case SearchResultType.clinician:
        return isAr ? 'أخصائي' : s.labelClinician;
      case SearchResultType.appointment:
        return isAr ? 'حجز' : s.labelAppointment;
      case SearchResultType.content:
        return isAr ? 'محتوى' : 'Content';
      case SearchResultType.quote:
        return isAr ? 'اقتباس' : 'Quote';
      case SearchResultType.officialPost:
        return isAr ? 'منشور رسمي' : 'Official Post';
      case SearchResultType.chat:
        return isAr ? 'محادثة دعم' : 'Support Chat';
      case SearchResultType.page:
        return isAr ? 'صفحة' : 'Page';
    }
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: _iconColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(_icon, size: 18, color: _iconColor),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    result.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: isDark
                          ? AppColors.adminTextPrimary
                          : AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    result.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: isDark
                          ? AppColors.adminTextSecondary
                          : AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: _iconColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                _typeLabel,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: _iconColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Full-screen bottom sheet search for mobile & compact header viewports.
class MobileSearchSheet extends StatefulWidget {
  final bool isDark;
  final bool isAr;
  final S s;
  final ValueChanged<SearchResult> onResultTap;

  const MobileSearchSheet({
    super.key,
    required this.isDark,
    this.isAr = true,
    required this.s,
    required this.onResultTap,
  });

  @override
  State<MobileSearchSheet> createState() => _MobileSearchSheetState();
}

class _MobileSearchSheetState extends State<MobileSearchSheet> {
  final _controller = TextEditingController();
  final _focus = FocusNode();
  Timer? _debounce;
  int _seq = 0;
  List<SearchResult> _results = [];
  bool _isSearching = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _onSearchChanged(String query) {
    _debounce?.cancel();
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      _seq++;
      setState(() {
        _results = [];
        _isSearching = false;
      });
      return;
    }

    final quickPages =
        AdminGlobalSearchService.searchPages(trimmed, isAr: widget.isAr);
    setState(() {
      _results = quickPages;
      _isSearching = true;
    });

    final seq = ++_seq;
    _debounce = Timer(const Duration(milliseconds: 260), () async {
      final results = await AdminGlobalSearchService.searchAll(
        query: trimmed,
        isAr: widget.isAr,
      );
      if (!mounted || seq != _seq) return;
      setState(() {
        _results = results;
        _isSearching = false;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final hint = widget.isAr
        ? 'ابحث في المستخدمين، الأخصائيين، الحجوزات، المحتوى والصفحات...'
        : 'Search users, therapists, bookings, content & pages...';

    return Container(
      height: MediaQuery.of(context).size.height * 0.85,
      padding: EdgeInsets.only(bottom: bottomInset),
      decoration: BoxDecoration(
        color: widget.isDark ? AppColors.adminSurface : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        children: [
          Center(
            child: Container(
              margin: const EdgeInsets.only(top: 12, bottom: 8),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: widget.isDark
                    ? Colors.white.withValues(alpha: 0.2)
                    : Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Container(
              height: 48,
              decoration: BoxDecoration(
                color: widget.isDark
                    ? AppColors.adminGlass.withValues(alpha: 0.5)
                    : const Color(0xFFF4F7FA),
                borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                border: Border.all(
                  color: widget.isDark
                      ? AppColors.adminBorder
                      : const Color(0xFFE2E8F0),
                ),
              ),
              child: TextField(
                controller: _controller,
                focusNode: _focus,
                onChanged: _onSearchChanged,
                style: TextStyle(
                  fontSize: 15,
                  color: widget.isDark
                      ? AppColors.adminTextPrimary
                      : AppColors.textPrimary,
                ),
                decoration: InputDecoration(
                  hintText: hint,
                  hintStyle: TextStyle(
                    fontSize: 14,
                    color: widget.isDark
                        ? AppColors.adminTextSecondary
                        : AppColors.textSecondary,
                  ),
                  prefixIcon: Icon(
                    Icons.search_rounded,
                    size: 20,
                    color: widget.isDark
                        ? AppColors.adminTextSecondary
                        : AppColors.textSecondary,
                  ),
                  suffixIcon: _controller.text.isNotEmpty
                      ? IconButton(
                          icon: Icon(
                            Icons.close_rounded,
                            size: 20,
                            color: widget.isDark
                                ? AppColors.adminTextSecondary
                                : AppColors.textSecondary,
                          ),
                          onPressed: () {
                            _controller.clear();
                            setState(() => _results = []);
                          },
                        )
                      : null,
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                ),
              ),
            ),
          ),
          if (_isSearching) const LinearProgressIndicator(minHeight: 2),
          Divider(
            height: 1,
            color: widget.isDark ? AppColors.adminBorder : const Color(0xFFE6ECF1),
          ),
          Expanded(
            child: _isSearching && _results.isEmpty
                ? const Center(
                    child: SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : _results.isEmpty
                ? Center(
                    child: Text(
                      _controller.text.trim().isEmpty
                          ? hint
                          : widget.s.noResultsFound,
                      style: TextStyle(
                        color: widget.isDark
                            ? AppColors.adminTextSecondary
                            : AppColors.textSecondary,
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    itemCount: _results.length,
                    separatorBuilder: (_, __) => Divider(
                      height: 1,
                      indent: 56,
                      color: widget.isDark
                          ? AppColors.adminBorder
                          : const Color(0xFFE6ECF1),
                    ),
                    itemBuilder: (context, index) {
                      final result = _results[index];
                      return _SearchResultItem(
                        result: result,
                        isDark: widget.isDark,
                        isAr: widget.isAr,
                        s: widget.s,
                        onTap: () => widget.onResultTap(result),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
