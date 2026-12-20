import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../../../core/services/app_config.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/glass_card.dart';
import '../../../core/providers/system_settings_provider.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/l10n/language_provider.dart';
import '../../../core/utils/responsive.dart';
import '../../../core/utils/revenue_split.dart';
import '../../../core/utils/version_compare.dart';
import '../../auth/providers/auth_provider.dart';
import '../models/activity_log.dart';
import '../providers/activity_log_provider.dart';
import '../services/admin_chat_service.dart';
import '../widgets/home_cards_visibility_card.dart';
import '../widgets/immediate_impact_confirm_dialog.dart';
import '../widgets/seasonal_splash_settings_card.dart';
import '../widgets/settings/admin_ai_model_card.dart';

class AdminSettingsScreen extends ConsumerStatefulWidget {
  const AdminSettingsScreen({super.key});

  @override
  ConsumerState<AdminSettingsScreen> createState() =>
      _AdminSettingsScreenState();
}

class _AdminSettingsScreenState extends ConsumerState<AdminSettingsScreen> {
  static const Set<String> _secretFieldKeys = {
    'gemini_api_key',
    'paypal_client_id',
    'paypal_secret',
    'freemius_secret_key',
    'freemius_bearer_token',
    'freemius_product_id',
  };

  bool _isLoading = false;
  bool _maintenanceMode = false;
  bool _paymentTestMode = false;
  bool _paypalEnabled = true;
  bool _googlePayEnabled = false;
  String _minAppVersion = '1.0.0';
  String _contactEmail = 'support@sanad.sa';
  String _currentPublishedVersion = '';

  // Landing-page hero media (uploaded to Firebase Storage `landing/`).
  String _heroVideoUrl = '';
  String _heroPosterUrl = '';
  bool _heroVideoUploading = false;
  bool _heroPosterUploading = false;
  double _heroUploadProgress = 0;

  // API Key controllers
  final _geminiController = TextEditingController();
  final _zegoAppIdController = TextEditingController();
  final _zegoAppSignController = TextEditingController();
  final _zegoTokenController = TextEditingController();
  final _fcmVapidController = TextEditingController();
  final _paypalClientIdController = TextEditingController();
  final _paypalSecretController = TextEditingController();
  final _freemiusSecretKeyController = TextEditingController();
  final _freemiusBearerTokenController = TextEditingController();
  final _freemiusProductIdController = TextEditingController();

  bool _apiKeysLoading = false;
  bool _apiKeysDirty = false;
  bool _isOwnerFromServer = false;
  final Map<String, Map<String, dynamic>> _secretKeyMeta = {};
  final Set<String> _revealingFields = {};

  // Live Payment Gateways Health
  bool _gatewayHealthLoading = false;
  bool _gatewayHealthVerifying = false;
  Map<String, dynamic>? _gatewayHealth;
  String? _gatewayHealthError;

  // Track which fields have their values revealed
  final Set<String> _revealedFields = {};

  @override
  void initState() {
    super.initState();
    _loadSettings();
    _loadApiKeys();
    _loadGatewayHealth();
    _loadPackageVersion();
  }

  Future<void> _loadPackageVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      final raw = info.version; // e.g. "1.0.0+17" or "1.0.0"
      final plusIdx = raw.indexOf('+');
      final stripped = plusIdx != -1 ? raw.substring(0, plusIdx) : raw;
      if (mounted) setState(() => _currentPublishedVersion = stripped);
    } catch (_) {
      // Non-fatal — leave _currentPublishedVersion empty.
    }
  }

  @override
  void dispose() {
    _geminiController.dispose();
    _zegoAppIdController.dispose();
    _zegoAppSignController.dispose();
    _zegoTokenController.dispose();
    _fcmVapidController.dispose();
    _paypalClientIdController.dispose();
    _paypalSecretController.dispose();
    _freemiusSecretKeyController.dispose();
    _freemiusBearerTokenController.dispose();
    _freemiusProductIdController.dispose();
    super.dispose();
  }

  Future<void> _loadSettings() async {
    setState(() => _isLoading = true);
    try {
      final doc = await FirebaseFirestore.instance
          .collection('system_settings')
          .doc('config')
          .get();

      if (doc.exists) {
        final data = doc.data()!;
        setState(() {
          _maintenanceMode = data['maintenance_mode'] ?? false;
          _paymentTestMode = data['payment_test_mode'] ?? false;
          _paypalEnabled = data['payment_paypal_enabled'] ?? true;
          _googlePayEnabled = data['payment_google_pay_enabled'] ?? false;
          _minAppVersion = data['min_app_version'] ?? '1.0.0';
          _contactEmail = data['contact_email'] ?? 'support@sanad.sa';
          _heroVideoUrl = data['landing_hero_video_url'] ?? '';
          _heroPosterUrl = data['landing_hero_poster_url'] ?? '';
        });
      }
    } catch (e) {
      debugPrint('Error loading settings: $e');
      if (mounted) {
        final s = S(ref.read(languageProvider).language);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(s.settingsLoadFailed),
            backgroundColor: Colors.red.shade700,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _loadGatewayHealth({bool verifyLive = false}) async {
    if (mounted) {
      setState(() {
        if (verifyLive) {
          _gatewayHealthVerifying = true;
        } else {
          _gatewayHealthLoading = true;
        }
        _gatewayHealthError = null;
      });
    }
    try {
      final callable = FirebaseFunctions.instance.httpsCallable(
        'getPaymentGatewayHealth',
      );
      final res = await callable.call({'verifyLive': verifyLive});
      final raw = res.data;
      if (mounted && raw is Map) {
        setState(() {
          _gatewayHealth = Map<String, dynamic>.from(
            raw.map((k, v) => MapEntry(k.toString(), v)),
          );
        });
      }
    } catch (e) {
      debugPrint('Error loading gateway health: $e');
      if (mounted) {
        setState(() => _gatewayHealthError = e.toString());
      }
    } finally {
      if (mounted) {
        setState(() {
          _gatewayHealthLoading = false;
          _gatewayHealthVerifying = false;
        });
      }
    }
  }

  TextEditingController? _controllerForSecretKey(String keyName) {
    switch (keyName) {
      case 'gemini_api_key':
        return _geminiController;
      case 'paypal_client_id':
        return _paypalClientIdController;
      case 'paypal_secret':
        return _paypalSecretController;
      case 'freemius_secret_key':
        return _freemiusSecretKeyController;
      case 'freemius_bearer_token':
        return _freemiusBearerTokenController;
      case 'freemius_product_id':
        return _freemiusProductIdController;
      default:
        return null;
    }
  }

  Future<void> _loadApiKeys() async {
    setState(() => _apiKeysLoading = true);
    try {
      // Load masked secret status safely via Cloud Function (works for any admin
      // without exposing raw secrets until Owner explicitly clicks reveal).
      try {
        final callable = FirebaseFunctions.instance.httpsCallable(
          'getApiKeysMasked',
        );
        final res = await callable.call();
        final data = res.data;
        if (data is Map) {
          _isOwnerFromServer = data['isOwner'] == true;
          final keysMap = data['keys'];
          if (keysMap is Map) {
            _secretKeyMeta.clear();
            for (final keyName in _secretFieldKeys) {
              final entry = keysMap[keyName];
              if (entry is Map) {
                final meta = Map<String, dynamic>.from(
                  entry.map((k, v) => MapEntry(k.toString(), v)),
                );
                _secretKeyMeta[keyName] = meta;
                final ctrl = _controllerForSecretKey(keyName);
                if (ctrl != null) {
                  ctrl.text = meta['masked'] as String? ?? '';
                }
              }
            }
          }
        }
      } catch (e) {
        debugPrint('getApiKeysMasked fallback check: $e');
        // Fallback only for Owner accounts if callable is not yet deployed.
        if (ref.read(isOwnerAdminProvider)) {
          final apiDoc = await FirebaseFirestore.instance
              .collection('system_settings')
              .doc('api_keys')
              .get();
          if (apiDoc.exists && apiDoc.data() != null) {
            final data = apiDoc.data()!;
            _geminiController.text = data['gemini_api_key'] as String? ?? '';
            _paypalClientIdController.text =
                data['paypal_client_id'] as String? ?? '';
            _paypalSecretController.text =
                data['paypal_secret'] as String? ?? '';
            _freemiusSecretKeyController.text =
                data['freemius_secret_key'] as String? ?? '';
            _freemiusBearerTokenController.text =
                data['freemius_bearer_token'] as String? ?? '';
            _freemiusProductIdController.text =
                data['freemius_product_id'] as String? ?? '';
          }
        }
      }

      // Load client-side keys from client_config
      final clientDoc = await FirebaseFirestore.instance
          .collection('system_settings')
          .doc('client_config')
          .get();

      if (clientDoc.exists && clientDoc.data() != null) {
        final data = clientDoc.data()!;
        _zegoAppIdController.text = (data['zego_app_id']?.toString()) ?? '';
        _zegoAppSignController.text = data['zego_app_sign'] as String? ?? '';
        _zegoTokenController.text = data['zego_token'] as String? ?? '';
        _fcmVapidController.text = data['fcm_vapid_key'] as String? ?? '';
      }
    } catch (e) {
      debugPrint('Error loading API keys: $e');
    } finally {
      if (mounted) {
        setState(() {
          _apiKeysLoading = false;
          _apiKeysDirty = false;
          _revealedFields.clear();
        });
      }
    }
  }

  Future<void> _toggleSecretReveal(String fieldId, String? secretKeyName) async {
    final isRevealed = _revealedFields.contains(fieldId);
    if (isRevealed) {
      setState(() => _revealedFields.remove(fieldId));
      return;
    }

    if (secretKeyName == null) {
      setState(() => _revealedFields.add(fieldId));
      return;
    }

    final isOwner = ref.read(isOwnerAdminProvider) || _isOwnerFromServer;
    final isAr = ref.read(languageProvider).language == AppLanguage.arabic;
    if (!isOwner) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isAr
                  ? 'عرض المفاتيح السرية متاح لحساب المالك فقط.'
                  : 'Revealing secret keys is restricted to Owner accounts.',
            ),
            backgroundColor: AppColors.statusWarning,
          ),
        );
      }
      return;
    }

    final ctrl = _controllerForSecretKey(secretKeyName);
    if (ctrl != null &&
        ctrl.text.isNotEmpty &&
        !ctrl.text.startsWith('••••')) {
      setState(() => _revealedFields.add(fieldId));
      return;
    }

    setState(() => _revealingFields.add(fieldId));
    try {
      final callable = FirebaseFunctions.instance.httpsCallable('revealApiKey');
      final res = await callable.call({'keyName': secretKeyName});
      final data = res.data;
      final value = data is Map ? (data['value'] as String? ?? '') : '';
      if (!mounted) return;
      if (ctrl != null && value.isNotEmpty) {
        ctrl.text = value;
      }
      setState(() => _revealedFields.add(fieldId));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isAr ? 'تعذر كشف المفتاح السري: $e' : 'Failed to reveal key: $e',
            ),
            backgroundColor: Colors.red.shade700,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _revealingFields.remove(fieldId));
    }
  }

  Future<void> _saveApiKeys() async {
    final isOwner = ref.read(isOwnerAdminProvider) || _isOwnerFromServer;
    final isAr = ref.read(languageProvider).language == AppLanguage.arabic;

    final confirmed = await confirmImmediateImpactToggle(
      context,
      titleAr: 'تأكيد حفظ مفاتيح الربط والخدمات',
      titleEn: 'Confirm Saving API & Gateway Keys',
      impactAr:
          'تحديث مفاتيح الربط يؤثر مباشرة على بوابات الدفع والذكاء الاصطناعي والمكالمات في التطبيق.',
      impactEn:
          'Updating API keys immediately affects live payment gateways, AI, and calls across the app.',
      enabling: true,
      isAr: isAr,
      highRisk: true,
      confirmLabelAr: 'تأكيد الحفظ',
      confirmLabelEn: 'Confirm Save',
    );
    if (!confirmed || !mounted) return;

    setState(() => _apiKeysLoading = true);
    final s = S(ref.read(languageProvider).language);

    try {
      final secretUpdates = <String, String>{};
      final clientUpdates = <String, String>{};

      void addSecretIfChanged(String key, TextEditingController ctrl) {
        final v = ctrl.text.trim();
        if (v.isNotEmpty && !v.startsWith('••••')) {
          secretUpdates[key] = v;
        }
      }

      if (isOwner) {
        addSecretIfChanged('gemini_api_key', _geminiController);
        addSecretIfChanged('paypal_client_id', _paypalClientIdController);
        addSecretIfChanged('paypal_secret', _paypalSecretController);
        addSecretIfChanged('freemius_secret_key', _freemiusSecretKeyController);
        addSecretIfChanged(
          'freemius_bearer_token',
          _freemiusBearerTokenController,
        );
        addSecretIfChanged('freemius_product_id', _freemiusProductIdController);
      }

      if (_zegoAppIdController.text.trim().isNotEmpty) {
        clientUpdates['zego_app_id'] = _zegoAppIdController.text.trim();
      }
      if (_zegoAppSignController.text.trim().isNotEmpty) {
        clientUpdates['zego_app_sign'] = _zegoAppSignController.text.trim();
      }
      if (_zegoTokenController.text.trim().isNotEmpty) {
        clientUpdates['zego_token'] = _zegoTokenController.text.trim();
      }
      if (_fcmVapidController.text.trim().isNotEmpty) {
        clientUpdates['fcm_vapid_key'] = _fcmVapidController.text.trim();
      }

      if (secretUpdates.isNotEmpty && isOwner) {
        final callable = FirebaseFunctions.instance.httpsCallable(
          'updateApiKeys',
        );
        await callable.call({'keys': secretUpdates});
      }

      if (clientUpdates.isNotEmpty) {
        await AppConfig.saveAllKeys(clientUpdates);
        await ActivityLogService().logAdminAction(
          type: ActivityType.apiKeysUpdated,
          descriptionAr:
              'تحديث إعدادات مفاتيح العميل (${clientUpdates.keys.join('، ')})',
          descriptionEn:
              'Updated client config keys (${clientUpdates.keys.join(', ')})',
          targetId: 'system_settings/client_config',
          metadata: {'fields': clientUpdates.keys.toList()},
        );
      }

      await _loadApiKeys();
      await _loadGatewayHealth();

      if (mounted) {
        setState(() => _apiKeysDirty = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(s.apiKeysSaved),
            backgroundColor: Colors.green.shade700,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${s.apiKeysError}: $e'),
            backgroundColor: Colors.red.shade700,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _apiKeysLoading = false);
    }
  }

  Future<void> _saveSetting(String key, dynamic value) async {
    setState(() => _isLoading = true);
    try {
      await FirebaseFirestore.instance
          .collection('system_settings')
          .doc('config')
          .set({key: value}, SetOptions(merge: true));

      await ActivityLogService().logAdminAction(
        type: ActivityType.settingsChanged,
        descriptionAr: 'تعديل إعداد النظام ($key) إلى ($value)',
        descriptionEn: 'Updated system setting ($key) to ($value)',
        targetId: 'system_settings/config',
        metadata: {'key': key, 'value': '$value'},
      );

      if (key.startsWith('payment_')) {
        unawaited(_loadGatewayHealth());
      }

      if (mounted) {
        final s = S(ref.read(languageProvider).language);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(s.settingSavedSuccess)));
      }
    } catch (e) {
      if (mounted) {
        final s = S(ref.read(languageProvider).language);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(
          content: Text(s.settingsSaveFailed),
          backgroundColor: Colors.red.shade700,
        ));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _markDirty() {
    if (!_apiKeysDirty) setState(() => _apiKeysDirty = true);
  }

  // ── Revenue Split ──────────────────────────────────────────────────────
  Widget _buildRevenueSplitTile(SystemSettings settings, Color textColor) {
    String pct(double v) => '${v.toStringAsFixed(v % 1 == 0 ? 0 : 1)}%';
    return GlassCard(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(Icons.pie_chart_outline_rounded,
                  color: AppColors.primary, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppStrings.adminRevenueSplit,
                    style: AppTypography.labelLarge.copyWith(color: textColor),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${AppStrings.adminTherapistShare}: ${pct(settings.revenueTherapistPct)}   •   '
                    '${AppStrings.adminAppCut}: ${pct(settings.revenueAppPct)}   •   '
                    '${AppStrings.adminMaintenanceShare}: ${pct(settings.revenueMaintenancePct)}',
                    style: AppTypography.caption.copyWith(
                      color: textColor.withValues(alpha: 0.6),
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: () => _editRevenueSplit(settings),
              icon: Icon(Icons.edit_outlined,
                  color: textColor.withValues(alpha: 0.7), size: 20),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _editRevenueSplit(SystemSettings settings) async {
    final therapistCtrl = TextEditingController(
        text: settings.revenueTherapistPct.toString());
    final appCtrl =
        TextEditingController(text: settings.revenueAppPct.toString());
    final maintCtrl = TextEditingController(
        text: settings.revenueMaintenancePct.toString());

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        String? errorText;
        return StatefulBuilder(
          builder: (ctx, setLocal) {
            Widget field(String label, TextEditingController c) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: TextFormField(
                  controller: c,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: label,
                    border: const OutlineInputBorder(),
                  ),
                ),
              );
            }

            return AlertDialog(
              title: Text(AppStrings.adminRevenueSplit),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  field(AppStrings.adminTherapistPct, therapistCtrl),
                  field(AppStrings.adminAppPct, appCtrl),
                  field(AppStrings.adminMaintenancePct, maintCtrl),
                  if (errorText != null)
                    Text(errorText!,
                        style: const TextStyle(color: Colors.red, fontSize: 12)),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: Text(AppStrings.cancel),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary),
                  onPressed: () {
                    final t = double.tryParse(therapistCtrl.text.trim());
                    final a = double.tryParse(appCtrl.text.trim());
                    final m = double.tryParse(maintCtrl.text.trim());
                    if (t == null ||
                        a == null ||
                        m == null ||
                        !RevenueSplit.sumsTo100(t, a, m)) {
                      setLocal(() =>
                          errorText = AppStrings.adminPercentMustTotal100);
                      return;
                    }
                    Navigator.of(ctx).pop(true);
                  },
                  child: Text(AppStrings.confirm),
                ),
              ],
            );
          },
        );
      },
    );

    if (saved == true) {
      final t = double.parse(therapistCtrl.text.trim());
      final a = double.parse(appCtrl.text.trim());
      final m = double.parse(maintCtrl.text.trim());
      await FirebaseFirestore.instance
          .collection('system_settings')
          .doc('config')
          .set({
        'revenue_therapist_pct': t,
        'revenue_app_pct': a,
        'revenue_maintenance_pct': m,
      }, SetOptions(merge: true));
      await ActivityLogService().logAdminAction(
        type: ActivityType.settingsChanged,
        descriptionAr:
            'تعديل تقسيم الإيرادات (الأخصائي $t%، التطبيق $a%، الصيانة $m%)',
        descriptionEn:
            'Updated revenue split (Therapist $t%, App $a%, Maintenance $m%)',
        targetId: 'system_settings/config',
      );
      if (mounted) {
        final s = S(ref.read(languageProvider).language);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(s.settingSavedSuccess)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textColor = theme.textTheme.bodyLarge?.color ?? AppColors.textPrimary;
    final lang = ref.watch(languageProvider).language;
    final isAr = lang == AppLanguage.arabic;
    final s = S(lang);
    final isOwner = ref.watch(isOwnerAdminProvider) || _isOwnerFromServer;
    final isMobile = AdminResponsive.isMobile(context);
    final pagePadding = AdminResponsive.pagePadding(context);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Column(
        children: [
          // Header
          Padding(
            padding: pagePadding,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.systemSettings,
                        style: AppTypography.headingMedium.copyWith(
                          color: textColor,
                          fontSize: isMobile ? 22 : null,
                        ),
                      ),
                      Text(
                        s.manageGlobalConfig,
                        style: TextStyle(
                          color: textColor.withValues(alpha: 0.5),
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
                if (_isLoading || _apiKeysLoading)
                  const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.primary,
                    ),
                  ),
              ],
            ),
          ),

          Expanded(
            child: ListView(
              padding: pagePadding,
              children: [
                // ── App Gates (most destructive — top of screen) ──────────
                _buildAppGatesSection(s, textColor),

                const SizedBox(height: 32),

                // ── Live Payment Gateways Health ──────────────────────────
                _buildPaymentGatewayHealthCard(isAr, textColor),

                const SizedBox(height: 32),

                _buildSectionTitle(s.appConfiguration, textColor),
                const SizedBox(height: 16),
                Consumer(
                  builder: (context, ref, child) {
                    final settingsAsync = ref.watch(systemSettingsProvider);
                    return settingsAsync.when(
                      data: (settings) => _buildSwitchTile(
                        title: s.therapistApplications,
                        subtitle: s.therapistApplicationsDesc,
                        value: settings.enableTherapistApplication,
                        icon: Icons.person_add_alt_1_rounded,
                        color: AppColors.primary,
                        textColor: textColor,
                        onChanged: (val) async {
                          final ok = await confirmImmediateImpactToggle(
                            context,
                            titleAr: val
                                ? 'تفعيل طلبات انضمام الأخصائيين'
                                : 'إيقاف طلبات انضمام الأخصائيين',
                            titleEn: val
                                ? 'Enable Therapist Applications'
                                : 'Disable Therapist Applications',
                            impactAr: val
                                ? 'سيظهر نموذج التقديم للأخصائيين الجدد فوراً في التطبيق والموقع.'
                                : 'سيتم إغلاق استقبال طلبات انضمام الأخصائيين الجدد فوراً.',
                            impactEn: val
                                ? 'New therapists will immediately be able to submit applications.'
                                : 'New therapist applications will be closed immediately.',
                            enabling: val,
                            isAr: isAr,
                          );
                          if (!ok || !mounted) return;
                          await ref
                              .read(systemSettingsProvider.notifier)
                              .updateSetting(
                                'enable_therapist_application',
                                val,
                              );
                          await ActivityLogService().logAdminAction(
                            type: ActivityType.settingsChanged,
                            descriptionAr: val
                                ? 'تفعيل استقبال طلبات الأخصائيين'
                                : 'إيقاف استقبال طلبات الأخصائيين',
                            descriptionEn: val
                                ? 'Enabled therapist applications'
                                : 'Disabled therapist applications',
                            targetId: 'system_settings/config',
                          );
                        },
                      ),
                      loading: () => const SizedBox.shrink(),
                      error: (_, __) => const SizedBox.shrink(),
                    );
                  },
                ),
                _buildTextSetting(
                  title: s.supportEmailSetting,
                  subtitle: s.supportEmailDesc,
                  value: _contactEmail,
                  icon: Icons.email_outlined,
                  textColor: textColor,
                  onEdit: () => _editStringSetting(
                    s.supportEmailSetting,
                    'contact_email',
                    _contactEmail,
                  ),
                ),
                _buildRotationIntervalSetting(textColor),

                const SizedBox(height: 32),

                // ── Home Screen Cards Visibility (Instant Toggle) ──
                HomeCardsVisibilityCard(textColor: textColor),

                const SizedBox(height: 32),

                // ── Seasonal Pre-Splash Section ──
                SeasonalSplashSettingsCard(textColor: textColor),

                const SizedBox(height: 32),

                // ── Landing Hero Section ──
                _buildLandingHeroSection(textColor),

                const SizedBox(height: 32),

                // ── Revenue Split Section ──
                _buildSectionTitle(AppStrings.adminRevenueSplit, textColor),
                const SizedBox(height: 4),
                Text(
                  AppStrings.adminRevenueSplitDesc,
                  style: TextStyle(
                    color: textColor.withValues(alpha: 0.4),
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 16),
                Consumer(
                  builder: (context, ref, child) {
                    final settingsAsync = ref.watch(systemSettingsProvider);
                    return settingsAsync.when(
                      data: (settings) =>
                          _buildRevenueSplitTile(settings, textColor),
                      loading: () => const SizedBox.shrink(),
                      error: (_, __) => const SizedBox.shrink(),
                    );
                  },
                ),

                const SizedBox(height: 32),

                // ── API Keys Section ──
                _buildSectionTitle(s.apiKeysTitle, textColor),
                const SizedBox(height: 4),
                Text(
                  s.apiKeysSubtitle,
                  style: TextStyle(
                    color: textColor.withValues(alpha: 0.4),
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: (isOwner ? AppColors.primary : Colors.amber)
                        .withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: (isOwner ? AppColors.primary : Colors.amber)
                          .withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        isOwner
                            ? Icons.verified_user_outlined
                            : Icons.lock_outline_rounded,
                        size: 18,
                        color: isOwner
                            ? AppColors.primary
                            : Colors.amber.shade800,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          isOwner
                              ? (isAr
                                  ? 'حماية المالك مفعّلة: المفاتيح السرية مخفية افتراضياً، وأي كشف أو تعديل يُسجَّل فوراً في سجل التدقيق الإداري.'
                                  : 'Owner Security Active: Secret keys are masked by default; every reveal or update is recorded in the Admin Audit Log.')
                              : (isAr
                                  ? 'عرض وتعديل المفاتيح السرية مقصور على حساب المالك فقط (تظهر حالة التهيئة والأحرف الأخيرة للقراءة فقط).'
                                  : 'Viewing and editing secret keys is restricted to Owner accounts (masked status only).'),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: textColor.withValues(alpha: 0.85),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                _buildApiKeyField(
                  label: s.geminiApiKey,
                  description: s.geminiApiKeyDesc,
                  controller: _geminiController,
                  fieldId: 'gemini',
                  secretKeyName: 'gemini_api_key',
                  icon: Icons.auto_awesome_rounded,
                  iconColor: const Color(0xFF4285F4),
                  textColor: textColor,
                ),
                const SizedBox(height: 8),
                AdminAiModelCard(
                  isOwner: isOwner,
                  currentUserUid: ref.watch(currentUserProvider)?.uid,
                ),
                const SizedBox(height: 16),
                _buildApiKeyField(
                  label: s.zegoAppId,
                  description: s.zegoAppIdDesc,
                  controller: _zegoAppIdController,
                  fieldId: 'zego_id',
                  icon: Icons.videocam_rounded,
                  iconColor: const Color(0xFF0055FF),
                  textColor: textColor,
                  isNumeric: true,
                ),
                _buildApiKeyField(
                  label: s.zegoAppSign,
                  description: s.zegoAppSignDesc,
                  controller: _zegoAppSignController,
                  fieldId: 'zego_sign',
                  icon: Icons.verified_user_rounded,
                  iconColor: const Color(0xFF0055FF),
                  textColor: textColor,
                ),
                _buildApiKeyField(
                  label: s.zegoToken,
                  description: s.zegoTokenDesc,
                  controller: _zegoTokenController,
                  fieldId: 'zego_token',
                  icon: Icons.token_rounded,
                  iconColor: const Color(0xFF0055FF),
                  textColor: textColor,
                ),
                // Server-side Mobile FCM status banner (Admin SDK handles Android/iOS push;
                // the optional VAPID key below is strictly for Web browser push).
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: GlassCard(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(7),
                          decoration: BoxDecoration(
                            color: Colors.green.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(
                            Icons.cloud_done_rounded,
                            color: Colors.green,
                            size: 18,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isAr
                                    ? 'إشعارات الهاتف (FCM Mobile — Android / iOS)'
                                    : 'Mobile Push (FCM — Android / iOS)',
                                style: TextStyle(
                                  color: textColor,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13.5,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                isAr
                                    ? 'مهيأ تلقائياً عبر Firebase Admin SDK في Cloud Functions (لا يحتاج مفتاح VAPID؛ مفتاح VAPID أدناه خاص بمتصفح الويب فقط).'
                                    : 'Configured automatically via Firebase Admin SDK in Cloud Functions (VAPID key below is optional for Web push only).',
                                style: TextStyle(
                                  color: textColor.withValues(alpha: 0.55),
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.green.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            s.apiKeyConfigured,
                            style: TextStyle(
                              color: Colors.green.shade400,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                _buildApiKeyField(
                  label: s.fcmVapidKey,
                  description: s.fcmVapidKeyDesc,
                  controller: _fcmVapidController,
                  fieldId: 'fcm_vapid',
                  icon: Icons.notifications_active_rounded,
                  iconColor: const Color(0xFFFFA000),
                  textColor: textColor,
                ),
                _buildApiKeyField(
                  label: s.paypalClientId,
                  description: s.paypalClientIdDesc,
                  controller: _paypalClientIdController,
                  fieldId: 'paypal_client_id',
                  secretKeyName: 'paypal_client_id',
                  icon: Icons.account_balance_wallet_rounded,
                  iconColor: const Color(0xFF003087),
                  textColor: textColor,
                ),
                _buildApiKeyField(
                  label: s.paypalSecret,
                  description: s.paypalSecretDesc,
                  controller: _paypalSecretController,
                  fieldId: 'paypal_secret',
                  secretKeyName: 'paypal_secret',
                  icon: Icons.key_rounded,
                  iconColor: const Color(0xFF003087),
                  textColor: textColor,
                ),
                _buildApiKeyField(
                  label: s.freemiusSecretKey,
                  description: s.freemiusSecretKeyDesc,
                  controller: _freemiusSecretKeyController,
                  fieldId: 'freemius_secret_key',
                  secretKeyName: 'freemius_secret_key',
                  icon: Icons.key_rounded,
                  iconColor: const Color(0xFF8A4FFF),
                  textColor: textColor,
                ),
                _buildApiKeyField(
                  label: s.freemiusBearerToken,
                  description: s.freemiusBearerTokenDesc,
                  controller: _freemiusBearerTokenController,
                  fieldId: 'freemius_bearer_token',
                  secretKeyName: 'freemius_bearer_token',
                  icon: Icons.token_rounded,
                  iconColor: const Color(0xFF8A4FFF),
                  textColor: textColor,
                ),
                _buildApiKeyField(
                  label: s.freemiusProductId,
                  description: s.freemiusProductIdDesc,
                  controller: _freemiusProductIdController,
                  fieldId: 'freemius_product_id',
                  secretKeyName: 'freemius_product_id',
                  icon: Icons.inventory_2_rounded,
                  iconColor: const Color(0xFF8A4FFF),
                  textColor: textColor,
                  isNumeric: true,
                ),

                const SizedBox(height: 16),

                // Save button
                AnimatedOpacity(
                  opacity: _apiKeysDirty ? 1.0 : 0.4,
                  duration: const Duration(milliseconds: 200),
                  child: GlassCard(
                    padding: EdgeInsets.zero,
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(20),
                        onTap: _apiKeysDirty && !_apiKeysLoading
                            ? _saveApiKeys
                            : null,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: 16,
                            horizontal: 24,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              if (_apiKeysLoading)
                                const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: AppColors.primary,
                                  ),
                                )
                              else
                                Icon(
                                  Icons.save_rounded,
                                  color: _apiKeysDirty
                                      ? AppColors.primary
                                      : textColor.withValues(alpha: 0.3),
                                  size: 20,
                                ),
                              const SizedBox(width: 10),
                              Text(
                                s.saveAllKeys,
                                style: TextStyle(
                                  color: _apiKeysDirty
                                      ? AppColors.primary
                                      : textColor.withValues(alpha: 0.3),
                                  fontWeight: FontWeight.w600,
                                  fontSize: 15,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 40),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Live Payment Gateways Health Card ─────────────────────────────────

  Widget _buildPaymentGatewayHealthCard(bool isAr, Color textColor) {
    final paypal = _gatewayHealth?['paypal'] is Map
        ? Map<String, dynamic>.from(
            (_gatewayHealth!['paypal'] as Map).map(
              (k, v) => MapEntry(k.toString(), v),
            ),
          )
        : null;
    final freemius = _gatewayHealth?['freemius'] is Map
        ? Map<String, dynamic>.from(
            (_gatewayHealth!['freemius'] as Map).map(
              (k, v) => MapEntry(k.toString(), v),
            ),
          )
        : null;

    Color statusColor(String? status) {
      switch (status) {
        case 'live':
          return AppColors.statusSuccess;
        case 'sandbox':
          return AppColors.statusWarning;
        case 'misconfigured':
          return AppColors.statusDanger;
        default:
          return Colors.grey;
      }
    }

    String sourceLabel(String? source) {
      switch (source) {
        case 'firestore':
          return isAr ? 'المصدر: إعدادات لوحة التحكم' : 'Source: Admin Settings';
        case 'functions_config':
          return isAr
              ? 'المصدر: متغيرات الخادم (Cloud Functions)'
              : 'Source: Server Env (Cloud Functions)';
        case 'partial':
          return isAr ? 'تهيئة غير مكتملة' : 'Partial configuration';
        default:
          return isAr ? 'غير مرتبط بعد' : 'Not configured yet';
      }
    }

    Widget gatewayRow({
      required String name,
      required IconData icon,
      required Color brandColor,
      required Map<String, dynamic>? info,
      bool showOAuth = false,
    }) {
      final status = info?['status'] as String? ?? 'not_configured';
      final color = statusColor(status);
      final label = isAr
          ? (info?['labelAr'] as String? ?? 'غير مهيأ')
          : (info?['labelEn'] as String? ?? 'Not Configured');
      final source = info?['source'] as String?;
      final oauthChecked = info?['oauthChecked'] == true;
      final oauthOk = info?['oauthOk'] == true;
      final oauthErr = info?['oauthError'] as String?;

      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: textColor.withValues(alpha: 0.03),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: brandColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: brandColor, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: TextStyle(
                      color: textColor,
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    sourceLabel(source),
                    style: TextStyle(
                      color: textColor.withValues(alpha: 0.55),
                      fontSize: 11.5,
                    ),
                  ),
                  if (showOAuth && oauthChecked) ...[
                    const SizedBox(height: 4),
                    Text(
                      oauthOk
                          ? (isAr
                              ? '✓ تم التحقق المباشر من اتصال OAuth بنجاح'
                              : '✓ Live OAuth handshake succeeded')
                          : (isAr
                              ? '✕ فشل التحقق المباشر ($oauthErr)'
                              : '✕ Live OAuth check failed ($oauthErr)'),
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: oauthOk
                            ? AppColors.statusSuccess
                            : AppColors.statusDanger,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(99),
              ),
              child: Text(
                label,
                style: TextStyle(
                  color: color,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: _buildSectionTitle(
                isAr
                    ? 'حالة بوابات الدفع المباشرة'
                    : 'Live Payment Gateways Health',
                textColor,
              ),
            ),
            OutlinedButton.icon(
              onPressed: (_gatewayHealthLoading || _gatewayHealthVerifying)
                  ? null
                  : () => _loadGatewayHealth(verifyLive: true),
              icon: _gatewayHealthVerifying
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.wifi_tethering_rounded, size: 16),
              label: Text(
                isAr ? 'فحص الاتصال الآن' : 'Test Live Connection',
                style: const TextStyle(fontSize: 12),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          isAr
              ? 'فحص فوري لجاهزية بوابات الدفع (PayPal وFreemius) على الخادم الفعلي بدون كشف أي مفاتيح سرية.'
              : 'Real-time server-side health check for PayPal and Freemius without exposing secret credentials.',
          style: TextStyle(
            color: textColor.withValues(alpha: 0.5),
            fontSize: 12,
          ),
        ),
        const SizedBox(height: 12),
        GlassCard(
          padding: const EdgeInsets.all(16),
          child: _gatewayHealthLoading && _gatewayHealth == null
              ? const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Center(
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.primary,
                    ),
                  ),
                )
              : Column(
                  children: [
                    gatewayRow(
                      name: 'PayPal',
                      icon: Icons.account_balance_wallet_rounded,
                      brandColor: const Color(0xFF003087),
                      info: paypal,
                      showOAuth: true,
                    ),
                    const SizedBox(height: 10),
                    gatewayRow(
                      name: isAr
                          ? 'Freemius (بطاقات الدفع)'
                          : 'Freemius (Card Checkout)',
                      icon: Icons.credit_card_rounded,
                      brandColor: const Color(0xFF8A4FFF),
                      info: freemius,
                    ),
                    if (_gatewayHealthError != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        isAr
                            ? 'تعذر فحص حالة الخادم حالياً: $_gatewayHealthError'
                            : 'Could not reach gateway health endpoint: $_gatewayHealthError',
                        style: const TextStyle(
                          color: AppColors.statusDanger,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ],
                ),
        ),
      ],
    );
  }

  // ── App Gates section ─────────────────────────────────────────────────

  Widget _buildAppGatesSection(S s, Color textColor) {
    final isAr = ref.watch(languageProvider).language == AppLanguage.arabic;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionTitle(s.appGatesSectionTitle, textColor),
        const SizedBox(height: 6),
        Text(
          s.appGatesSectionWarning,
          style: TextStyle(
            color: Colors.orange.shade700,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 16),

        // Maintenance toggle
        _buildSwitchTile(
          title: s.maintenanceMode,
          subtitle: s.maintenanceModeDesc,
          value: _maintenanceMode,
          icon: Icons.construction_rounded,
          color: Colors.orange,
          textColor: textColor,
          onChanged: (val) async {
            if (val) {
              if (!mounted) return;
              final confirmed = await confirmImmediateImpactToggle(
                context,
                titleAr: s.maintenanceEnableConfirmTitle,
                titleEn: s.maintenanceEnableConfirmTitle,
                impactAr: s.maintenanceEnableConfirmBody,
                impactEn: s.maintenanceEnableConfirmBody,
                enabling: true,
                isAr: isAr,
                highRisk: true,
              );
              if (!confirmed) return;
            } else {
              if (!mounted) return;
              final confirmedOff = await confirmImmediateImpactToggle(
                context,
                titleAr: 'إيقاف وضع الصيانة وإعادة فتح التطبيق',
                titleEn: 'Disable Maintenance Mode',
                impactAr:
                    'سيتم فتح التطبيق فوراً لجميع المستخدمين بعد إيقاف وضع الصيانة.',
                impactEn:
                    'The app will reopen immediately for all users once maintenance mode is disabled.',
                enabling: false,
                isAr: isAr,
              );
              if (!confirmedOff || !mounted) return;
              // Offer to notify users.
              final notify = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: Text(s.maintenanceEndedTitle),
                  content: Text(s.notifyAllOnMaintenanceEnd),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: Text(s.cancel),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: Text(s.yes),
                    ),
                  ],
                ),
              );
              if (notify == true) {
                try {
                  await FirebaseFirestore.instance
                      .collection('system_settings')
                      .doc('config')
                      .set({
                    'maintenance_notify_pending': true,
                  }, SetOptions(merge: true));
                } catch (e) {
                  debugPrint('Failed to set notify flag: $e');
                }
              }
            }
            if (!mounted) return;
            setState(() => _maintenanceMode = val);
            await _saveSetting('maintenance_mode', val);
          },
        ),

        // Min app version tile
        _buildTextSetting(
          title: s.minimumAppVersion,
          subtitle: s.minimumAppVersionDesc,
          value: _minAppVersion,
          icon: Icons.mobile_friendly_rounded,
          textColor: textColor,
          onEdit: () => _editMinAppVersion(s),
        ),

        // Payment test-mode toggle — routes card (Freemius) checkout to the
        // sandbox so the live gateway can be verified without real charges.
        _buildSwitchTile(
          title: s.paymentTestMode,
          subtitle: s.paymentTestModeDesc,
          value: _paymentTestMode,
          icon: Icons.science_rounded,
          color: Colors.deepPurple,
          textColor: textColor,
          onChanged: (val) async {
            if (!mounted) return;
            final confirmed = await confirmImmediateImpactToggle(
              context,
              titleAr: val
                  ? s.paymentTestEnableConfirmTitle
                  : 'إيقاف وضع الدفع التجريبي (التحويل للإنتاج)',
              titleEn: val
                  ? s.paymentTestEnableConfirmTitle
                  : 'Disable Payment Test Mode (Go Live)',
              impactAr: val
                  ? s.paymentTestEnableConfirmBody
                  : 'سيتم تفعيل الخصم الحقيقي للبطاقات فوراً لجميع المستخدمين.',
              impactEn: val
                  ? s.paymentTestEnableConfirmBody
                  : 'Live card charges will be enabled immediately for all users.',
              enabling: val,
              isAr: isAr,
              highRisk: true,
            );
            if (!confirmed || !mounted) return;
            setState(() => _paymentTestMode = val);
            await _saveSetting('payment_test_mode', val);
          },
        ),

        // PayPal visibility toggle — show/hide the PayPal option in the app's
        // payment-method screen without an app release.
        _buildSwitchTile(
          title: s.paypalVisibility,
          subtitle: s.paypalVisibilityDesc,
          value: _paypalEnabled,
          icon: Icons.account_balance_wallet_rounded,
          color: const Color(0xFF003087),
          textColor: textColor,
          onChanged: (val) async {
            if (!mounted) return;
            final confirmed = await confirmImmediateImpactToggle(
              context,
              titleAr: val
                  ? 'إظهار الدفع عبر PayPal للمستخدمين'
                  : 'إخفاء الدفع عبر PayPal من التطبيق',
              titleEn: val
                  ? 'Enable PayPal Payment Option'
                  : 'Hide PayPal Payment Option',
              impactAr: val
                  ? 'سيظهر خيار PayPal في شاشة الدفع داخل التطبيق فوراً.'
                  : 'سيختفي خيار PayPal من شاشة الدفع في التطبيق فوراً.',
              impactEn: val
                  ? 'PayPal will appear immediately in the app checkout screen.'
                  : 'PayPal will be hidden immediately from app checkout.',
              enabling: val,
              isAr: isAr,
              highRisk: val,
            );
            if (!confirmed || !mounted) return;
            setState(() => _paypalEnabled = val);
            await _saveSetting('payment_paypal_enabled', val);
          },
        ),

        // Google Pay / Apple Pay visibility toggle — show/hide the native
        // wallet option in the app's payment-method screen without an app
        // release. Off by default.
        _buildSwitchTile(
          title: s.googlePayVisibility,
          subtitle: s.googlePayVisibilityDesc,
          value: _googlePayEnabled,
          icon: Icons.account_balance_wallet_outlined,
          color: const Color(0xFF4285F4),
          textColor: textColor,
          onChanged: (val) async {
            if (!mounted) return;
            final confirmed = await confirmImmediateImpactToggle(
              context,
              titleAr: val
                  ? 'تفعيل Google Pay / Apple Pay في التطبيق'
                  : 'إخفاء Google Pay / Apple Pay من التطبيق',
              titleEn: val
                  ? 'Enable Google Pay / Apple Pay'
                  : 'Hide Google Pay / Apple Pay',
              impactAr: val
                  ? 'سيظهر خيار المحفظة الرقمية في شاشة الدفع فوراً.'
                  : 'سيختفي خيار المحفظة الرقمية من شاشة الدفع فوراً.',
              impactEn: val
                  ? 'Digital wallet checkout will appear immediately in the app.'
                  : 'Digital wallet checkout will be hidden immediately.',
              enabling: val,
              isAr: isAr,
            );
            if (!confirmed || !mounted) return;
            setState(() => _googlePayEnabled = val);
            await _saveSetting('payment_google_pay_enabled', val);
          },
        ),
      ],
    );
  }

  // ── Min App Version editor (Fix #1) ───────────────────────────────────

  Future<void> _editMinAppVersion(S s) async {
    final formKey = GlobalKey<FormState>();
    final controller = TextEditingController(text: _minAppVersion);
    final semverRe = RegExp(r'^\d+\.\d+\.\d+$');

    final newVersion = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surfaceCurve,
        title: Text(s.minimumAppVersion),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_currentPublishedVersion.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    '${s.currentPublishedVersion}: $_currentPublishedVersion',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.green.shade600,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              TextFormField(
                controller: controller,
                autofocus: true,
                keyboardType: TextInputType.text,
                decoration: InputDecoration(
                  labelText: s.minimumAppVersion,
                  hintText: '1.2.3',
                  border: const OutlineInputBorder(),
                ),
                validator: (v) {
                  if (v == null || !semverRe.hasMatch(v.trim())) {
                    return s.minVersionInvalid;
                  }
                  return null;
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(s.cancel),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.pop(ctx, controller.text.trim());
              }
            },
            child: Text(s.save, style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (newVersion == null || newVersion == _minAppVersion) return;

    // Determine if this is a version bump past current published version.
    // Only bump past current published requires a confirm dialog.
    final needsConfirm = _currentPublishedVersion.isNotEmpty &&
        compareSemver(newVersion, _currentPublishedVersion) > 0;

    if (needsConfirm) {
      if (!mounted) return;
      final confirmed = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          title: Text(s.minVersionConfirmTitle),
          content: Text(s.minVersionConfirmBody),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(s.cancel),
            ),
            TextButton(
              style: TextButton.styleFrom(foregroundColor: Colors.red),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(s.confirm),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }

    if (!mounted) return;
    setState(() => _minAppVersion = newVersion);
    await _saveSetting('min_app_version', newVersion);

    // Offer to push a "new update available" notification to all users.
    // The force-update gate enforces the version on next launch; this
    // broadcast actively tells users an update is waiting.
    if (!mounted) return;
    final notify = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.notifyUpdateTitle),
        content: Text(s.notifyUpdatePrompt),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(s.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(s.confirm),
          ),
        ],
      ),
    );
    if (notify != true) return;
    try {
      await AdminChatService().broadcastNotificationToAllUsers(
        title: s.notifyUpdateTitle,
        body: s.notifyUpdateBody,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.notifyUpdateSent)),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${s.error}: $e')),
      );
    }
  }

  // ── Builders ──────────────────────────────────────────────────────────

  Widget _buildSectionTitle(String title, Color textColor) {
    return Text(
      title.toUpperCase(),
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.bold,
        color: textColor.withValues(alpha: 0.4),
        letterSpacing: 1.2,
      ),
    );
  }

  Widget _buildSwitchTile({
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
    required IconData icon,
    required Color color,
    required Color textColor,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: GlassCard(
        child: SwitchListTile(
          value: value,
          onChanged: onChanged,
          activeThumbColor: color,
          secondary: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          title: Text(
            title,
            style: TextStyle(
              color: textColor,
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
          subtitle: Text(
            subtitle,
            style: TextStyle(
              color: textColor.withValues(alpha: 0.5),
              fontSize: 12,
            ),
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 8,
          ),
        ),
      ),
    );
  }

  /// Preset cadences offered for the "اخترنا لك" rotation, in minutes.
  static const List<int> _kRotationPresets = [1, 5, 10, 30, 60, 360, 1440];

  static String _rotationLabel(int minutes) {
    if (minutes < 60) return 'كل $minutes دقيقة';
    if (minutes < 1440) {
      final hours = minutes ~/ 60;
      return hours == 1 ? 'كل ساعة' : 'كل $hours ساعات';
    }
    final days = minutes ~/ 1440;
    return days == 1 ? 'كل 24 ساعة' : 'كل $days أيام';
  }

  /// Lets the owner retune how often the home "اخترنا لك" row re-draws,
  /// without an app release. Reads and writes
  /// `system_settings/config.recommendation_rotation_minutes`.
  Widget _buildRotationIntervalSetting(Color textColor) {
    return Consumer(
      builder: (context, ref, child) {
        final settings = ref.watch(systemSettingsProvider).valueOrNull;
        // Mirror the app's own fallback so the tile never shows a blank while
        // the settings doc is still loading.
        final minutes = settings?.recommendationRotationMinutes ?? 10;

        return _buildTextSetting(
          title: 'تبديل "اخترنا لك"',
          subtitle: 'كم مرة تتغير بطاقات المقترحات في الصفحة الرئيسية',
          value: _rotationLabel(minutes),
          icon: Icons.shuffle_rounded,
          textColor: textColor,
          onEdit: () => _pickRotationInterval(ref, minutes),
        );
      },
    );
  }

  Future<void> _pickRotationInterval(WidgetRef ref, int current) async {
    final picked = await showDialog<int>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('تبديل بطاقات "اخترنا لك"'),
        children: [
          for (final minutes in _kRotationPresets)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, minutes),
              child: Row(
                children: [
                  Icon(
                    minutes == current
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                    size: 20,
                    color: minutes == current
                        ? AppColors.primary
                        : AppColors.textMuted,
                  ),
                  const SizedBox(width: 12),
                  Text(_rotationLabel(minutes)),
                ],
              ),
            ),
        ],
      ),
    );
    if (picked == null || picked == current || !mounted) return;

    await ref
        .read(systemSettingsProvider.notifier)
        .updateSetting('recommendation_rotation_minutes', picked);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('تم ضبط التبديل: ${_rotationLabel(picked)}')),
    );
  }

  Widget _buildTextSetting({
    required String title,
    required String subtitle,
    required String value,
    required IconData icon,
    required Color textColor,
    required VoidCallback onEdit,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: GlassCard(
        child: ListTile(
          onTap: onEdit,
          leading: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: AppColors.primary, size: 20),
          ),
          title: Text(
            title,
            style: TextStyle(
              color: textColor,
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                subtitle,
                style: TextStyle(
                  color: textColor.withValues(alpha: 0.5),
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                value,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: AppColors.primary.withValues(alpha: 0.8),
                  fontSize: 14,
                ),
              ),
            ],
          ),
          trailing: Icon(
            Icons.edit_outlined,
            color: textColor.withValues(alpha: 0.2),
            size: 18,
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 12,
          ),
        ),
      ),
    );
  }

  Widget _buildApiKeyField({
    required String label,
    required String description,
    required TextEditingController controller,
    required String fieldId,
    required IconData icon,
    required Color iconColor,
    required Color textColor,
    String? secretKeyName,
    bool isNumeric = false,
  }) {
    final lang = ref.watch(languageProvider).language;
    final isAr = lang == AppLanguage.arabic;
    final s = S(lang);
    final isSecret = secretKeyName != null;
    final isOwner = ref.watch(isOwnerAdminProvider) || _isOwnerFromServer;
    final canEdit = !isSecret || isOwner;
    final isRevealed = _revealedFields.contains(fieldId);
    final isRevealing = _revealingFields.contains(fieldId);
    final meta = isSecret ? _secretKeyMeta[secretKeyName] : null;
    final hasValue =
        (meta?['configured'] == true) || controller.text.trim().isNotEmpty;
    final source = meta?['source'] as String?;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GlassCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header row: icon + label + status badge
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: iconColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icon, color: iconColor, size: 18),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              label,
                              style: TextStyle(
                                color: textColor,
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                              ),
                            ),
                          ),
                          if (isSecret) ...[
                            const SizedBox(width: 6),
                            Icon(
                              Icons.lock_outline_rounded,
                              size: 13,
                              color: isOwner
                                  ? AppColors.primary
                                  : Colors.amber.shade700,
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        source == 'functions_config'
                            ? '$description • ${isAr ? 'مُهيأ عبر متغيرات الخادم' : 'Set via Cloud Functions config'}'
                            : description,
                        style: TextStyle(
                          color: textColor.withValues(alpha: 0.45),
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                // Status indicator
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: hasValue
                        ? Colors.green.withValues(alpha: 0.1)
                        : Colors.orange.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    hasValue ? s.apiKeyConfigured : s.apiKeyNotConfigured,
                    style: TextStyle(
                      color: hasValue
                          ? Colors.green.shade400
                          : Colors.orange.shade400,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            // Input field
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: controller,
                    enabled: canEdit,
                    readOnly: !canEdit,
                    obscureText: !isRevealed && !isNumeric && !controller.text.startsWith('••••'),
                    onChanged: (_) => _markDirty(),
                    keyboardType: isNumeric
                        ? TextInputType.number
                        : TextInputType.text,
                    style: TextStyle(
                      color: canEdit
                          ? textColor
                          : textColor.withValues(alpha: 0.55),
                      fontSize: 13,
                      fontFamily: 'monospace',
                      letterSpacing:
                          isRevealed || isNumeric || controller.text.startsWith('••••')
                              ? 0
                              : 2,
                    ),
                    decoration: InputDecoration(
                      hintText: !canEdit
                          ? (isAr ? 'مخفي — للمالك فقط' : 'Hidden — Owner only')
                          : (isNumeric ? '0' : 'sk-...'),
                      hintStyle: TextStyle(
                        color: textColor.withValues(alpha: 0.25),
                        fontSize: 13,
                        fontFamily: 'monospace',
                      ),
                      filled: true,
                      fillColor: textColor.withValues(alpha: 0.04),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(
                          color: textColor.withValues(alpha: 0.08),
                        ),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(
                          color: textColor.withValues(alpha: 0.08),
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(
                          color: iconColor.withValues(alpha: 0.5),
                        ),
                      ),
                    ),
                  ),
                ),
                if (!isNumeric && canEdit) ...[
                  const SizedBox(width: 8),
                  // Reveal/hide toggle (Owner-only for secret keys)
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: isRevealing
                          ? null
                          : () => _toggleSecretReveal(fieldId, secretKeyName),
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: textColor.withValues(alpha: 0.04),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: textColor.withValues(alpha: 0.08),
                          ),
                        ),
                        child: isRevealing
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Icon(
                                isRevealed
                                    ? Icons.visibility_off_rounded
                                    : Icons.visibility_rounded,
                                size: 18,
                                color: textColor.withValues(alpha: 0.5),
                              ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ── Landing-page hero media upload ──────────────────────────────────────
  Future<void> _pickAndUploadHero({required bool isVideo}) async {
    setState(() {
      if (isVideo) {
        _heroVideoUploading = true;
      } else {
        _heroPosterUploading = true;
      }
      _heroUploadProgress = 0;
    });
    try {
      final picker = ImagePicker();
      final XFile? picked = isVideo
          ? await picker.pickVideo(source: ImageSource.gallery)
          : await picker.pickImage(
              source: ImageSource.gallery,
              maxWidth: 1920,
              imageQuality: 85,
            );
      if (picked == null) {
        if (mounted) {
          setState(() {
            _heroVideoUploading = false;
            _heroPosterUploading = false;
          });
        }
        return;
      }
      final ts = DateTime.now().millisecondsSinceEpoch;
      final ext = picked.name.contains('.')
          ? picked.name.split('.').last.toLowerCase()
          : (isVideo ? 'mp4' : 'jpg');
      final kind = isVideo ? 'video' : 'poster';
      final contentType = isVideo ? 'video/$ext' : 'image/$ext';
      final ref = FirebaseStorage.instance.ref('landing/hero_${kind}_$ts.$ext');
      final bytes = await picked.readAsBytes();
      final task = ref.putData(bytes, SettableMetadata(contentType: contentType));
      task.snapshotEvents.listen((s) {
        if (!mounted) return;
        if (s.totalBytes > 0) {
          setState(() => _heroUploadProgress = s.bytesTransferred / s.totalBytes);
        }
      });
      final snapshot = await task;
      final url = await snapshot.ref.getDownloadURL();
      if (!mounted) return;
      setState(() {
        if (isVideo) {
          _heroVideoUrl = url;
          _heroVideoUploading = false;
        } else {
          _heroPosterUrl = url;
          _heroPosterUploading = false;
        }
        _heroUploadProgress = 0;
      });
      await _saveSetting(
        isVideo ? 'landing_hero_video_url' : 'landing_hero_poster_url',
        url,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _heroVideoUploading = false;
        _heroPosterUploading = false;
      });
      final s = S(ref.read(languageProvider).language);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${s.settingsSaveFailed}: $e'),
          backgroundColor: Colors.red.shade700,
        ),
      );
    }
  }

  Future<void> _clearHero({required bool isVideo}) async {
    setState(() {
      if (isVideo) {
        _heroVideoUrl = '';
      } else {
        _heroPosterUrl = '';
      }
    });
    await _saveSetting(
      isVideo ? 'landing_hero_video_url' : 'landing_hero_poster_url',
      '',
    );
  }

  Widget _buildLandingHeroSection(Color textColor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionTitle('فيديو الصفحة الرئيسية · Landing Hero', textColor),
        const SizedBox(height: 4),
        Text(
          'الفيديو الذي يظهر في خلفية أعلى الموقع (sanadtherapy.com). '
          'إذا لم يُرفع فيديو يظهر تصميم متدرّج بدلاً منه.',
          style: TextStyle(color: textColor.withValues(alpha: 0.4), fontSize: 12),
        ),
        const SizedBox(height: 16),
        _buildHeroMediaTile(
          label: 'فيديو الخلفية (Hero video)',
          url: _heroVideoUrl,
          uploading: _heroVideoUploading,
          isVideo: true,
          textColor: textColor,
        ),
        const SizedBox(height: 12),
        _buildHeroMediaTile(
          label: 'صورة الغلاف (Poster — اختياري)',
          url: _heroPosterUrl,
          uploading: _heroPosterUploading,
          isVideo: false,
          textColor: textColor,
        ),
      ],
    );
  }

  Widget _buildHeroMediaTile({
    required String label,
    required String url,
    required bool uploading,
    required bool isVideo,
    required Color textColor,
  }) {
    final hasMedia = url.startsWith('http');
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: textColor.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: textColor.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isVideo ? Icons.movie_creation_rounded : Icons.image_rounded,
                color: AppColors.primary,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(color: textColor, fontWeight: FontWeight.w600),
                ),
              ),
              if (hasMedia)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.green.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'مرفوع',
                    style: TextStyle(color: Colors.green, fontSize: 11),
                  ),
                ),
            ],
          ),
          if (hasMedia) ...[
            const SizedBox(height: 8),
            Text(
              url,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: textColor.withValues(alpha: 0.5), fontSize: 11),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              ElevatedButton.icon(
                onPressed: uploading ? null : () => _pickAndUploadHero(isVideo: isVideo),
                icon: uploading
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Icon(hasMedia ? Icons.refresh_rounded : Icons.upload_rounded, size: 18),
                label: Text(uploading ? 'جارٍ الرفع…' : (hasMedia ? 'استبدال' : 'رفع')),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                ),
              ),
              if (hasMedia && !uploading) ...[
                const SizedBox(width: 8),
                TextButton.icon(
                  onPressed: () => _clearHero(isVideo: isVideo),
                  icon: const Icon(Icons.delete_outline_rounded, size: 18, color: AppColors.error),
                  label: const Text('حذف', style: TextStyle(color: AppColors.error)),
                ),
              ],
            ],
          ),
          if (uploading && _heroUploadProgress > 0) ...[
            const SizedBox(height: 8),
            LinearProgressIndicator(value: _heroUploadProgress, color: AppColors.primary),
          ],
        ],
      ),
    );
  }

  Future<void> _editStringSetting(
    String title,
    String dbKey,
    String currentValue,
  ) async {
    final controller = TextEditingController(text: currentValue);
    final s = S(ref.read(languageProvider).language);

    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surfaceCurve,
        title: Text('${s.editTitle} $title'),
        content: TextField(
          controller: controller,
          decoration: InputDecoration(
            labelText: title,
            border: const OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(s.cancel),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, controller.text),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
            child: Text(s.save, style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (result != null && result.isNotEmpty && result != currentValue) {
      if (dbKey == 'contact_email') {
        setState(() => _contactEmail = result);
      }
      _saveSetting(dbKey, result);
    }
  }
}
