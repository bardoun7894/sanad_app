import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/l10n/language_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/responsive.dart';
import '../services/admin_global_search_service.dart';
import 'admin_bento_ui.dart';
import 'global_search_dropdown.dart';

export '../services/admin_global_search_service.dart'
    show SearchResult, SearchResultType;

class GlobalSearchBar extends ConsumerStatefulWidget {
  final double width;
  final bool forceCompact;

  const GlobalSearchBar({
    super.key,
    this.width = 260,
    this.forceCompact = false,
  });

  @override
  ConsumerState<GlobalSearchBar> createState() => _GlobalSearchBarState();
}

class _GlobalSearchBarState extends ConsumerState<GlobalSearchBar> {
  final _searchController = TextEditingController();
  final _focusNode = FocusNode();
  final _layerLink = LayerLink();
  OverlayEntry? _overlayEntry;
  Timer? _debounce;
  int _searchSeq = 0;
  List<SearchResult> _results = [];
  bool _isSearching = false;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_onFocusChange);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _focusNode.removeListener(_onFocusChange);
    _focusNode.dispose();
    _removeOverlay();
    super.dispose();
  }

  void _onFocusChange() {
    if (mounted) setState(() {});
    if (_focusNode.hasFocus && _searchController.text.trim().isNotEmpty) {
      _showOverlay();
    } else if (!_focusNode.hasFocus) {
      Future.delayed(const Duration(milliseconds: 200), () {
        if (mounted && !_focusNode.hasFocus) {
          _removeOverlay();
        }
      });
    }
  }

  void _showOverlay() {
    _removeOverlay();
    if (!mounted) return;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final s = S(ref.read(languageProvider).language);
    final isAr = ref.read(languageProvider).language == AppLanguage.arabic;

    _overlayEntry = OverlayEntry(
      builder: (context) => Positioned(
        width: 460,
        child: CompositedTransformFollower(
          link: _layerLink,
          targetAnchor: isRtl ? Alignment.bottomRight : Alignment.bottomLeft,
          followerAnchor: isRtl ? Alignment.topRight : Alignment.topLeft,
          offset: const Offset(0, 8),
          showWhenUnlinked: false,
          child: Material(
            color: Colors.transparent,
            child: SearchResultsDropdown(
              results: _results,
              isSearching: _isSearching,
              isDark: isDark,
              isAr: isAr,
              s: s,
              onResultTap: (result) {
                if (result.extra != null) {
                  context.go(result.route, extra: result.extra);
                } else {
                  context.go(result.route);
                }
                _removeOverlay();
                _searchController.clear();
                _focusNode.unfocus();
              },
            ),
          ),
        ),
      ),
    );

    Overlay.of(context).insert(_overlayEntry!);
  }

  void _removeOverlay() {
    _overlayEntry?.remove();
    _overlayEntry = null;
  }

  void _onSearchChanged(String query) {
    _debounce?.cancel();
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      _searchSeq++;
      setState(() {
        _results = [];
        _isSearching = false;
      });
      _removeOverlay();
      return;
    }

    final isAr = ref.read(languageProvider).language == AppLanguage.arabic;
    // Show instant page matches immediately while Firestore results load.
    final quickPages = AdminGlobalSearchService.searchPages(trimmed, isAr: isAr);
    setState(() {
      _results = quickPages;
      _isSearching = true;
    });
    _showOverlay();

    final seq = ++_searchSeq;
    _debounce = Timer(const Duration(milliseconds: 260), () async {
      final searchResults = await AdminGlobalSearchService.searchAll(
        query: trimmed,
        isAr: isAr,
      );
      if (!mounted || seq != _searchSeq) return;
      setState(() {
        _results = searchResults;
        _isSearching = false;
      });
      _showOverlay();
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isMobile = AdminResponsive.isMobile(context);

    final isAr = ref.watch(languageProvider).language == AppLanguage.arabic;
    final searchHint = isAr
        ? 'ابحث في المستخدمين، الأخصائيين، المحتوى، الصفحات...'
        : 'Search users, therapists, content, pages...';

    if (isMobile || widget.forceCompact) {
      return AdminHeaderIconButton(
        icon: Icons.search_rounded,
        tooltip: searchHint,
        onTap: () => _openMobileSearch(context),
      );
    }

    final hasFocus = _focusNode.hasFocus;

    return CompositedTransformTarget(
      link: _layerLink,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        width: widget.width,
        height: AdminBento.controlHeight,
        decoration: BoxDecoration(
          color: hasFocus
              ? AdminBento.surface(isDark)
              : AdminBento.surfaceMuted(isDark),
          borderRadius: BorderRadius.circular(AdminBento.controlRadius),
          border: Border.all(
            color: hasFocus
                ? AppColors.primary.withValues(alpha: 0.6)
                : AdminBento.borderStrong(isDark),
            width: hasFocus ? 1.3 : 1,
          ),
        ),
        child: TextField(
          controller: _searchController,
          focusNode: _focusNode,
          onChanged: _onSearchChanged,
          style: TextStyle(
            fontSize: 13,
            color: AdminBento.textPrimary(isDark),
          ),
          decoration: InputDecoration(
            filled: false,
            isDense: true,
            hintText: searchHint,
            hintStyle: TextStyle(
              fontSize: 12.5,
              color: AdminBento.textSecondary(isDark),
            ),
            prefixIcon: Icon(
              Icons.search_rounded,
              size: 18,
              color: hasFocus
                  ? AppColors.primary
                  : AdminBento.textSecondary(isDark),
            ),
            prefixIconConstraints: const BoxConstraints(
              minWidth: 36,
              minHeight: 36,
            ),
            suffixIcon: _searchController.text.isNotEmpty
                ? IconButton(
                    icon: Icon(
                      Icons.close_rounded,
                      size: 16,
                      color: AdminBento.textSecondary(isDark),
                    ),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 32,
                      minHeight: 32,
                    ),
                    onPressed: () {
                      _debounce?.cancel();
                      _searchSeq++;
                      _searchController.clear();
                      _removeOverlay();
                      setState(() {
                        _results = [];
                        _isSearching = false;
                      });
                    },
                  )
                : null,
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 8,
              vertical: 9,
            ),
          ),
        ),
      ),
    );
  }

  void _openMobileSearch(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final lang = ref.read(languageProvider).language;
    final s = S(lang);
    final isAr = lang == AppLanguage.arabic;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => MobileSearchSheet(
        isDark: isDark,
        isAr: isAr,
        s: s,
        onResultTap: (result) {
          Navigator.pop(sheetContext);
          if (result.extra != null) {
            context.go(result.route, extra: result.extra);
          } else {
            context.go(result.route);
          }
        },
      ),
    );
  }
}
