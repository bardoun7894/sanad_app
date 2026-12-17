import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../services/duplicate_message_guard.dart';
import '../widgets/admin_templates_sheet.dart';
import '../widgets/notification_destination_picker.dart';

/// Supported audience segments matching `functions/lib/adminNotifications.js`.
class AdminNotificationSegmentOption {
  final String key;
  final String labelAr;
  final String labelEn;
  final IconData icon;

  const AdminNotificationSegmentOption({
    required this.key,
    required this.labelAr,
    required this.labelEn,
    required this.icon,
  });
}

const List<AdminNotificationSegmentOption> kAdminNotificationSegments = [
  AdminNotificationSegmentOption(
    key: 'all',
    labelAr: 'جميع المستخدمين',
    labelEn: 'All Users',
    icon: Icons.groups_rounded,
  ),
  AdminNotificationSegmentOption(
    key: 'premium',
    labelAr: 'المشتركون (بريميوم)',
    labelEn: 'Premium',
    icon: Icons.workspace_premium_rounded,
  ),
  AdminNotificationSegmentOption(
    key: 'free',
    labelAr: 'الحسابات المجانية',
    labelEn: 'Free Users',
    icon: Icons.person_outline_rounded,
  ),
  AdminNotificationSegmentOption(
    key: 'incomplete_profile',
    labelAr: 'ملف غير مكتمل',
    labelEn: 'Incomplete Profile',
    icon: Icons.pending_actions_rounded,
  ),
  AdminNotificationSegmentOption(
    key: 'active_7d',
    labelAr: 'نشطون آخر 7 أيام',
    labelEn: 'Active (7d)',
    icon: Icons.bolt_rounded,
  ),
  AdminNotificationSegmentOption(
    key: 'inactive_14d',
    labelAr: 'غير نشطين +14 يوم',
    labelEn: 'Inactive (14d+)',
    icon: Icons.bedtime_rounded,
  ),
  AdminNotificationSegmentOption(
    key: 'therapists',
    labelAr: 'المعالجون',
    labelEn: 'Therapists',
    icon: Icons.medical_services_rounded,
  ),
  AdminNotificationSegmentOption(
    key: 'push_enabled',
    labelAr: 'الإشعارات الفورية مفعّلة',
    labelEn: 'Push Enabled',
    icon: Icons.notifications_active_rounded,
  ),
];

/// Admin Notifications Studio: audience segmentation, deep-link picker, live
/// preview, test send, immediate/scheduled campaigns, and campaign history.
class AdminNotificationsScreen extends StatefulWidget {
  /// Optional override for tests so the screen can render without live Firebase.
  final bool loadOnInit;
  final List<NotificationContentOption>? catalogItemsOverride;

  const AdminNotificationsScreen({
    super.key,
    this.loadOnInit = true,
    this.catalogItemsOverride,
  });

  @override
  State<AdminNotificationsScreen> createState() =>
      _AdminNotificationsScreenState();
}

class _AdminNotificationsScreenState extends State<AdminNotificationsScreen> {
  final _titleController = TextEditingController();
  final _bodyController = TextEditingController();
  final _linkUrlController = TextEditingController();
  final _linkLabelController = TextEditingController();

  String _segment = 'all';
  String _scheduleMode = 'now'; // 'now' | 'scheduled'
  DateTime? _scheduledAt;
  NotificationLinkMode _linkMode = NotificationLinkMode.none;
  String? _selectedRoute = kNotificationDestinations.first.route;

  bool _isLoadingMeta = false;
  bool _isSendingTest = false;
  bool _isSubmitting = false;
  String? _cancellingCampaignId;
  String? _error;
  String? _successMessage;

  Map<String, int> _segmentCounts = const {};
  Map<String, int> _pushReachableCounts = const {};
  int _totalUsers = 0;
  int _notificationsOffCount = 0;
  int _excludedDemoOrGuestCount = 0;
  bool _fcmServerConfigured = true;
  List<Map<String, dynamic>> _campaigns = const [];

  FirebaseFunctions get _functions =>
      FirebaseFunctions.instanceFor(region: 'us-central1');

  @override
  void initState() {
    super.initState();
    _titleController.addListener(_refreshPreview);
    _bodyController.addListener(_refreshPreview);
    _linkUrlController.addListener(_refreshPreview);
    _linkLabelController.addListener(_refreshPreview);
    if (widget.loadOnInit) {
      _loadInitialData();
    }
  }

  @override
  void dispose() {
    _titleController.removeListener(_refreshPreview);
    _bodyController.removeListener(_refreshPreview);
    _linkUrlController.removeListener(_refreshPreview);
    _linkLabelController.removeListener(_refreshPreview);
    _titleController.dispose();
    _bodyController.dispose();
    _linkUrlController.dispose();
    _linkLabelController.dispose();
    super.dispose();
  }

  void _refreshPreview() {
    if (mounted) setState(() {});
  }

  Future<void> _loadInitialData() async {
    setState(() {
      _isLoadingMeta = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        _functions
            .httpsCallable('adminEstimateNotificationAudience')
            .call<dynamic>({'segment': _segment}),
        _functions
            .httpsCallable('adminListNotificationCampaigns')
            .call<dynamic>({'limit': 40}),
      ]);

      final estData = Map<String, dynamic>.from(
        (results[0].data as Map?) ?? const {},
      );
      final listData = Map<String, dynamic>.from(
        (results[1].data as Map?) ?? const {},
      );

      final segRaw = Map<String, dynamic>.from(
        (estData['segmentCounts'] as Map?) ?? const {},
      );
      final pushRaw = Map<String, dynamic>.from(
        (estData['pushReachableCounts'] as Map?) ?? const {},
      );
      final rawCampaigns = (listData['campaigns'] as List?) ?? const [];

      if (!mounted) return;
      setState(() {
        _totalUsers = (estData['totalUsers'] as num?)?.toInt() ?? 0;
        _notificationsOffCount =
            (estData['notificationsOffCount'] as num?)?.toInt() ?? 0;
        _excludedDemoOrGuestCount =
            (estData['excludedDemoOrGuestCount'] as num?)?.toInt() ?? 0;
        _fcmServerConfigured = estData['fcmServerConfigured'] != false;
        _segmentCounts = segRaw.map(
          (k, v) => MapEntry(k, (v as num?)?.toInt() ?? 0),
        );
        _pushReachableCounts = pushRaw.map(
          (k, v) => MapEntry(k, (v as num?)?.toInt() ?? 0),
        );
        _campaigns = rawCampaigns
            .whereType<Map>()
            .map((m) => Map<String, dynamic>.from(m))
            .toList(growable: false);
        _isLoadingMeta = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoadingMeta = false;
        _error = 'تعذّر تحميل بيانات الإشعارات: $e';
      });
    }
  }

  Future<void> _pickScheduleDateTime() async {
    final now = DateTime.now();
    final initial = _scheduledAt ?? now.add(const Duration(hours: 1));
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
    );
    if (pickedDate == null || !mounted) return;

    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (pickedTime == null || !mounted) return;

    setState(() {
      _scheduledAt = DateTime(
        pickedDate.year,
        pickedDate.month,
        pickedDate.day,
        pickedTime.hour,
        pickedTime.minute,
      );
      _error = null;
    });
  }

  Map<String, dynamic>? _buildValidatedPayload({required bool isTest}) {
    final title = _titleController.text.trim();
    final body = _bodyController.text.trim();
    if (title.isEmpty || body.isEmpty) {
      setState(() {
        _error = 'العنوان ونص الإشعار مطلوبان.';
        _successMessage = null;
      });
      return null;
    }

    final target = resolveNotificationTarget(
      mode: _linkMode,
      selectedRoute: _selectedRoute,
      rawLinkUrl: _linkUrlController.text,
      rawLinkLabel: _linkLabelController.text,
    );
    if (!target.isValid) {
      setState(() {
        _error = target.validationError;
        _successMessage = null;
      });
      return null;
    }

    if (!isTest && _scheduleMode == 'scheduled') {
      final sched = _scheduledAt;
      if (sched == null ||
          sched.isBefore(DateTime.now().add(const Duration(minutes: 1)))) {
        setState(() {
          _error = 'يرجى اختيار وقت جدولة بعد دقيقة على الأقل من الآن.';
          _successMessage = null;
        });
        return null;
      }
    }

    final destinationLabel = describeNotificationDestination(
      actionRoute: target.actionRoute,
      linkUrl: target.linkUrl,
      linkLabel: target.linkLabel,
    );

    return {
      'title': title,
      'body': body,
      'segment': _segment,
      'scheduleMode': isTest ? 'now' : _scheduleMode,
      if (!isTest && _scheduleMode == 'scheduled' && _scheduledAt != null)
        'scheduledAt': _scheduledAt!.toUtc().toIso8601String(),
      if (target.actionRoute != null) 'actionRoute': target.actionRoute,
      if (target.linkUrl != null) 'linkUrl': target.linkUrl,
      if (target.linkLabel != null) 'linkLabel': target.linkLabel,
      'destinationLabel': destinationLabel,
    };
  }

  Future<void> _sendTest() async {
    final payload = _buildValidatedPayload(isTest: true);
    if (payload == null) return;

    setState(() {
      _isSendingTest = true;
      _error = null;
      _successMessage = null;
    });
    try {
      final resp = await _functions
          .httpsCallable('adminSendTestNotification')
          .call<dynamic>(payload);
      final respData = Map<String, dynamic>.from((resp.data as Map?) ?? const {});
      final hasFcmToken = respData['hasFcmToken'] == true;
      final pushEligible = respData['pushEligible'] == true;
      if (!mounted) return;
      setState(() {
        _isSendingTest = false;
        _successMessage = pushEligible
            ? 'تم إرسال إشعار تجريبي [تجربة] عبر FCM إلى جهازك المسجّل وحسابك الإداري بنجاح.'
            : (hasFcmToken
                ? 'تم إنشاء الإشعار التجريبي داخل التطبيق، لكن إشعارات Push متوقفة في إعدادات حسابك الإداري.'
                : 'تم إنشاء الإشعار التجريبي داخل التطبيق — لكن لا يوجد رمز FCM مسجّل لهاتف حسابك الإداري بعد (سجّل الدخول من تطبيق الموبايل أولاً).');
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSendingTest = false;
        _error = 'فشل الإرسال التجريبي: $e';
      });
    }
  }

  Future<void> _submitCampaign() async {
    final payload = _buildValidatedPayload(isTest: false);
    if (payload == null) return;

    final dupCheck = await DuplicateMessageGuard.checkBroadcast(
      firestore: FirebaseFirestore.instance,
      title: (payload['title'] ?? '').toString(),
      body: (payload['body'] ?? '').toString(),
      audienceKey: _segment,
    );
    if (!mounted) return;
    if (dupCheck.isDuplicate) {
      final segmentLabel = kAdminNotificationSegments
          .firstWhere(
            (s) => s.key == _segment,
            orElse: () => kAdminNotificationSegments.first,
          )
          .labelAr;
      final proceed = await DuplicateMessageGuard.confirmDuplicateSend(
        context,
        result: dupCheck,
        recipientLabel: segmentLabel,
      );
      if (!proceed || !mounted) return;
    }

    setState(() {
      _isSubmitting = true;
      _error = null;
      _successMessage = null;
    });
    try {
      final resp = await _functions
          .httpsCallable('adminCreateNotificationCampaign')
          .call<dynamic>(payload);
      final data = Map<String, dynamic>.from((resp.data as Map?) ?? const {});
      final status = (data['status'] ?? 'sent').toString();
      final sentCount = (data['sentCount'] as num?)?.toInt() ?? 0;
      final targetCount = (data['targetCount'] as num?)?.toInt() ?? 0;

      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _successMessage = status == 'scheduled'
            ? 'تمت جدولة الحملة بنجاح لعدد $targetCount مستخدم.'
            : 'تم إرسال الحملة إلى $sentCount من أصل $targetCount مستخدم.';
      });
      await _loadInitialData();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _error = 'فشل تنفيذ الحملة: $e';
      });
    }
  }

  Future<void> _cancelCampaign(String campaignId) async {
    setState(() {
      _cancellingCampaignId = campaignId;
      _error = null;
    });
    try {
      await _functions
          .httpsCallable('adminCancelNotificationCampaign')
          .call<dynamic>({'campaignId': campaignId});
      if (!mounted) return;
      setState(() {
        _cancellingCampaignId = null;
        _successMessage = 'تم إلغاء الحملة المجدولة.';
      });
      await _loadInitialData();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _cancellingCampaignId = null;
        _error = 'تعذّر إلغاء الحملة: $e';
      });
    }
  }

  String _segmentLabel(String key) {
    for (final s in kAdminNotificationSegments) {
      if (s.key == key) return s.labelAr;
    }
    return key;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.adminSurface : Colors.white;
    final border = isDark ? AppColors.adminBorder : AppColors.borderLight;
    final expectedCount = _segmentCounts[_segment] ?? 0;
    final pushCount = _pushReachableCounts[_segment] ?? 0;
    final busy = _isSendingTest || _isSubmitting;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.notifications_active_rounded,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'استوديو الإشعارات والرسائل الفورية',
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'توجيه دقيق للفئات، ربط مباشر بالمحتوى أو الشاشات، معاينة فورية، إرسال تجريبي، وجدولة.',
                      style: TextStyle(
                        fontSize: 13,
                        color: isDark
                            ? AppColors.adminTextSecondary
                            : AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'تحديث',
                onPressed: _isLoadingMeta ? null : _loadInitialData,
                icon: _isLoadingMeta
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
          const SizedBox(height: 20),
          LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= 980;
              final composer = _buildComposerCard(
                context: context,
                surface: surface,
                border: border,
                isDark: isDark,
                busy: busy,
                expectedCount: expectedCount,
                pushCount: pushCount,
              );
              final previewAndHistory = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildPreviewCard(
                    surface: surface,
                    border: border,
                    isDark: isDark,
                    expectedCount: expectedCount,
                    pushCount: pushCount,
                  ),
                  const SizedBox(height: 16),
                  _buildHistoryCard(
                    surface: surface,
                    border: border,
                    isDark: isDark,
                  ),
                ],
              );

              if (isWide) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 6, child: composer),
                    const SizedBox(width: 20),
                    Expanded(flex: 5, child: previewAndHistory),
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  composer,
                  const SizedBox(height: 20),
                  previewAndHistory,
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildComposerCard({
    required BuildContext context,
    required Color surface,
    required Color border,
    required bool isDark,
    required bool busy,
    required int expectedCount,
    required int pushCount,
  }) {
    final fill = isDark ? AppColors.adminSurface : AppColors.background;
    final dateLabel = _scheduledAt == null
        ? 'اختر التاريخ والوقت'
        : DateFormat('yyyy-MM-dd · HH:mm').format(_scheduledAt!);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  '1. محتوى الإشعار',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                ),
              ),
              OutlinedButton.icon(
                onPressed: busy
                    ? null
                    : () async {
                        final tpl = await showAdminTemplatesDialog(
                          context,
                          category: AdminTemplateCategory.notification,
                          isAr: true,
                          initialTitle: _titleController.text,
                          initialBody: _bodyController.text,
                        );
                        if (tpl == null || !mounted) return;
                        setState(() {
                          if (tpl.title.isNotEmpty) {
                            _titleController.text = tpl.title;
                          }
                          if (tpl.body.isNotEmpty) {
                            _bodyController.text = tpl.body;
                          }
                        });
                      },
                icon: const Icon(Icons.bookmarks_outlined, size: 16),
                label: const Text('مكتبة القوالب'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _titleController,
            maxLength: 80,
            enabled: !busy,
            decoration: InputDecoration(
              labelText: 'عنوان الإشعار',
              hintText: 'مثلاً: تمرين تنفس جديد لراحتك اليوم',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              filled: true,
              fillColor: fill,
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _bodyController,
            maxLines: 4,
            maxLength: 300,
            enabled: !busy,
            decoration: InputDecoration(
              labelText: 'نص الإشعار',
              hintText: 'اكتب رسالة مختصرة وواضحة للمستخدمين...',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              filled: true,
              fillColor: fill,
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            '2. الفئة المستهدفة',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final seg in kAdminNotificationSegments)
                ChoiceChip(
                  avatar: Icon(seg.icon, size: 16, color: AppColors.primary),
                  label: Text(
                    _segmentCounts.containsKey(seg.key)
                        ? '${seg.labelAr} (${_segmentCounts[seg.key]})'
                        : seg.labelAr,
                  ),
                  selected: _segment == seg.key,
                  onSelected: busy
                      ? null
                      : (_) => setState(() => _segment = seg.key),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: AppColors.primary.withValues(alpha: 0.25),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'المستلمون في الفئة: $expectedCount من إجمالي $_totalUsers مستخدم مسجّل · قابل للوصول الفوري (Push مفعّل + رمز FCM): $pushCount',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'أوقفوا الإشعارات: $_notificationsOffCount · مستبعد (ضيوف/تجريبي): $_excludedDemoOrGuestCount · خادم FCM: ${_fcmServerConfigured ? 'مهيأ (Firebase Admin SDK)' : 'غير مهيأ'} · توجيه محتوى محدد يتطلب v1.2.1+',
                  style: TextStyle(
                    fontSize: 11,
                    color: isDark
                        ? AppColors.adminTextSecondary
                        : AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            '3. وجهة الإشعار عند الضغط (Deep Link)',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
          ),
          const SizedBox(height: 8),
          NotificationDestinationSection(
            mode: _linkMode,
            selectedRoute: _selectedRoute,
            linkLabelController: _linkLabelController,
            linkUrlController: _linkUrlController,
            enabled: !busy,
            specificItems: widget.catalogItemsOverride,
            onModeChanged: (mode) => setState(() {
              _linkMode = mode;
              _error = null;
            }),
            onRouteChanged: (route) => setState(() {
              _selectedRoute = route;
              _error = null;
            }),
          ),
          const SizedBox(height: 16),
          const Text(
            '4. وقت الإرسال',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ChoiceChip(
                label: const Text('إرسال فوري الآن'),
                selected: _scheduleMode == 'now',
                onSelected: busy
                    ? null
                    : (_) => setState(() => _scheduleMode = 'now'),
              ),
              ChoiceChip(
                label: const Text('جدولة لاحقاً'),
                selected: _scheduleMode == 'scheduled',
                onSelected: busy
                    ? null
                    : (_) => setState(() => _scheduleMode = 'scheduled'),
              ),
              if (_scheduleMode == 'scheduled')
                OutlinedButton.icon(
                  onPressed: busy ? null : _pickScheduleDateTime,
                  icon: const Icon(Icons.schedule_rounded, size: 18),
                  label: Text(dateLabel),
                ),
            ],
          ),
          if (_error != null) ...[
            const SizedBox(height: 14),
            _StatusBanner(
              message: _error!,
              color: AppColors.error,
              icon: Icons.error_outline_rounded,
            ),
          ],
          if (_successMessage != null) ...[
            const SizedBox(height: 14),
            _StatusBanner(
              message: _successMessage!,
              color: AppColors.statusSuccess,
              icon: Icons.check_circle_outline_rounded,
            ),
          ],
          const SizedBox(height: 18),
          Wrap(
            spacing: 12,
            runSpacing: 10,
            children: [
              OutlinedButton.icon(
                onPressed: busy ? null : _sendTest,
                icon: _isSendingTest
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.science_outlined, size: 18),
                label: const Text('إرسال تجريبي لحسابي'),
              ),
              FilledButton.icon(
                onPressed: busy ? null : _submitCampaign,
                icon: _isSubmitting
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Icon(
                        _scheduleMode == 'scheduled'
                            ? Icons.event_available_rounded
                            : Icons.send_rounded,
                        size: 18,
                      ),
                label: Text(
                  _scheduleMode == 'scheduled'
                      ? 'تأكيد جدولة الحملة'
                      : 'إرسال الحملة الآن',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPreviewCard({
    required Color surface,
    required Color border,
    required bool isDark,
    required int expectedCount,
    required int pushCount,
  }) {
    final title = _titleController.text.trim().isEmpty
        ? 'عنوان الإشعار سيظهر هنا'
        : _titleController.text.trim();
    final body = _bodyController.text.trim().isEmpty
        ? 'معاينة فورية لشكل الإشعار كما سيصل للمستخدم داخل التطبيق وعلى شاشة القفل.'
        : _bodyController.text.trim();
    final target = resolveNotificationTarget(
      mode: _linkMode,
      selectedRoute: _selectedRoute,
      rawLinkUrl: _linkUrlController.text,
      rawLinkLabel: _linkLabelController.text,
    );
    final destText = target.isValid
        ? describeNotificationDestination(
            actionRoute: target.actionRoute,
            linkUrl: target.linkUrl,
            linkLabel: target.linkLabel,
          )
        : 'وجهة غير مكتملة';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'معاينة الإشعار قبل الإرسال',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: isDark
                  ? AppColors.backgroundDark
                  : AppColors.backgroundLight,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: border),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: AppColors.primary.withValues(alpha: 0.14),
                  child: const Icon(
                    Icons.spa_rounded,
                    size: 18,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Text(
                            'سند',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            _scheduleMode == 'scheduled' && _scheduledAt != null
                                ? DateFormat('MM/dd HH:mm').format(_scheduledAt!)
                                : 'الآن',
                            style: TextStyle(
                              fontSize: 11,
                              color: isDark
                                  ? AppColors.adminTextSecondary
                                  : AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        body,
                        style: TextStyle(
                          fontSize: 13,
                          color: isDark
                              ? AppColors.adminTextSecondary
                              : AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          Chip(
                            visualDensity: VisualDensity.compact,
                            label: Text(
                              'الفئة: ${_segmentLabel(_segment)} ($expectedCount · Push $pushCount)',
                              style: const TextStyle(fontSize: 11),
                            ),
                          ),
                          Chip(
                            visualDensity: VisualDensity.compact,
                            label: Text(
                              'الوجهة: $destText',
                              style: const TextStyle(fontSize: 11),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryCard({
    required Color surface,
    required Color border,
    required bool isDark,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'سجل الحملات المرسلة والمجدولة',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                ),
              ),
              Text(
                '${_campaigns.length}',
                style: TextStyle(
                  fontSize: 12.5,
                  color: isDark
                      ? AppColors.adminTextSecondary
                      : AppColors.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_campaigns.isEmpty)
            Text(
              'لا توجد حملات إشعارات مسجلة بعد.',
              style: TextStyle(
                fontSize: 13,
                color: isDark
                    ? AppColors.adminTextSecondary
                    : AppColors.textSecondary,
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _campaigns.length,
              separatorBuilder: (_, _) => const Divider(height: 16),
              itemBuilder: (context, index) {
                final c = _campaigns[index];
                final id = (c['id'] ?? '').toString();
                final status = (c['status'] ?? 'sent').toString();
                final segment = (c['segment'] ?? 'all').toString();
                final sentCount = (c['sentCount'] as num?)?.toInt() ?? 0;
                final failedCount = (c['failedCount'] as num?)?.toInt() ?? 0;
                final fcmSentCount = (c['fcmSentCount'] as num?)?.toInt() ?? 0;
                final fcmFailedCount =
                    (c['fcmFailedCount'] as num?)?.toInt() ?? 0;
                final fcmNoTokenCount =
                    (c['fcmNoTokenCount'] as num?)?.toInt() ?? 0;
                final openedCount = (c['openedCount'] as num?)?.toInt() ?? 0;
                final targetCount = (c['targetCount'] as num?)?.toInt() ?? 0;
                final isScheduled = status == 'scheduled';
                final statusColor = switch (status) {
                  'sent' => AppColors.statusSuccess,
                  'scheduled' => AppColors.primary,
                  'failed' => AppColors.error,
                  'cancelled' => AppColors.textSecondary,
                  _ => AppColors.statusWarning,
                };

                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            (c['title'] ?? '').toString(),
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            (c['body'] ?? '').toString(),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: isDark
                                  ? AppColors.adminTextSecondary
                                  : AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: statusColor.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  status,
                                  style: TextStyle(
                                    color: statusColor,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              Text(
                                '${_segmentLabel(segment)} · أُرسل: $sentCount/$targetCount · فشل: ${failedCount + fcmFailedCount}',
                                style: const TextStyle(fontSize: 11.5),
                              ),
                              if (!isScheduled)
                                Text(
                                  'FCM وصل: $fcmSentCount · بلا رمز/متوقف: $fcmNoTokenCount · فُتح: $openedCount',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: isDark
                                        ? AppColors.adminTextSecondary
                                        : AppColors.textSecondary,
                                  ),
                                ),
                              if ((c['scheduledAt'] ?? '').toString().isNotEmpty)
                                Text(
                                  'مجدولة: ${(c['scheduledAt'] ?? '').toString().substring(0, 16).replaceFirst('T', ' ')} UTC',
                                  style: const TextStyle(fontSize: 11.5),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (isScheduled)
                      TextButton(
                        onPressed: _cancellingCampaignId == id
                            ? null
                            : () => _cancelCampaign(id),
                        child: _cancellingCampaignId == id
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text('إلغاء'),
                      ),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }
}

class _StatusBanner extends StatelessWidget {
  final String message;
  final Color color;
  final IconData icon;

  const _StatusBanner({
    required this.message,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: color,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
