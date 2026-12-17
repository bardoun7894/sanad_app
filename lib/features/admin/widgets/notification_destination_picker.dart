import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/link_text_parser.dart';
import '../../../routes/app_routes.dart';

/// How tapping an admin-sent notification routes the user.
enum NotificationLinkMode {
  /// Open the default notifications screen.
  none,

  /// Navigate directly to a specific article, exercise, test, podcast, or video.
  specificContent,

  /// Navigate directly to an in-app GoRouter destination (`action_route`).
  inApp,

  /// Launch an external http/https URL (`link_url`, e.g. a YouTube video).
  externalUrl,
}

/// Supported content categories for specific-item deep links.
enum NotificationContentCategory {
  article,
  exercise,
  psychTest,
  podcast,
  video,
}

extension NotificationContentCategoryX on NotificationContentCategory {
  String get labelAr {
    switch (this) {
      case NotificationContentCategory.article:
        return 'مقال';
      case NotificationContentCategory.exercise:
        return 'تمرين';
      case NotificationContentCategory.psychTest:
        return 'اختبار نفسي';
      case NotificationContentCategory.podcast:
        return 'بودكاست';
      case NotificationContentCategory.video:
        return 'فيديو';
    }
  }

  String get labelEn {
    switch (this) {
      case NotificationContentCategory.article:
        return 'Article';
      case NotificationContentCategory.exercise:
        return 'Exercise';
      case NotificationContentCategory.psychTest:
        return 'Psych Test';
      case NotificationContentCategory.podcast:
        return 'Podcast';
      case NotificationContentCategory.video:
        return 'Video';
    }
  }

  IconData get icon {
    switch (this) {
      case NotificationContentCategory.article:
        return Icons.article_rounded;
      case NotificationContentCategory.exercise:
        return Icons.self_improvement_rounded;
      case NotificationContentCategory.psychTest:
        return Icons.quiz_rounded;
      case NotificationContentCategory.podcast:
        return Icons.podcasts_rounded;
      case NotificationContentCategory.video:
        return Icons.play_circle_rounded;
    }
  }
}

/// A single concrete article, exercise, psychological test, podcast, or video
/// that an admin can select by name as a notification tap destination.
class NotificationContentOption {
  final String id;
  final String titleAr;
  final String titleEn;
  final NotificationContentCategory category;

  const NotificationContentOption({
    required this.id,
    required this.titleAr,
    this.titleEn = '',
    required this.category,
  });

  String get route => category == NotificationContentCategory.psychTest
      ? AppRoutes.psychTestItemPath(id)
      : AppRoutes.contentItemPath(id);

  String get primaryTitle => titleAr.trim().isNotEmpty
      ? titleAr.trim()
      : (titleEn.trim().isNotEmpty ? titleEn.trim() : id);

  String get displayLabel => '${category.labelAr}: $primaryTitle';

  bool matchesQuery(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return titleAr.toLowerCase().contains(q) ||
        titleEn.toLowerCase().contains(q) ||
        category.labelAr.toLowerCase().contains(q) ||
        category.labelEn.toLowerCase().contains(q) ||
        id.toLowerCase().contains(q);
  }
}

/// Curated in-app destinations already registered in `user_router.dart`.
class NotificationDestinationOption {
  final String route;
  final String labelAr;
  final String labelEn;
  final IconData icon;

  const NotificationDestinationOption({
    required this.route,
    required this.labelAr,
    required this.labelEn,
    required this.icon,
  });

  String get displayLabel => '$labelAr · $labelEn';
}

/// Every route listed here is handled by both `FCMService._navigateFromNotification`
/// and `NotificationScreen._handleNotificationTap` on currently shipped mobile builds.
const List<NotificationDestinationOption> kNotificationDestinations = [
  NotificationDestinationOption(
    route: AppRoutes.subscription,
    labelAr: 'الاشتراكات والباقات والتجديد',
    labelEn: 'Subscriptions & Renewal',
    icon: Icons.workspace_premium_rounded,
  ),
  NotificationDestinationOption(
    route: AppRoutes.therapists,
    labelAr: 'المعالجون وحجز الجلسات',
    labelEn: 'Therapists & Booking',
    icon: Icons.psychology_rounded,
  ),
  NotificationDestinationOption(
    route: AppRoutes.bookings,
    labelAr: 'جلساتي وحجوزاتي',
    labelEn: 'My Bookings',
    icon: Icons.calendar_month_rounded,
  ),
  NotificationDestinationOption(
    route: AppRoutes.blog,
    labelAr: 'المدونة والمقالات',
    labelEn: 'Blog & Articles',
    icon: Icons.article_rounded,
  ),
  NotificationDestinationOption(
    route: AppRoutes.exercises,
    labelAr: 'التمارين',
    labelEn: 'Exercises',
    icon: Icons.self_improvement_rounded,
  ),
  NotificationDestinationOption(
    route: AppRoutes.psychologicalTests,
    labelAr: 'الاختبارات النفسية',
    labelEn: 'Psychological Tests',
    icon: Icons.quiz_rounded,
  ),
  NotificationDestinationOption(
    route: AppRoutes.sanadTube,
    labelAr: 'سند تيوب (الفيديوهات)',
    labelEn: 'Sanad Tube',
    icon: Icons.play_circle_rounded,
  ),
  NotificationDestinationOption(
    route: AppRoutes.sanadPodcast,
    labelAr: 'سند بودكاست',
    labelEn: 'Sanad Podcast',
    icon: Icons.podcasts_rounded,
  ),
  NotificationDestinationOption(
    route: AppRoutes.community,
    labelAr: 'المجتمع',
    labelEn: 'Community',
    icon: Icons.groups_rounded,
  ),
  NotificationDestinationOption(
    route: AppRoutes.musaidSanad,
    labelAr: 'مساعد سند',
    labelEn: 'Musaid Sanad',
    icon: Icons.assistant_navigation,
  ),
  NotificationDestinationOption(
    route: AppRoutes.userSupportChat,
    labelAr: 'دعم سند',
    labelEn: 'Sanad Support',
    icon: Icons.support_agent_rounded,
  ),
  NotificationDestinationOption(
    route: AppRoutes.moodTracker,
    labelAr: 'متتبع المزاج',
    labelEn: 'Mood Tracker',
    icon: Icons.mood_rounded,
  ),
  NotificationDestinationOption(
    route: AppRoutes.journal,
    labelAr: 'اليوميات',
    labelEn: 'Journal',
    icon: Icons.menu_book_rounded,
  ),
  NotificationDestinationOption(
    route: AppRoutes.badges,
    labelAr: 'الإنجازات والشارات',
    labelEn: 'Badges',
    icon: Icons.military_tech_rounded,
  ),
  NotificationDestinationOption(
    route: AppRoutes.wallet,
    labelAr: 'المحفظة',
    labelEn: 'Wallet',
    icon: Icons.account_balance_wallet_rounded,
  ),
  NotificationDestinationOption(
    route: AppRoutes.home,
    labelAr: 'الصفحة الرئيسية',
    labelEn: 'Home',
    icon: Icons.home_rounded,
  ),
];

/// Returns true if [route] targets an individual content item or psych test.
bool isSpecificContentRoute(String? route) {
  if (route == null) return false;
  final trimmed = route.trim();
  return (trimmed.startsWith('/content/item/') &&
          trimmed.length > '/content/item/'.length) ||
      (trimmed.startsWith('/psychological-tests/item/') &&
          trimmed.length > '/psychological-tests/item/'.length);
}

/// Human-readable label for a destination route/URL, used in live previews and
/// campaign delivery logs.
String describeNotificationDestination({
  String? actionRoute,
  String? linkUrl,
  String? linkLabel,
  List<NotificationContentOption> knownItems = const [],
  bool isAr = true,
}) {
  if (linkUrl != null && linkUrl.trim().isNotEmpty) {
    final label = (linkLabel ?? '').trim();
    return label.isNotEmpty
        ? (isAr ? 'رابط خارجي: $label' : 'External link: $label')
        : (isAr ? 'رابط خارجي: ${linkUrl.trim()}' : 'External link: ${linkUrl.trim()}');
  }
  final route = (actionRoute ?? '').trim();
  if (route.isEmpty) {
    return isAr ? 'صفحة الإشعارات الافتراضية' : 'Default notifications inbox';
  }
  for (final item in knownItems) {
    if (item.route == route) {
      return isAr
          ? '${item.category.labelAr}: ${item.primaryTitle}'
          : '${item.category.labelEn}: ${item.primaryTitle}';
    }
  }
  for (final opt in kNotificationDestinations) {
    if (opt.route == route) {
      return isAr ? opt.labelAr : opt.labelEn;
    }
  }
  if (route.startsWith('/content/item/')) {
    return isAr ? 'محتوى محدد ($route)' : 'Specific content ($route)';
  }
  if (route.startsWith('/psychological-tests/item/')) {
    return isAr ? 'اختبار نفسي محدد ($route)' : 'Specific psych test ($route)';
  }
  return route;
}

/// Validated payload fields derived from the admin's destination selection.
class ResolvedNotificationTarget {
  final String? actionRoute;
  final String? linkUrl;
  final String? linkLabel;
  final String? validationError;

  const ResolvedNotificationTarget({
    this.actionRoute,
    this.linkUrl,
    this.linkLabel,
    this.validationError,
  });

  bool get isValid => validationError == null;
}

/// Resolves mutually exclusive `actionRoute` vs `linkUrl` fields so a tap
/// destination is never ambiguous between in-app navigation and an external URL.
ResolvedNotificationTarget resolveNotificationTarget({
  required NotificationLinkMode mode,
  required String? selectedRoute,
  required String rawLinkUrl,
  required String rawLinkLabel,
}) {
  switch (mode) {
    case NotificationLinkMode.none:
      return const ResolvedNotificationTarget();
    case NotificationLinkMode.specificContent:
      final route = selectedRoute?.trim() ?? '';
      if (!isSpecificContentRoute(route)) {
        return const ResolvedNotificationTarget(
          validationError:
              'الرجاء اختيار مقال أو تمرين أو اختبار محدد من القائمة / Please select a specific article, exercise, or test.',
        );
      }
      return ResolvedNotificationTarget(actionRoute: route);
    case NotificationLinkMode.inApp:
      final route = selectedRoute?.trim() ?? '';
      if (route.isEmpty) {
        return const ResolvedNotificationTarget(
          validationError:
              'الرجاء اختيار صفحة داخل التطبيق / Please choose an in-app screen.',
        );
      }
      return ResolvedNotificationTarget(actionRoute: route);
    case NotificationLinkMode.externalUrl:
      final trimmedUrl = rawLinkUrl.trim();
      if (trimmedUrl.isEmpty) {
        return const ResolvedNotificationTarget(
          validationError:
              'الرجاء إدخال الرابط / Please enter the external URL.',
        );
      }
      final normalized = normalizeSafeUrl(trimmedUrl);
      if (normalized == null) {
        return const ResolvedNotificationTarget(
          validationError:
              'الرجاء إدخال رابط صحيح يبدأ بـ https:// / Please enter a valid https:// URL.',
        );
      }
      final trimmedLabel = rawLinkLabel.trim();
      return ResolvedNotificationTarget(
        linkUrl: normalized,
        linkLabel: trimmedLabel.isNotEmpty ? trimmedLabel : 'اضغط هنا',
      );
  }
}

/// Reusable destination picker section for Admin notifications studio,
/// broadcast dialog, and direct-user notification dialogs.
class NotificationDestinationSection extends StatefulWidget {
  final NotificationLinkMode mode;
  final String? selectedRoute;
  final TextEditingController linkLabelController;
  final TextEditingController linkUrlController;
  final bool enabled;
  final ValueChanged<NotificationLinkMode> onModeChanged;
  final ValueChanged<String?> onRouteChanged;

  /// Optional preloaded catalog for tests or parent screens that already
  /// fetched `content` and `psychological_tests`.
  final List<NotificationContentOption>? specificItems;

  /// Optional callback fired whenever the live catalog finishes loading so
  /// parent previews can show the exact chosen item's title.
  final ValueChanged<List<NotificationContentOption>>? onCatalogLoaded;

  const NotificationDestinationSection({
    super.key,
    required this.mode,
    required this.selectedRoute,
    required this.linkLabelController,
    required this.linkUrlController,
    required this.enabled,
    required this.onModeChanged,
    required this.onRouteChanged,
    this.specificItems,
    this.onCatalogLoaded,
  });

  @override
  State<NotificationDestinationSection> createState() =>
      _NotificationDestinationSectionState();
}

class _NotificationDestinationSectionState
    extends State<NotificationDestinationSection> {
  final TextEditingController _searchController = TextEditingController();
  NotificationContentCategory? _selectedCategory;
  List<NotificationContentOption> _loadedItems = const [];
  bool _isLoadingCatalog = false;
  String? _catalogError;
  bool _hasRequestedCatalog = false;

  List<NotificationContentOption> get _effectiveItems =>
      widget.specificItems ?? _loadedItems;

  @override
  void initState() {
    super.initState();
    if (widget.mode == NotificationLinkMode.specificContent) {
      _ensureCatalogLoaded();
    }
  }

  @override
  void didUpdateWidget(covariant NotificationDestinationSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.mode == NotificationLinkMode.specificContent &&
        !_hasRequestedCatalog &&
        widget.specificItems == null) {
      _ensureCatalogLoaded();
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _ensureCatalogLoaded({bool force = false}) async {
    if (widget.specificItems != null) return;
    if (_isLoadingCatalog) return;
    if (_hasRequestedCatalog && !force) return;

    setState(() {
      _hasRequestedCatalog = true;
      _isLoadingCatalog = true;
      _catalogError = null;
    });

    try {
      final db = FirebaseFirestore.instance;
      final results = await Future.wait([
        db.collection('content').limit(250).get(),
        db.collection('psychological_tests').limit(100).get(),
      ]);

      final items = <NotificationContentOption>[];

      for (final doc in results[0].docs) {
        final data = doc.data();
        if (data['is_published'] == false) continue;
        final rawType = (data['type'] ?? 'article').toString().toLowerCase();
        final category = switch (rawType) {
          'exercise' => NotificationContentCategory.exercise,
          'podcast' => NotificationContentCategory.podcast,
          'video' => NotificationContentCategory.video,
          _ => NotificationContentCategory.article,
        };
        final titleAr = (data['title'] ?? '').toString().trim();
        final titleEn = (data['title_en'] ?? '').toString().trim();
        if (titleAr.isEmpty && titleEn.isEmpty) continue;
        items.add(
          NotificationContentOption(
            id: doc.id,
            titleAr: titleAr,
            titleEn: titleEn,
            category: category,
          ),
        );
      }

      for (final doc in results[1].docs) {
        final data = doc.data();
        if (data['is_active'] == false) continue;
        final titleAr = (data['title'] ?? '').toString().trim();
        final titleEn = (data['title_en'] ?? '').toString().trim();
        if (titleAr.isEmpty && titleEn.isEmpty) continue;
        items.add(
          NotificationContentOption(
            id: doc.id,
            titleAr: titleAr,
            titleEn: titleEn,
            category: NotificationContentCategory.psychTest,
          ),
        );
      }

      items.sort((a, b) {
        final catCmp = a.category.index.compareTo(b.category.index);
        if (catCmp != 0) return catCmp;
        return a.primaryTitle.compareTo(b.primaryTitle);
      });

      if (!mounted) return;
      setState(() {
        _loadedItems = items;
        _isLoadingCatalog = false;
      });
      widget.onCatalogLoaded?.call(items);

      if (widget.mode == NotificationLinkMode.specificContent &&
          !isSpecificContentRoute(widget.selectedRoute) &&
          items.isNotEmpty) {
        widget.onRouteChanged(items.first.route);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoadingCatalog = false;
        _catalogError = 'تعذر تحميل قائمة المحتوى: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fieldFill = isDark ? AppColors.adminSurface : Colors.white;
    final selectedInAppRoute =
        kNotificationDestinations.any((o) => o.route == widget.selectedRoute)
            ? widget.selectedRoute
            : kNotificationDestinations.first.route;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppColors.primary.withValues(alpha: 0.2),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.near_me_rounded,
                size: 18,
                color: AppColors.primary,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'وجهة الإشعار عند الضغط (اختياري) · Tap Destination',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ChoiceChip(
                label: const Text('بدون توجيه · None'),
                selected: widget.mode == NotificationLinkMode.none,
                onSelected: widget.enabled
                    ? (_) => widget.onModeChanged(NotificationLinkMode.none)
                    : null,
              ),
              ChoiceChip(
                label: const Text('محتوى محدد · Specific Item'),
                selected: widget.mode == NotificationLinkMode.specificContent,
                onSelected: widget.enabled
                    ? (_) {
                        widget.onModeChanged(
                          NotificationLinkMode.specificContent,
                        );
                        _ensureCatalogLoaded();
                        final items = _effectiveItems;
                        if (!isSpecificContentRoute(widget.selectedRoute) &&
                            items.isNotEmpty) {
                          widget.onRouteChanged(items.first.route);
                        }
                      }
                    : null,
              ),
              ChoiceChip(
                label: const Text('صفحة داخل التطبيق · In-App'),
                selected: widget.mode == NotificationLinkMode.inApp,
                onSelected: widget.enabled
                    ? (_) {
                        widget.onModeChanged(NotificationLinkMode.inApp);
                        if (!kNotificationDestinations.any(
                          (o) => o.route == widget.selectedRoute,
                        )) {
                          widget.onRouteChanged(
                            kNotificationDestinations.first.route,
                          );
                        }
                      }
                    : null,
              ),
              ChoiceChip(
                label: const Text('رابط خارجي · External URL'),
                selected: widget.mode == NotificationLinkMode.externalUrl,
                onSelected: widget.enabled
                    ? (_) =>
                        widget.onModeChanged(NotificationLinkMode.externalUrl)
                    : null,
              ),
            ],
          ),
          if (widget.mode == NotificationLinkMode.specificContent) ...[
            const SizedBox(height: 12),
            _buildSpecificContentPicker(context, fieldFill, isDark),
          ],
          if (widget.mode == NotificationLinkMode.inApp) ...[
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              key: ValueKey('inApp-$selectedInAppRoute'),
              initialValue: selectedInAppRoute,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: 'اختر القسم داخل التطبيق / In-App Screen',
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                filled: true,
                fillColor: fieldFill,
              ),
              items: kNotificationDestinations
                  .map(
                    (opt) => DropdownMenuItem<String>(
                      value: opt.route,
                      child: Row(
                        children: [
                          Icon(opt.icon, size: 18, color: AppColors.primary),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              opt.displayLabel,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                  .toList(),
              onChanged: widget.enabled ? widget.onRouteChanged : null,
            ),
          ],
          if (widget.mode == NotificationLinkMode.externalUrl) ...[
            const SizedBox(height: 12),
            TextField(
              controller: widget.linkLabelController,
              enabled: widget.enabled,
              maxLength: 60,
              decoration: InputDecoration(
                labelText: 'اسم غلاف الرابط (مثلاً: اضغط هنا)',
                hintText: 'اضغط هنا',
                counterText: '',
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                filled: true,
                fillColor: fieldFill,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: widget.linkUrlController,
              enabled: widget.enabled,
              keyboardType: TextInputType.url,
              decoration: InputDecoration(
                labelText: 'الرابط (URL — يوتيوب أو موقع)',
                hintText: 'https://youtube.com/...',
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                filled: true,
                fillColor: fieldFill,
              ),
            ),
          ],
          if (widget.mode != NotificationLinkMode.none) ...[
            const SizedBox(height: 10),
            _DestinationConfirmationPill(
              mode: widget.mode,
              selectedRoute: widget.selectedRoute,
              linkUrl: widget.linkUrlController.text,
              linkLabel: widget.linkLabelController.text,
              knownItems: _effectiveItems,
              isDark: isDark,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSpecificContentPicker(
    BuildContext context,
    Color fieldFill,
    bool isDark,
  ) {
    if (_isLoadingCatalog) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            SizedBox(width: 10),
            Text(
              'جاري تحميل المقالات والتمارين والاختبارات...',
              style: TextStyle(fontSize: 12.5),
            ),
          ],
        ),
      );
    }

    if (_catalogError != null) {
      return Row(
        children: [
          Expanded(
            child: Text(
              _catalogError!,
              style: const TextStyle(color: AppColors.error, fontSize: 12.5),
            ),
          ),
          TextButton(
            onPressed: () => _ensureCatalogLoaded(force: true),
            child: const Text('إعادة المحاولة'),
          ),
        ],
      );
    }

    final allItems = _effectiveItems;
    final query = _searchController.text;
    final filtered = allItems.where((item) {
      if (_selectedCategory != null && item.category != _selectedCategory) {
        return false;
      }
      return item.matchesQuery(query);
    }).toList(growable: false);

    final selectedValue =
        filtered.any((item) => item.route == widget.selectedRoute)
            ? widget.selectedRoute
            : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            FilterChip(
              label: Text('الكل (${allItems.length})'),
              selected: _selectedCategory == null,
              onSelected: widget.enabled
                  ? (_) => setState(() => _selectedCategory = null)
                  : null,
            ),
            for (final cat in NotificationContentCategory.values)
              FilterChip(
                avatar: Icon(cat.icon, size: 15, color: AppColors.primary),
                label: Text(
                  '${cat.labelAr} (${allItems.where((i) => i.category == cat).length})',
                ),
                selected: _selectedCategory == cat,
                onSelected: widget.enabled
                    ? (_) => setState(
                        () => _selectedCategory =
                            _selectedCategory == cat ? null : cat,
                      )
                    : null,
              ),
          ],
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _searchController,
          enabled: widget.enabled,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search_rounded, size: 18),
            hintText: 'ابحث باسم المقال أو التمرين أو الاختبار...',
            isDense: true,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            filled: true,
            fillColor: fieldFill,
            suffixIcon: _searchController.text.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.clear_rounded, size: 16),
                    onPressed: () => setState(() => _searchController.clear()),
                  )
                : null,
          ),
        ),
        const SizedBox(height: 10),
        if (filtered.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text(
              allItems.isEmpty
                  ? 'لا يوجد محتوى منشور حالياً.'
                  : 'لا توجد نتائج مطابقة للبحث.',
              style: TextStyle(
                fontSize: 12.5,
                color: isDark
                    ? AppColors.adminTextSecondary
                    : AppColors.textSecondary,
              ),
            ),
          )
        else
          DropdownButtonFormField<String>(
            key: ValueKey('specific-$selectedValue-${filtered.length}'),
            initialValue: selectedValue,
            isExpanded: true,
            hint: const Text('اختر المحتوى بالاسم / Select item by name'),
            decoration: InputDecoration(
              labelText: 'المحتوى المحدد (يفتح مباشرة عند الضغط)',
              isDense: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              filled: true,
              fillColor: fieldFill,
            ),
            items: filtered
                .map(
                  (item) => DropdownMenuItem<String>(
                    value: item.route,
                    child: Row(
                      children: [
                        Icon(
                          item.category.icon,
                          size: 17,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            item.displayLabel,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
                .toList(),
            onChanged: widget.enabled ? widget.onRouteChanged : null,
          ),
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: AppColors.statusWarning.withValues(
              alpha: isDark ? 0.16 : 0.1,
            ),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: AppColors.statusWarning.withValues(alpha: 0.4),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 1),
                child: Icon(
                  Icons.system_update_rounded,
                  size: 16,
                  color: AppColors.statusWarning,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'ملاحظة توافق: فتح مقال أو تمرين أو اختبار محدد مباشرة يتطلب إصدار التطبيق v1.2.1 فأحدث. الأجهزة على الإصدار v1.2.0 ستظهر لها رسالة «الصفحة غير موجودة» حتى نشر تحديث المتجر؛ للعمل الفوري على جميع الإصدارات اختر «صفحة داخل التطبيق» (المدونة / التمارين / الاختبارات).',
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.45,
                    color: isDark ? Colors.white : AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DestinationConfirmationPill extends StatelessWidget {
  final NotificationLinkMode mode;
  final String? selectedRoute;
  final String linkUrl;
  final String linkLabel;
  final List<NotificationContentOption> knownItems;
  final bool isDark;

  const _DestinationConfirmationPill({
    required this.mode,
    required this.selectedRoute,
    required this.linkUrl,
    required this.linkLabel,
    required this.knownItems,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final target = resolveNotificationTarget(
      mode: mode,
      selectedRoute: selectedRoute,
      rawLinkUrl: linkUrl,
      rawLinkLabel: linkLabel,
    );

    final isValid = target.isValid;
    final label = isValid
        ? 'عند الضغط يفتح: ${describeNotificationDestination(actionRoute: target.actionRoute, linkUrl: target.linkUrl, linkLabel: target.linkLabel, knownItems: knownItems)}'
        : target.validationError!;

    final color = isValid ? AppColors.statusSuccess : AppColors.statusWarning;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: isDark ? 0.16 : 0.09),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Icon(
            isValid ? Icons.check_circle_outline_rounded : Icons.info_outline,
            size: 16,
            color: color,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: isDark ? Colors.white : AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
