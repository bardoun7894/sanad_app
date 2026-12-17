import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../../../core/l10n/language_provider.dart';
import '../../../core/providers/system_settings_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../models/activity_log.dart';
import '../providers/activity_log_provider.dart';
import 'immediate_impact_confirm_dialog.dart';
import 'seasonal_splash_preview_dialog.dart';

/// Admin settings card to configure the remote Seasonal Pre-Splash Screen
/// (شاشة الترحيب الموسمية) without requiring an app store update.
///
/// Writes directly to `system_settings/config` and uploads images to
/// Firebase Storage `seasonal_splash/`.
class SeasonalSplashSettingsCard extends ConsumerStatefulWidget {
  final Color textColor;

  const SeasonalSplashSettingsCard({super.key, required this.textColor});

  @override
  ConsumerState<SeasonalSplashSettingsCard> createState() =>
      _SeasonalSplashSettingsCardState();
}

class _SeasonalSplashSettingsCardState
    extends ConsumerState<SeasonalSplashSettingsCard> {
  bool _loaded = false;
  bool _saving = false;
  bool _uploading = false;
  double _uploadProgress = 0;

  bool _enabled = false;
  String _imageUrl = '';
  final _titleController = TextEditingController();
  int _durationSeconds = 3;
  DateTime? _startAt;
  DateTime? _endAt;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('system_settings')
          .doc('config')
          .get();
      if (!mounted) return;
      if (doc.exists && doc.data() != null) {
        final s = SystemSettings.fromMap(doc.data()!);
        setState(() {
          _enabled = s.seasonalSplashEnabled;
          _imageUrl = s.seasonalSplashImageUrl;
          _titleController.text = s.seasonalSplashTitle;
          _durationSeconds = s.seasonalSplashDurationSeconds;
          _startAt = s.seasonalSplashStartAt;
          _endAt = s.seasonalSplashEndAt;
          _loaded = true;
        });
      } else {
        setState(() => _loaded = true);
      }
    } catch (e) {
      debugPrint('Failed to load seasonal splash settings: $e');
      if (mounted) setState(() => _loaded = true);
    }
  }

  Future<void> _saveAll({bool showToast = true}) async {
    final isAr = ref.read(languageProvider).language == AppLanguage.arabic;
    if (_startAt != null && _endAt != null && _endAt!.isBefore(_startAt!)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAr
                ? 'تاريخ الانتهاء يجب أن يكون بعد تاريخ البداية'
                : 'End date must be after start date',
          ),
          backgroundColor: Colors.red.shade700,
        ),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      await FirebaseFirestore.instance
          .collection('system_settings')
          .doc('config')
          .set({
            'seasonal_splash_enabled': _enabled,
            'seasonal_splash_image_url': _imageUrl.trim(),
            'seasonal_splash_title': _titleController.text.trim(),
            'seasonal_splash_duration_seconds': _durationSeconds.clamp(
              SystemSettings.kMinSeasonalSplashSeconds,
              SystemSettings.kMaxSeasonalSplashSeconds,
            ),
            'seasonal_splash_start_at': _startAt != null
                ? Timestamp.fromDate(_startAt!)
                : FieldValue.delete(),
            'seasonal_splash_end_at': _endAt != null
                ? Timestamp.fromDate(_endAt!)
                : FieldValue.delete(),
            'seasonal_splash_updated_at': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));

      if (!mounted) return;
      if (showToast) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isAr
                  ? 'تم حفظ إعدادات شاشة الترحيب الموسمية — ستظهر فوراً بدون تحديث للتطبيق'
                  : 'Seasonal splash saved — applies immediately without an app update',
            ),
            backgroundColor: AppColors.primary,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(isAr ? 'فشل الحفظ: $e' : 'Save failed: $e'),
          backgroundColor: Colors.red.shade700,
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _pickAndUploadImage() async {
    final isAr = ref.read(languageProvider).language == AppLanguage.arabic;
    setState(() {
      _uploading = true;
      _uploadProgress = 0;
    });
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1440,
        imageQuality: 90,
      );
      if (picked == null) {
        if (mounted) setState(() => _uploading = false);
        return;
      }

      final ts = DateTime.now().millisecondsSinceEpoch;
      final ext = picked.name.contains('.')
          ? picked.name.split('.').last.toLowerCase()
          : 'jpg';
      final normalizedExt = (ext == 'png' || ext == 'webp' || ext == 'gif')
          ? ext
          : 'jpeg';
      final contentType = 'image/$normalizedExt';

      final storageRef = FirebaseStorage.instance.ref(
        'seasonal_splash/seasonal_$ts.$ext',
      );
      final bytes = await picked.readAsBytes();
      final task = storageRef.putData(
        bytes,
        SettableMetadata(contentType: contentType),
      );
      task.snapshotEvents.listen((snap) {
        if (!mounted) return;
        if (snap.totalBytes > 0) {
          setState(
            () => _uploadProgress = snap.bytesTransferred / snap.totalBytes,
          );
        }
      });
      final snap = await task;
      final url = await snap.ref.getDownloadURL();
      if (!mounted) return;
      setState(() {
        _imageUrl = url;
        _uploading = false;
        _uploadProgress = 0;
      });
      await _saveAll(showToast: true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _uploading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(isAr ? 'فشل رفع الصورة: $e' : 'Upload failed: $e'),
          backgroundColor: Colors.red.shade700,
        ),
      );
    }
  }

  Future<void> _removeImage() async {
    setState(() {
      _imageUrl = '';
      _enabled = false;
    });
    await _saveAll(showToast: true);
  }

  Future<void> _pickDate({required bool isStart}) async {
    final now = DateTime.now();
    final initial = (isStart ? _startAt : _endAt) ?? now;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 5),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (isStart) {
        _startAt = DateTime(picked.year, picked.month, picked.day, 0, 0, 0);
      } else {
        _endAt = DateTime(picked.year, picked.month, picked.day, 23, 59, 59);
      }
    });
  }

  void _showPreview(bool isAr) {
    showSeasonalSplashPreviewDialog(
      context,
      imageUrl: _imageUrl,
      title: _titleController.text.trim(),
      durationSeconds: _durationSeconds,
      isAr: isAr,
    );
  }

  ({String label, Color color}) _statusInfo(bool isAr) {
    final now = DateTime.now();
    if (!_enabled || _imageUrl.isEmpty) {
      return (
        label: isAr ? 'غير مفعل' : 'Inactive',
        color: Colors.grey,
      );
    }
    if (_startAt != null && now.isBefore(_startAt!)) {
      return (
        label: isAr ? 'مجدول' : 'Scheduled',
        color: Colors.orange,
      );
    }
    if (_endAt != null && now.isAfter(_endAt!)) {
      return (
        label: isAr ? 'منتهي' : 'Expired',
        color: Colors.redAccent,
      );
    }
    return (
      label: isAr ? 'نشط الآن' : 'Active Now',
      color: AppColors.statusSuccess,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isAr = ref.watch(languageProvider).language == AppLanguage.arabic;
    final textColor = widget.textColor;
    final status = _statusInfo(isAr);
    final hasImage = _imageUrl.startsWith('http');
    final df = DateFormat('yyyy-MM-dd');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isAr
                        ? 'شاشة الترحيب الموسمية · Seasonal Pre-Splash'
                        : 'Seasonal Welcome Screen · Pre-Splash',
                    style: TextStyle(
                      color: textColor,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    isAr
                        ? 'تظهر لمدة 2–5 ثوانٍ قبل شاشة السبلاش المعتادة في المناسبات والأعياد (رمضان، العيد...) ويتم تفعيلها وإلغاؤها فورياً بدون تحديث للتطبيق.'
                        : 'Displays for 2–5s before the regular splash screen for holidays & occasions. Toggles live without an app update.',
                    style: TextStyle(
                      color: textColor.withValues(alpha: 0.55),
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: status.color.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: status.color.withValues(alpha: 0.4)),
              ),
              child: Text(
                status.label,
                style: TextStyle(
                  color: status.color,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: textColor.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: textColor.withValues(alpha: 0.1)),
          ),
          child: !_loaded
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        isAr
                            ? 'تفعيل شاشة الترحيب الموسمية'
                            : 'Enable Seasonal Pre-Splash',
                        style: TextStyle(
                          color: textColor,
                          fontWeight: FontWeight.w600,
                          fontSize: 14.5,
                        ),
                      ),
                      subtitle: Text(
                        isAr
                            ? 'عند الإلغاء يبدأ التطبيق مباشرة بشاشة السبلاش الثابتة'
                            : 'When off, the app launches directly into the regular splash',
                        style: TextStyle(
                          color: textColor.withValues(alpha: 0.55),
                          fontSize: 12,
                        ),
                      ),
                      value: _enabled,
                      activeThumbColor: AppColors.primary,
                      onChanged: (v) async {
                        final confirmed = await confirmImmediateImpactToggle(
                          context,
                          titleAr: v
                              ? 'تأكيد تفعيل شاشة الترحيب الموسمية'
                              : 'تأكيد إيقاف شاشة الترحيب الموسمية',
                          titleEn: v
                              ? 'Confirm Enabling Seasonal Splash'
                              : 'Confirm Disabling Seasonal Splash',
                          impactAr: v
                              ? 'ستظهر شاشة الترحيب الموسمية فور فتح التطبيق لجميع المستخدمين.'
                              : 'سيتم إيقاف شاشة الترحيب الموسمية فوراً عند فتح التطبيق.',
                          impactEn: v
                              ? 'The seasonal splash screen will show on app launch for all users.'
                              : 'The seasonal splash screen will be disabled immediately.',
                          enabling: v,
                          isAr: isAr,
                        );
                        if (!confirmed || !mounted) return;
                        setState(() => _enabled = v);
                        await _saveAll(showToast: true);
                        await ref.read(activityLogServiceProvider).logAdminAction(
                          type: ActivityType.settingsChanged,
                          targetId: 'seasonal_splash_enabled',
                          descriptionAr: v
                              ? 'فعّل شاشة الترحيب الموسمية'
                              : 'أوقف شاشة الترحيب الموسمية',
                          descriptionEn: v
                              ? 'Enabled seasonal pre-splash screen'
                              : 'Disabled seasonal pre-splash screen',
                          metadata: {'key': 'seasonal_splash_enabled', 'value': v},
                        );
                      },
                    ),
                    const Divider(height: 24),
                    SeasonalSplashImageSection(
                      imageUrl: _imageUrl,
                      hasImage: hasImage,
                      uploading: _uploading,
                      uploadProgress: _uploadProgress,
                      saving: _saving,
                      isAr: isAr,
                      textColor: textColor,
                      titleController: _titleController,
                      onPickAndUpload: _pickAndUploadImage,
                      onPreview: () => _showPreview(isAr),
                      onRemove: _removeImage,
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              isAr ? 'مدة الظهور:' : 'Duration:',
                              style: TextStyle(
                                color: textColor,
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(width: 8),
                            SegmentedButton<int>(
                              segments: [2, 3, 4, 5]
                                  .map(
                                    (sec) => ButtonSegment<int>(
                                      value: sec,
                                      label: Text(
                                        isAr ? '$sec ث' : '${sec}s',
                                      ),
                                    ),
                                  )
                                  .toList(),
                              selected: {_durationSeconds},
                              onSelectionChanged: (set) {
                                setState(() => _durationSeconds = set.first);
                              },
                            ),
                          ],
                        ),
                        SeasonalSplashDateChip(
                          label: isAr ? 'تاريخ البداية' : 'Start Date',
                          value: _startAt != null ? df.format(_startAt!) : null,
                          textColor: textColor,
                          onPick: () => _pickDate(isStart: true),
                          onClear: _startAt != null
                              ? () => setState(() => _startAt = null)
                              : null,
                        ),
                        SeasonalSplashDateChip(
                          label: isAr ? 'تاريخ الانتهاء' : 'End Date',
                          value: _endAt != null ? df.format(_endAt!) : null,
                          textColor: textColor,
                          onPick: () => _pickDate(isStart: false),
                          onClear: _endAt != null
                              ? () => setState(() => _endAt = null)
                              : null,
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: ElevatedButton.icon(
                        onPressed: _saving ? null : () => _saveAll(),
                        icon: _saving
                            ? const SizedBox(
                                width: 15,
                                height: 15,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.save_rounded, size: 18),
                        label: Text(
                          isAr
                              ? 'حفظ إعدادات الترحيب الموسمي'
                              : 'Save Seasonal Splash',
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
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
