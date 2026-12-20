import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import 'admin_ai_model_sections.dart';
import 'admin_ai_model_types.dart';

export 'admin_ai_model_types.dart';

/// Spec 022 Admin Settings card for centralized Gemini model selection and
/// live server-side connection diagnostics (`testAiConnection`).
class AdminAiModelCard extends StatefulWidget {
  final bool isOwner;
  final String? currentUserUid;
  final FirebaseFirestore? firestore;
  final FirebaseFunctions? functions;

  /// Optional test / preview overrides (avoids hitting live Firebase in tests).
  final Future<Map<String, dynamic>?> Function()? loadConfigOverride;
  final Future<void> Function(Map<String, dynamic> payload)? saveConfigOverride;
  final Future<Map<String, dynamic>> Function()? testConnectionOverride;
  final AdminAiProbeResult? initialProbeResult;
  final bool? initialConfigured;
  final Duration slowHintDelay;
  final Duration probeTimeout;

  const AdminAiModelCard({
    super.key,
    required this.isOwner,
    this.currentUserUid,
    this.firestore,
    this.functions,
    this.loadConfigOverride,
    this.saveConfigOverride,
    this.testConnectionOverride,
    this.initialProbeResult,
    this.initialConfigured,
    this.slowHintDelay = const Duration(seconds: 3),
    this.probeTimeout = const Duration(seconds: 15),
  });

  @override
  State<AdminAiModelCard> createState() => _AdminAiModelCardState();
}

class _AdminAiModelCardState extends State<AdminAiModelCard> {
  static final Set<String> _allowedIds =
      kAllowedGeminiModels.map((m) => m.id).toSet();

  bool _loadingConfig = true;
  bool _savingConfig = false;
  bool _testingConnection = false;
  bool _showSlowHint = false;
  bool _configuredInDb = false;

  String _primaryModel = kDefaultPrimaryGeminiModel;
  String _fallbackModel = kDefaultFallbackGeminiModel;
  String _classifierModel = kDefaultClassifierGeminiModel;
  String _savedPrimaryModel = kDefaultPrimaryGeminiModel;
  String _savedFallbackModel = kDefaultFallbackGeminiModel;

  AdminAiProbeResult? _probeResult;
  Timer? _slowTimer;

  bool get _hasUnsavedChanges =>
      _primaryModel != _savedPrimaryModel ||
      _fallbackModel != _savedFallbackModel;

  @override
  void initState() {
    super.initState();
    _probeResult = widget.initialProbeResult;
    if (widget.initialConfigured != null) {
      _configuredInDb = widget.initialConfigured!;
    }
    _loadConfig();
  }

  @override
  void dispose() {
    _slowTimer?.cancel();
    super.dispose();
  }

  String _sanitizeModel(dynamic raw, String fallback) {
    final s = (raw is String) ? raw.trim() : '';
    return _allowedIds.contains(s) ? s : fallback;
  }

  Future<void> _loadConfig() async {
    setState(() => _loadingConfig = true);
    try {
      Map<String, dynamic>? data;
      if (widget.loadConfigOverride != null) {
        data = await widget.loadConfigOverride!();
      } else {
        final db = widget.firestore ?? FirebaseFirestore.instance;
        final doc =
            await db.collection('system_settings').doc('ai_config').get();
        data = doc.exists ? doc.data() : null;
      }

      if (!mounted) return;
      if (data != null) {
        final primary =
            _sanitizeModel(data['primary_model'], kDefaultPrimaryGeminiModel);
        final fallback =
            _sanitizeModel(data['fallback_model'], kDefaultFallbackGeminiModel);
        final classifier = _sanitizeModel(
          data['classifier_model'],
          kDefaultClassifierGeminiModel,
        );
        setState(() {
          _configuredInDb = true;
          _primaryModel = primary;
          _fallbackModel = fallback;
          _classifierModel = classifier;
          _savedPrimaryModel = primary;
          _savedFallbackModel = fallback;
          _loadingConfig = false;
        });
      } else {
        setState(() {
          _configuredInDb = widget.initialConfigured ?? false;
          _primaryModel = kDefaultPrimaryGeminiModel;
          _fallbackModel = kDefaultFallbackGeminiModel;
          _classifierModel = kDefaultClassifierGeminiModel;
          _savedPrimaryModel = kDefaultPrimaryGeminiModel;
          _savedFallbackModel = kDefaultFallbackGeminiModel;
          _loadingConfig = false;
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _configuredInDb = widget.initialConfigured ?? false;
        _loadingConfig = false;
      });
    }
  }

  Future<void> _saveConfig() async {
    if (!widget.isOwner || _savingConfig) return;
    setState(() => _savingConfig = true);
    try {
      final payload = <String, dynamic>{
        'provider': 'gemini',
        'primary_model': _primaryModel,
        'fallback_model': _fallbackModel,
        'classifier_model': _classifierModel,
        if (widget.currentUserUid != null) 'updated_by': widget.currentUserUid,
      };

      if (widget.saveConfigOverride != null) {
        await widget.saveConfigOverride!(payload);
      } else {
        final db = widget.firestore ?? FirebaseFirestore.instance;
        await db.collection('system_settings').doc('ai_config').set(
          {
            ...payload,
            'updated_at': FieldValue.serverTimestamp(),
          },
          SetOptions(merge: true),
        );
      }

      if (!mounted) return;
      setState(() {
        _configuredInDb = true;
        _savedPrimaryModel = _primaryModel;
        _savedFallbackModel = _fallbackModel;
      });
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(
          content: Text(
            'تم حفظ إعدادات نموذج الذكاء الاصطناعي بنجاح',
            style: TextStyle(letterSpacing: 0),
          ),
          backgroundColor: Color(0xFF0F766E),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: const Text(
            'تعذر حفظ إعدادات الذكاء الاصطناعي. تحقق من صلاحيات المالك ثم أعد المحاولة.',
            style: TextStyle(letterSpacing: 0),
          ),
          backgroundColor: Colors.red.shade700,
        ),
      );
    } finally {
      if (mounted) setState(() => _savingConfig = false);
    }
  }

  Future<void> _runConnectionTest() async {
    if (_testingConnection) return;

    setState(() {
      _testingConnection = true;
      _showSlowHint = false;
    });

    _slowTimer?.cancel();
    _slowTimer = Timer(widget.slowHintDelay, () {
      if (mounted && _testingConnection) {
        setState(() => _showSlowHint = true);
      }
    });

    try {
      Map<String, dynamic> rawMap;
      if (widget.testConnectionOverride != null) {
        rawMap = await widget.testConnectionOverride!().timeout(
          widget.probeTimeout,
        );
      } else {
        final fns = widget.functions ??
            FirebaseFunctions.instanceFor(region: 'us-central1');
        final callable = fns.httpsCallable(
          'testAiConnection',
          options: HttpsCallableOptions(timeout: widget.probeTimeout),
        );
        final res = await callable.call().timeout(widget.probeTimeout);
        final data = res.data;
        if (data is Map) {
          rawMap = Map<String, dynamic>.from(
            data.map((k, v) => MapEntry(k.toString(), v)),
          );
        } else {
          rawMap = const {'ok': false, 'errorCode': 'unknown'};
        }
      }

      if (!mounted) return;
      setState(() {
        _probeResult = AdminAiProbeResult.fromMap(rawMap);
      });
    } on TimeoutException {
      if (!mounted) return;
      setState(() {
        _probeResult = AdminAiProbeResult(
          ok: false,
          activeModel: null,
          fallbackUsed: false,
          latencyMs: widget.probeTimeout.inMilliseconds,
          checkedAt: DateTime.now().toUtc().toIso8601String(),
          errorCode: 'timeout',
          arabicMessage: arabicMessageForAiErrorCode('timeout'),
        );
      });
    } on FirebaseFunctionsException catch (e) {
      if (!mounted) return;
      final details = e.details;
      final detailCode = details is Map ? details['errorCode'] as String? : null;
      final mappedCode = detailCode ??
          (e.code == 'resource-exhausted'
              ? 'quota_exceeded'
              : e.code == 'deadline-exceeded'
                  ? 'timeout'
                  : e.code == 'failed-precondition'
                      ? 'missing_api_key'
                      : 'unknown');
      setState(() {
        _probeResult = AdminAiProbeResult(
          ok: false,
          activeModel: null,
          fallbackUsed: false,
          latencyMs: 0,
          checkedAt: DateTime.now().toUtc().toIso8601String(),
          errorCode: mappedCode,
          arabicMessage: arabicMessageForAiErrorCode(mappedCode),
        );
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _probeResult = AdminAiProbeResult(
          ok: false,
          activeModel: null,
          fallbackUsed: false,
          latencyMs: 0,
          checkedAt: DateTime.now().toUtc().toIso8601String(),
          errorCode: 'unknown',
          arabicMessage: arabicMessageForAiErrorCode('unknown'),
        );
      });
    } finally {
      _slowTimer?.cancel();
      if (mounted) {
        setState(() {
          _testingConnection = false;
          _showSlowHint = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? const Color(0xFF151B2B) : Colors.white;
    final surfaceAlt =
        isDark ? const Color(0xFF1E273B) : const Color(0xFFF8FAFC);
    final border = isDark ? const Color(0xFF2E3744) : const Color(0xFFE2E8F0);
    final textPrimary = isDark ? Colors.white : const Color(0xFF0F172A);
    final textSecondary =
        isDark ? const Color(0xFF94A3B8) : const Color(0xFF475569);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        key: const ValueKey('admin_ai_model_card'),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildHeader(isDark, textPrimary, textSecondary),
            const SizedBox(height: 14),
            if (_loadingConfig)
              AdminAiConfigLoadingBox(
                surfaceAlt: surfaceAlt,
                border: border,
                textSecondary: textSecondary,
              )
            else ...[
              AdminAiModelDropdownField(
                dropdownKey: const ValueKey('admin_ai_primary_dropdown'),
                label: 'النموذج الأساسي (Primary)',
                value: _primaryModel,
                isOwner: widget.isOwner,
                onChanged: widget.isOwner
                    ? (val) {
                        if (val != null) setState(() => _primaryModel = val);
                      }
                    : null,
                isDark: isDark,
                surfaceAlt: surfaceAlt,
                border: border,
                textPrimary: textPrimary,
                textSecondary: textSecondary,
              ),
              const SizedBox(height: 10),
              AdminAiModelDropdownField(
                dropdownKey: const ValueKey('admin_ai_fallback_dropdown'),
                label: 'النموذج الاحتياطي (Fallback)',
                value: _fallbackModel,
                isOwner: widget.isOwner,
                onChanged: widget.isOwner
                    ? (val) {
                        if (val != null) setState(() => _fallbackModel = val);
                      }
                    : null,
                isDark: isDark,
                surfaceAlt: surfaceAlt,
                border: border,
                textPrimary: textPrimary,
                textSecondary: textSecondary,
              ),
              const SizedBox(height: 14),
              _buildActionsRow(isDark, border),
              const SizedBox(height: 12),
              AdminAiDiagnosticBanner(
                isDark: isDark,
                testingConnection: _testingConnection,
                showSlowHint: _showSlowHint,
                configuredInDb: _configuredInDb,
                primaryModel: _primaryModel,
                probeResult: _probeResult,
                onRetry: _runConnectionTest,
              ),
              const SizedBox(height: 12),
              _buildProviderScopeNote(surfaceAlt, border, textSecondary),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(bool isDark, Color textPrimary, Color textSecondary) {
    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            Icons.auto_awesome_rounded,
            color: isDark ? const Color(0xFF5EEAD4) : AppColors.primary,
            size: 20,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'إعدادات الذكاء الاصطناعي',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0,
                  color: textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'اختر نموذج الذكاء الاصطناعي وتحقّق من جاهزية الاتصال قبل النشر',
                style: TextStyle(
                  fontSize: 11.5,
                  letterSpacing: 0,
                  color: textSecondary,
                ),
              ),
            ],
          ),
        ),
        if (!widget.isOwner)
          Container(
            key: const ValueKey('admin_ai_owner_only_badge'),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xFF8B5CF6)
                  .withValues(alpha: isDark ? 0.22 : 0.12),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: const Color(0xFF8B5CF6).withValues(alpha: 0.35),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.lock_outline_rounded,
                  size: 13,
                  color: isDark
                      ? const Color(0xFFC4B5FD)
                      : const Color(0xFF6D28D9),
                ),
                const SizedBox(width: 4),
                Text(
                  'متاح للمالك فقط',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0,
                    color: isDark
                        ? const Color(0xFFC4B5FD)
                        : const Color(0xFF6D28D9),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildActionsRow(bool isDark, Color border) {
    return Row(
      children: [
        Expanded(
          child: SizedBox(
            height: 44,
            child: ElevatedButton.icon(
              key: const ValueKey('admin_ai_test_button'),
              onPressed: _testingConnection ? null : _runConnectionTest,
              icon: _testingConnection
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.bolt_rounded, size: 18),
              label: Text(
                _testingConnection
                    ? 'جاري فحص الاتصال...'
                    : 'اختبار الاتصال الآن',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                disabledBackgroundColor:
                    AppColors.primary.withValues(alpha: 0.65),
                disabledForegroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Tooltip(
          message: widget.isOwner ? 'حفظ اختيار النماذج' : 'متاح للمالك فقط',
          child: SizedBox(
            height: 44,
            child: OutlinedButton(
              key: const ValueKey('admin_ai_save_button'),
              onPressed: (widget.isOwner && !_savingConfig && _hasUnsavedChanges)
                  ? _saveConfig
                  : null,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(76, 44),
                foregroundColor:
                    isDark ? const Color(0xFF5EEAD4) : AppColors.primary,
                side: BorderSide(
                  color: (widget.isOwner && _hasUnsavedChanges)
                      ? (isDark ? const Color(0xFF5EEAD4) : AppColors.primary)
                      : border,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: _savingConfig
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text(
                      'حفظ',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0,
                      ),
                    ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildProviderScopeNote(
    Color surfaceAlt,
    Color border,
    Color textSecondary,
  ) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: surfaceAlt,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: border),
      ),
      child: Row(
        children: [
          Icon(Icons.info_outline_rounded, size: 16, color: textSecondary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'المزوّد الحالي: Gemini فقط · التبديل إلى OpenAI أو Claude ضمن اتفاقية منفصلة للمرحلة الثانية.',
              style: TextStyle(
                fontSize: 11,
                letterSpacing: 0,
                color: textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
