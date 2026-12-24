import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:go_router/go_router.dart';
import '../../../core/l10n/language_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/responsive.dart';

import '../../../core/widgets/glass_card.dart';
import '../../../core/widgets/skeuomorphic_button.dart';
import '../../therapist_portal/models/therapist_profile.dart';
import '../../reviews/models/review.dart';
import '../../reviews/providers/review_provider.dart';
import '../../reviews/repositories/review_repository.dart';
import '../providers/admin_therapist_provider.dart';
import '../widgets/therapist_form_dialog.dart';
import '../../auth/providers/auth_provider.dart';
import '../../therapists/providers/therapist_assignment_provider.dart';

/// Fallback loader for `/admin/therapists/detail?id=...` and
/// `/admin/therapists/:therapistId` when GoRouter `state.extra` is absent
/// (for example after a Flutter Web browser refresh or deep link).
class TherapistDetailLoaderScreen extends ConsumerStatefulWidget {
  final String therapistId;

  const TherapistDetailLoaderScreen({super.key, required this.therapistId});

  @override
  ConsumerState<TherapistDetailLoaderScreen> createState() =>
      _TherapistDetailLoaderScreenState();
}

class _TherapistDetailLoaderScreenState
    extends ConsumerState<TherapistDetailLoaderScreen> {
  Future<TherapistProfile?>? _future;

  @override
  void initState() {
    super.initState();
    _future = _loadTherapist();
  }

  Future<TherapistProfile?> _loadTherapist() async {
    final id = widget.therapistId.trim();
    if (id.isEmpty) return null;

    final cached = ref.read(adminTherapistProvider).therapists;
    for (final t in cached) {
      if (t.id == id) return t;
    }

    final doc = await FirebaseFirestore.instance
        .collection('therapists')
        .doc(id)
        .get()
        .timeout(const Duration(seconds: 20));
    if (!doc.exists) return null;
    return TherapistProfile.fromFirestore(doc);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark
        ? AppColors.adminBackground
        : AppColors.backgroundLight;
    final isAr = ref.watch(languageProvider).language == AppLanguage.arabic;
    final textColor =
        Theme.of(context).textTheme.bodyLarge?.color ?? AppColors.textPrimary;

    if (widget.therapistId.trim().isEmpty) {
      return Scaffold(
        backgroundColor: bgColor,
        appBar: AppBar(
          title: Text(
            isAr ? 'تفاصيل الأخصائي' : 'Therapist Detail',
            style: TextStyle(color: textColor, fontWeight: FontWeight.w700),
          ),
          foregroundColor: textColor,
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: BackButton(
            color: textColor,
            onPressed: () => context.go('/admin/therapists'),
          ),
        ),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.person_search_outlined, size: 48),
              const SizedBox(height: 12),
              Text(
                isAr
                    ? 'لم يتم تحديد الأخصائي — اختر أخصائياً من القائمة.'
                    : 'No therapist selected — choose one from the list.',
                style: TextStyle(color: textColor),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => context.go('/admin/therapists'),
                child: Text(isAr ? 'العودة لقائمة الأخصائيين' : 'Back to Therapists'),
              ),
            ],
          ),
        ),
      );
    }

    return FutureBuilder<TherapistProfile?>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Scaffold(
            backgroundColor: bgColor,
            body: const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            ),
          );
        }
        if (snapshot.hasError) {
          return Scaffold(
            backgroundColor: bgColor,
            appBar: AppBar(
              title: Text(
                isAr ? 'تفاصيل الأخصائي' : 'Therapist Detail',
                style: TextStyle(color: textColor, fontWeight: FontWeight.w700),
              ),
              foregroundColor: textColor,
              backgroundColor: Colors.transparent,
              elevation: 0,
              leading: BackButton(
                color: textColor,
                onPressed: () => context.go('/admin/therapists'),
              ),
            ),
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.error_outline, size: 44, color: AppColors.error),
                  const SizedBox(height: 12),
                  Text(
                    isAr
                        ? 'تعذر تحميل بيانات الأخصائي'
                        : 'Failed to load therapist profile',
                    style: TextStyle(color: textColor),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: () => setState(() => _future = _loadTherapist()),
                    child: Text(isAr ? 'إعادة المحاولة' : 'Retry'),
                  ),
                ],
              ),
            ),
          );
        }
        final therapist = snapshot.data;
        if (therapist == null) {
          return Scaffold(
            backgroundColor: bgColor,
            appBar: AppBar(
              title: Text(
                isAr ? 'تفاصيل الأخصائي' : 'Therapist Detail',
                style: TextStyle(color: textColor, fontWeight: FontWeight.w700),
              ),
              foregroundColor: textColor,
              backgroundColor: Colors.transparent,
              elevation: 0,
              leading: BackButton(
                color: textColor,
                onPressed: () => context.go('/admin/therapists'),
              ),
            ),
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.person_off_outlined, size: 44),
                  const SizedBox(height: 12),
                  Text(
                    isAr ? 'الأخصائي غير موجود' : 'Therapist not found',
                    style: TextStyle(color: textColor),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: () => context.go('/admin/therapists'),
                    child: Text(isAr ? 'العودة لقائمة الأخصائيين' : 'Back to Therapists'),
                  ),
                ],
              ),
            ),
          );
        }
        return TherapistDetailScreen(therapist: therapist);
      },
    );
  }
}

class TherapistDetailScreen extends ConsumerStatefulWidget {
  final TherapistProfile therapist;

  const TherapistDetailScreen({super.key, required this.therapist});

  @override
  ConsumerState<TherapistDetailScreen> createState() =>
      _TherapistDetailScreenState();
}

class _TherapistDetailScreenState extends ConsumerState<TherapistDetailScreen> {
  final _rejectionController = TextEditingController();
  bool _isProcessing = false;

  void _handleApprove() async {
    final isAr = ref.read(languageProvider).language == AppLanguage.arabic;
    setState(() => _isProcessing = true);
    try {
      final authState = ref.read(authProvider);
      final adminId = authState.user?.uid ?? 'unknown';
      await ref
          .read(adminTherapistProvider.notifier)
          .approveTherapist(widget.therapist.id, adminId);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isAr ? 'تعذر اعتماد الأخصائي: $e' : 'Error approving: $e',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  /// Migrates the therapists doc to the Firebase Auth uid for its email.
  ///
  /// Calls the linkTherapistToAuth Cloud Function. Without this, an
  /// admin-created therapist row has a random Firestore doc ID that does
  /// not equal the therapist's auth.uid, so users.assigned_therapist_id
  /// pointers never match the portal's authUid query and the therapist
  /// sees nothing.
  void _handleLinkToAuth() async {
    final isAr = ref.read(languageProvider).language == AppLanguage.arabic;
    setState(() => _isProcessing = true);
    try {
      final fn = FirebaseFunctions.instanceFor(region: 'us-central1')
          .httpsCallable('linkTherapistToAuth');
      final result = await fn.call<Map<String, dynamic>>({
        'therapistDocId': widget.therapist.id,
      });
      final data = Map<String, dynamic>.from(result.data);
      if (!mounted) return;
      if (data['alreadyLinked'] == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isAr
                  ? 'الحساب مرتبط بالفعل بحساب المصادقة.'
                  : 'Already linked to its auth account.',
            ),
            backgroundColor: AppColors.statusInfo,
            behavior: SnackBarBehavior.floating,
          ),
        );
      } else {
        final rewrote = data['rewroteAssignments'] ?? 0;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isAr
                  ? 'تم الربط بنجاح. تم تحديث $rewrote تعييناً للأخصائي.'
                  : 'Linked. Rewrote $rewrote assigned_therapist_id pointers.',
            ),
            backgroundColor: AppColors.statusSuccess,
            behavior: SnackBarBehavior.floating,
          ),
        );
        Navigator.pop(context); // doc ID changed; force user back to list
      }
    } on FirebaseFunctionsException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isAr
                  ? 'فشل الربط: ${e.message ?? e.code}'
                  : 'Link failed: ${e.message ?? e.code}',
            ),
            backgroundColor: AppColors.statusDanger,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(isAr ? 'فشل الربط: $e' : 'Link failed: $e'),
            backgroundColor: AppColors.statusDanger,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  void _showRejectDialog() {
    final isAr = ref.read(languageProvider).language == AppLanguage.arabic;
    showDialog(
      context: context,
      builder: (dialogContext) {
        final isDark = Theme.of(dialogContext).brightness == Brightness.dark;
        return AlertDialog(
          backgroundColor: isDark ? AppColors.adminSurface : Colors.white,
          title: Text(isAr ? 'رفض الأخصائي' : 'Reject Therapist'),
          content: TextField(
            controller: _rejectionController,
            decoration: InputDecoration(
              hintText: isAr
                  ? 'اكتب سبب الرفض...'
                  : 'Enter reason for rejection...',
            ),
            maxLines: 3,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(isAr ? 'إلغاء' : 'Cancel'),
            ),
            TextButton(
              onPressed: () => _handleReject(),
              child: Text(
                isAr ? 'رفض' : 'Reject',
                style: const TextStyle(color: Colors.red),
              ),
            ),
          ],
        );
      },
    );
  }

  void _handleReject() async {
    final isAr = ref.read(languageProvider).language == AppLanguage.arabic;
    final reason = _rejectionController.text.trim();
    if (reason.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAr ? 'يرجى إدخال سبب الرفض' : 'Please provide a reason',
          ),
        ),
      );
      return;
    }

    Navigator.pop(context);
    setState(() => _isProcessing = true);
    try {
      final authState = ref.read(authProvider);
      final adminId = authState.user?.uid ?? 'unknown';
      await ref
          .read(adminTherapistProvider.notifier)
          .rejectTherapist(widget.therapist.id, reason, adminId);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(isAr ? 'تعذر الرفض: $e' : 'Error rejecting: $e'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  void _showBlockUnblockDialog() {
    final isAr = ref.read(languageProvider).language == AppLanguage.arabic;
    final isCurrentlyActive = widget.therapist.isActive;
    final action = isCurrentlyActive
        ? (isAr ? 'حظر' : 'Block')
        : (isAr ? 'إلغاء الحظر' : 'Unblock');
    showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final isDark =
            Theme.of(dialogContext).brightness == Brightness.dark;
        final dialogBg = isDark ? AppColors.adminSurface : Colors.white;
        final primaryText = isDark ? Colors.white : AppColors.textPrimary;
        return AlertDialog(
          backgroundColor: dialogBg,
          title: Text(
            isAr
                ? (isCurrentlyActive
                      ? 'حظر هذا الأخصائي؟'
                      : 'إلغاء حظر هذا الأخصائي؟')
                : '$action this therapist?',
            style: TextStyle(color: primaryText),
          ),
          content: Text(
            isCurrentlyActive
                ? (isAr
                      ? 'سيمنع الحظر هذا الأخصائي من قبول حجوزات جديدة.'
                      : 'Blocking will prevent this therapist from accepting new bookings.')
                : (isAr
                      ? 'سيسمح إلغاء الحظر لهذا الأخصائي بقبول الحجوزات مجدداً.'
                      : 'Unblocking will allow this therapist to accept bookings again.'),
            style: TextStyle(color: primaryText.withValues(alpha: 0.7)),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(
                isAr ? 'إلغاء' : 'Cancel',
                style: TextStyle(color: primaryText.withValues(alpha: 0.6)),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(
                action,
                style: TextStyle(
                  color: isCurrentlyActive
                      ? AppColors.error
                      : AppColors.primary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        );
      },
    ).then((confirmed) async {
      if (confirmed != true) return;
      setState(() => _isProcessing = true);
      try {
        final adminId = ref.read(authProvider).user?.uid ?? 'unknown';
        await ref
            .read(adminTherapistProvider.notifier)
            .setTherapistActive(
              widget.therapist.id,
              !isCurrentlyActive,
              adminId,
            );
        if (mounted) Navigator.pop(context);
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error: $e')),
          );
        }
      } finally {
        if (mounted) setState(() => _isProcessing = false);
      }
    });
  }

  void _showSuspendDialog() => _showStatusActionDialog(
        title: 'Suspend this therapist?',
        body:
            'Suspension is stronger than blocking — the therapist cannot log in '
            'or accept bookings until reactivated.',
        confirmLabel: 'Suspend',
        confirmColor: Colors.orange,
        action: (adminId) => ref
            .read(adminTherapistProvider.notifier)
            .suspendTherapist(widget.therapist.id, adminId),
      );

  void _showReactivateDialog() => _showStatusActionDialog(
        title: 'Reactivate this therapist?',
        body:
            'The therapist will return to approved status and can resume bookings.',
        confirmLabel: 'Reactivate',
        confirmColor: AppColors.success,
        action: (adminId) => ref
            .read(adminTherapistProvider.notifier)
            .reactivateTherapist(widget.therapist.id, adminId),
      );

  void _showStatusActionDialog({
    required String title,
    required String body,
    required String confirmLabel,
    required Color confirmColor,
    required Future<void> Function(String adminId) action,
  }) {
    showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final isDark = Theme.of(dialogContext).brightness == Brightness.dark;
        final dialogBg = isDark ? AppColors.adminSurface : Colors.white;
        final primaryText = isDark ? Colors.white : AppColors.textPrimary;
        return AlertDialog(
          backgroundColor: dialogBg,
          title: Text(title, style: TextStyle(color: primaryText)),
          content: Text(body,
              style: TextStyle(color: primaryText.withValues(alpha: 0.7))),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text('Cancel',
                  style:
                      TextStyle(color: primaryText.withValues(alpha: 0.6))),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(
                confirmLabel,
                style: TextStyle(
                    color: confirmColor, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        );
      },
    ).then((confirmed) async {
      if (confirmed != true) return;
      setState(() => _isProcessing = true);
      try {
        final adminId = ref.read(authProvider).user?.uid ?? 'unknown';
        await action(adminId);
        if (mounted) Navigator.pop(context);
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text('Error: $e')));
        }
      } finally {
        if (mounted) setState(() => _isProcessing = false);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isAr = ref.watch(languageProvider).language == AppLanguage.arabic;
    final langCode = isAr ? 'ar' : 'en';
    final textColor = theme.textTheme.bodyLarge?.color ?? AppColors.textPrimary;
    final isMobile = AdminResponsive.isMobile(context);

    // Watch the live therapist from the provider so edits (incl. new photo)
    // reflect immediately. Fallback to the snapshot we were constructed with.
    final therapists = ref.watch(
      adminTherapistProvider.select((s) => s.therapists),
    );
    final therapist = therapists.firstWhere(
      (t) => t.id == widget.therapist.id,
      orElse: () => widget.therapist,
    );

    return Scaffold(
      backgroundColor: isDark
          ? AppColors.adminBackground
          : AppColors.backgroundLight,
      appBar: AppBar(
        title: Text(
          isAr ? 'تفاصيل الأخصائي' : 'Therapist Detail',
          style: TextStyle(color: textColor, fontWeight: FontWeight.w700),
        ),
        foregroundColor: textColor,
        iconTheme: IconThemeData(color: textColor),
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: BackButton(
          color: textColor,
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/admin/therapists');
            }
          },
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_rounded),
            tooltip: 'Edit Therapist',
            onPressed: () {
              // Capture ref/context-derived objects BEFORE opening the dialog.
              // The detail panel can be disposed while the dialog is still up,
              // so touching `ref`/`context` inside the async onSaved callback
              // throws "Cannot use ref after the widget was disposed".
              final adminId = ref.read(authProvider).user?.uid ?? '';
              final notifier =
                  ref.read(adminTherapistProvider.notifier);
              final messenger = ScaffoldMessenger.of(context);
              showDialog(
                context: context,
                builder: (dialogCtx) => TherapistFormDialog(
                  therapist: widget.therapist,
                  onSaved: (updated) async {
                    final navigator = Navigator.of(dialogCtx);
                    try {
                      await notifier.updateTherapist(updated, adminId);
                      navigator.pop();
                      messenger.showSnackBar(
                        const SnackBar(content: Text('تم حفظ التعديلات')),
                      );
                    } catch (e) {
                      messenger.showSnackBar(
                        SnackBar(content: Text('فشل الحفظ: $e')),
                      );
                    }
                  },
                ),
              );
            },
          ),
          IconButton(
            icon: Icon(
              widget.therapist.isActive
                  ? Icons.block_rounded
                  : Icons.check_circle_outline,
              color: widget.therapist.isActive ? AppColors.error : AppColors.success,
            ),
            tooltip: widget.therapist.isActive
                ? 'Block Therapist'
                : 'Unblock Therapist',
            onPressed: _isProcessing ? null : _showBlockUnblockDialog,
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert_rounded),
            tooltip: 'More actions',
            onSelected: (value) {
              if (_isProcessing) return;
              if (value == 'suspend') _showSuspendDialog();
              if (value == 'reactivate') _showReactivateDialog();
              if (value == 'link_auth') _handleLinkToAuth();
            },
            itemBuilder: (_) {
              final isSuspended = widget.therapist.approvalStatus ==
                  TherapistApprovalStatus.suspended;
              return [
                if (!isSuspended)
                  const PopupMenuItem(
                    value: 'suspend',
                    child: ListTile(
                      leading: Icon(Icons.pause_circle_outline,
                          color: Colors.orange),
                      title: Text('Suspend therapist'),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                if (isSuspended)
                  const PopupMenuItem(
                    value: 'reactivate',
                    child: ListTile(
                      leading: Icon(Icons.play_circle_outline,
                          color: Colors.green),
                      title: Text('Reactivate therapist'),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                const PopupMenuItem(
                  value: 'link_auth',
                  child: ListTile(
                    leading: Icon(Icons.link_rounded, color: Colors.blue),
                    title: Text('Link to login account'),
                    subtitle: Text(
                      'Match this row to the Firebase Auth uid for its email',
                      style: TextStyle(fontSize: 11),
                    ),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ];
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: AdminResponsive.pagePadding(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            GlassCard(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    key: ValueKey(therapist.photoUrl ?? 'no-photo'),
                    radius: 40,
                    backgroundImage:
                        (therapist.photoUrl != null &&
                            therapist.photoUrl!.isNotEmpty)
                        ? NetworkImage(therapist.photoUrl!)
                        : null,
                    child:
                        (therapist.photoUrl == null ||
                            therapist.photoUrl!.isEmpty)
                        ? Text(
                            therapist.localizedName('en').isNotEmpty
                                ? therapist
                                      .localizedName('en')[0]
                                      .toUpperCase()
                                : '?',
                            style: const TextStyle(fontSize: 24),
                          )
                        : null,
                  ),
                  SizedBox(width: isMobile ? 12 : 20),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          therapist.localizedName(langCode).isNotEmpty
                              ? therapist.localizedName(langCode)
                              : therapist.localizedName('en'),
                          style: TextStyle(
                            fontSize: isMobile ? 20 : 24,
                            fontWeight: FontWeight.bold,
                            color: textColor,
                          ),
                        ),
                        Text(
                          therapist.localizedTitle(langCode).isNotEmpty
                              ? therapist.localizedTitle(langCode)
                              : (isAr ? 'أخصائي نفسي' : 'Therapist'),
                          style: TextStyle(
                            color: textColor.withValues(alpha: 0.65),
                          ),
                        ),
                        const SizedBox(height: 8),
                        _buildStatusBadge(therapist.approvalStatus),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            LayoutBuilder(
              builder: (context, constraints) {
                final narrow = constraints.maxWidth < 900;

                final leftColumn = Column(
                  children: [
                    _buildSection(
                      isAr ? 'النبذة المهنية' : 'Professional Bio',
                      Text(
                        widget.therapist.localizedBio(langCode).isNotEmpty
                            ? widget.therapist.localizedBio(langCode)
                            : (widget.therapist.localizedBio('en').isNotEmpty
                                  ? widget.therapist.localizedBio('en')
                                  : (isAr
                                        ? 'لا توجد نبذة مضافة'
                                        : 'No bio provided')),
                        style: TextStyle(color: textColor, height: 1.5),
                      ),
                      textColor,
                    ),
                    const SizedBox(height: 24),
                    _buildSection(
                      isAr ? 'الخبرة والمؤهلات' : 'Experience & Qualifications',
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _InfoRow(
                            isAr ? 'سنوات الخبرة' : 'Years of Exp',
                            isAr
                                ? '${widget.therapist.yearsExperience} سنوات'
                                : '${widget.therapist.yearsExperience} years',
                            textColor,
                          ),
                          _InfoRow(
                            isAr ? 'المؤهلات' : 'Qualifications',
                            widget.therapist.qualifications.isNotEmpty
                                ? widget.therapist.qualifications.join('، ')
                                : (isAr ? 'غير محددة' : 'Not provided'),
                            textColor,
                          ),
                          _InfoRow(
                            isAr ? 'التخصصات' : 'Specialties',
                            widget.therapist.specialties.isNotEmpty
                                ? widget.therapist.specialties
                                      .map((s) => s.name)
                                      .join('، ')
                                : (isAr ? 'غير محددة' : 'Not provided'),
                            textColor,
                          ),
                        ],
                      ),
                      textColor,
                    ),
                  ],
                );

                final rightColumn = Column(
                  children: [
                    _buildSection(
                      isAr ? 'معلومات التواصل' : 'Contact Info',
                      Column(
                        children: [
                          _InfoRow(
                            isAr ? 'البريد الإلكتروني' : 'Email',
                            widget.therapist.email,
                            textColor,
                          ),
                          _InfoRow(
                            isAr ? 'الهاتف' : 'Phone',
                            widget.therapist.phoneNumber ??
                                (isAr ? 'غير متوفر' : 'Not provided'),
                            textColor,
                          ),
                        ],
                      ),
                      textColor,
                    ),
                    const SizedBox(height: 24),
                    _buildSection(
                      isAr
                          ? 'السعة وضغط الجلسات الأسبوعي'
                          : 'Weekly Capacity & Workload',
                      _buildCapacityCardContent(
                        therapist: therapist,
                        textColor: textColor,
                        isAr: isAr,
                      ),
                      textColor,
                    ),
                    const SizedBox(height: 24),
                    if (widget.therapist.licenseDocumentUrl != null)
                      SkeuomorphicButton(
                        onPressed: () => launchUrl(
                          Uri.parse(widget.therapist.licenseDocumentUrl!),
                        ),
                        baseColor: AppColors.primary,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.description_outlined, size: 18),
                            const SizedBox(width: 8),
                            Text(isAr ? 'عرض الترخيص' : 'View License'),
                          ],
                        ),
                      ),
                  ],
                );

                if (narrow) {
                  return Column(
                    children: [
                      leftColumn,
                      const SizedBox(height: 24),
                      rightColumn,
                    ],
                  );
                }

                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 2, child: leftColumn),
                    const SizedBox(width: 24),
                    Expanded(flex: 1, child: rightColumn),
                  ],
                );
              },
            ),

            const SizedBox(height: 48),

            // ── Assigned Users Section ─────────────────────────────
            _buildSection(
              isAr ? 'العملاء المسندون' : 'Assigned Users',
              _buildAssignedUsersSection(textColor),
              textColor,
            ),

            const SizedBox(height: 28),

            // ── Verified Reviews & Comment-Only Moderation (Spec 014) ──
            _buildSection(
              isAr
                  ? 'التقييمات الموثقة وإشراف التعليقات'
                  : 'Verified Reviews & Comment Moderation',
              _buildReviewsModerationSection(therapist, textColor, isAr),
              textColor,
            ),

            const SizedBox(height: 48),

            if (widget.therapist.approvalStatus ==
                TherapistApprovalStatus.pending)
              LayoutBuilder(
                builder: (context, constraints) {
                  final narrow = constraints.maxWidth < 640;
                  if (narrow) {
                    return Column(
                      children: [
                        SizedBox(
                          width: double.infinity,
                          child: SkeuomorphicButton(
                            onPressed: _isProcessing ? null : _handleApprove,
                            baseColor: AppColors.success,
                            child: _isProcessing
                                ? const CircularProgressIndicator(
                                    color: Colors.white,
                                  )
                                : Text(
                                    isAr
                                        ? 'اعتماد الأخصائي'
                                        : 'Approve Therapist',
                                  ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: SkeuomorphicButton(
                            onPressed: _isProcessing ? null : _showRejectDialog,
                            baseColor: AppColors.error,
                            child: Text(
                              isAr ? 'رفض الطلب' : 'Reject Application',
                            ),
                          ),
                        ),
                      ],
                    );
                  }

                  return Row(
                    children: [
                      Expanded(
                        child: SkeuomorphicButton(
                          onPressed: _isProcessing ? null : _handleApprove,
                          baseColor: AppColors.success,
                          child: _isProcessing
                              ? const CircularProgressIndicator(
                                  color: Colors.white,
                                )
                              : Text(
                                  isAr
                                      ? 'اعتماد الأخصائي'
                                      : 'Approve Therapist',
                                ),
                        ),
                      ),
                      const SizedBox(width: 24),
                      Expanded(
                        child: SkeuomorphicButton(
                          onPressed: _isProcessing ? null : _showRejectDialog,
                          baseColor: AppColors.error,
                          child: Text(
                            isAr ? 'رفض الطلب' : 'Reject Application',
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildCapacityCardContent({
    required TherapistProfile therapist,
    required Color textColor,
    required bool isAr,
  }) {
    final workloadsAsync = ref.watch(therapistWorkloadsProvider);
    final workload = workloadsAsync.valueOrNull?[therapist.id] ??
        computeTherapistWorkload(0);

    final statusColor = switch (workload.status) {
      TherapistWorkloadStatus.available => AppColors.statusSuccess,
      TherapistWorkloadStatus.busy => AppColors.statusWarning,
      TherapistWorkloadStatus.full => AppColors.statusDanger,
    };

    Future<void> adjustCapacity(int delta) async {
      final nextCap = (workload.weeklyCapacity + delta).clamp(1, 80);
      if (nextCap == workload.weeklyCapacity) return;
      final adminId = ref.read(authProvider).user?.uid ?? 'unknown';
      try {
        await ref
            .read(adminTherapistProvider.notifier)
            .updateWeeklyCapacity(therapist.id, nextCap, adminId);
        ref.invalidate(therapistWorkloadsProvider);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isAr
                  ? 'تم تحديث السعة الأسبوعية إلى $nextCap جلسة'
                  : 'Updated weekly capacity to $nextCap sessions',
            ),
            backgroundColor: AppColors.statusSuccess,
            behavior: SnackBarBehavior.floating,
          ),
        );
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isAr ? 'تعذر تحديث السعة: $e' : 'Failed to update capacity: $e',
            ),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(99),
              ),
              child: Text(
                workload.label(isAr),
                style: TextStyle(
                  color: statusColor,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Text(
              '${workload.activeSessionsThisWeek} / ${workload.weeklyCapacity} ${isAr ? "جلسة هذا الأسبوع" : "sessions / wk"}',
              style: TextStyle(
                color: textColor,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: workload.utilization.clamp(0.0, 1.0),
            minHeight: 8,
            backgroundColor: textColor.withValues(alpha: 0.1),
            color: statusColor,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          isAr
              ? 'نسبة الإشغال للأيام السبعة القادمة: ${workload.utilizationPercent}%'
              : 'Next 7-day utilization: ${workload.utilizationPercent}%',
          style: TextStyle(
            fontSize: 12,
            color: textColor.withValues(alpha: 0.7),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Text(
                isAr ? 'الحد الأسبوعي للجلسات' : 'Weekly session limit',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: textColor,
                ),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.remove_circle_outline_rounded, size: 20),
              color: AppColors.primary,
              tooltip: isAr ? 'تقليل السعة' : 'Decrease capacity',
              onPressed: () => adjustCapacity(-5),
            ),
            Text(
              '${workload.weeklyCapacity}',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: textColor,
              ),
            ),
            IconButton(
              icon: const Icon(Icons.add_circle_outline_rounded, size: 20),
              color: AppColors.primary,
              tooltip: isAr ? 'زيادة السعة' : 'Increase capacity',
              onPressed: () => adjustCapacity(5),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildAssignedUsersSection(Color textColor) {
    final therapistId = widget.therapist.id;

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .where('assigned_therapist_id', isEqualTo: therapistId)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Text('Error: ${snapshot.error}',
              style: TextStyle(color: Colors.red));
        }

        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator(strokeWidth: 2));
        }

        final users = snapshot.data!.docs;
        final assignedUsers =
            users.map((doc) {
              final data = doc.data() as Map<String, dynamic>;
              return {
                'id': doc.id,
                'name': data['name'] ?? data['display_name'] ?? 'Unknown',
              };
            }).toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (assignedUsers.isEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  'No users assigned yet',
                  style: TextStyle(
                    color: textColor.withValues(alpha: 0.6),
                    fontStyle: FontStyle.italic,
                  ),
                ),
              )
            else
              ...assignedUsers.map((u) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        Icon(Icons.person_outline,
                            size: 16, color: textColor.withValues(alpha: 0.7)),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            u['name'] as String,
                            style: TextStyle(color: textColor),
                          ),
                        ),
                        SizedBox(
                          height: 28,
                          child: OutlinedButton(
                            onPressed: () => _removeAssignment(u['id'] as String),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.red,
                              padding: const EdgeInsets.symmetric(horizontal: 8),
                              side: BorderSide(
                                color: Colors.red.withValues(alpha: 0.3),
                              ),
                            ),
                            child: const Text('Remove', style: TextStyle(fontSize: 11)),
                          ),
                        ),
                      ],
                    ),
                  )),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => _showAssignUserDialog(assignedUsers),
                icon: const Icon(Icons.person_add_outlined, size: 16),
                label: const Text('Assign to User'),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _showAssignUserDialog(List<Map<String, dynamic>> alreadyAssigned) async {
    final assignedIds = alreadyAssigned.map((u) => u['id'] as String).toList();

    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('users')
          .orderBy('created_at', descending: true)
          .limit(50)
          .get();

      final availableUsers = snapshot.docs
          .where((doc) => !assignedIds.contains(doc.id))
          .map((doc) {
            final data = doc.data();
            return {
              'id': doc.id,
              'name': data['name'] ?? data['display_name'] ?? 'Unknown',
            };
          })
          .toList();

      if (!mounted) return;

      final selected = await showDialog<String>(
        context: context,
        builder: (ctx) => SimpleDialog(
          title: const Text('Select a user to assign'),
          children: [
            if (availableUsers.isEmpty)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text('No available users'),
              )
            else
              SizedBox(
                width: double.maxFinite,
                height: 400,
                child: ListView(
                  children: availableUsers.map((u) => ListTile(
                    leading: const Icon(Icons.person_outline),
                    title: Text(u['name'] as String),
                    onTap: () => Navigator.pop(ctx, u['id']),
                  )).toList(),
                ),
              ),
          ],
        ),
      );

      if (selected != null && mounted) {
        final pickedUserId = selected;
        final userDoc = await FirebaseFirestore.instance
            .collection('users')
            .doc(pickedUserId)
            .get();
        final userData = userDoc.data() ?? {};
        final userName =
            userData['name'] as String? ??
            userData['display_name'] as String? ??
            'User';

        final currentAdmin = ref.read(authProvider).user;
        final result = await ref
            .read(therapistAssignmentProvider.notifier)
            .assignTherapist(
              userId: pickedUserId,
              therapistId: widget.therapist.id,
              therapistName: widget.therapist.localizedName('en'),
              therapistPhotoUrl: widget.therapist.photoUrl,
              actorUid: currentAdmin?.uid ?? 'admin',
              actorName:
                  currentAdmin?.displayName ?? 'Admin',
              triggeredBy: 'admin',
            );

        if (!mounted) return;
        switch (result) {
          case AssignmentSuccess():
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Assigned $userName to ${widget.therapist.localizedName('en')}',
                ),
                backgroundColor: AppColors.statusSuccess,
              ),
            );
          case AssignmentValidationError(:final reason):
            final locale = ref.read(languageProvider).language.code;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(localizeAssignmentError(reason, locale: locale)),
                backgroundColor: AppColors.error,
              ),
            );
          case AssignmentPartialSuccess():
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Assigned, but chat creation failed — will recover on first open',
                ),
                backgroundColor: Colors.amber,
              ),
            );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed: $e'), backgroundColor: AppColors.error),
        );
      }
    }
  }

  Future<void> _removeAssignment(String userId) async {
    try {
      final currentAdmin = ref.read(authProvider).user;
      final result = await ref
          .read(therapistAssignmentProvider.notifier)
          .unassignTherapist(
            userId: userId,
            actorUid: currentAdmin?.uid ?? 'admin',
            actorName: currentAdmin?.displayName ?? 'Admin',
            triggeredBy: 'admin',
          );

      if (!mounted) return;
      switch (result) {
        case AssignmentSuccess():
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Assignment removed'),
              backgroundColor: AppColors.statusSuccess,
            ),
          );
        case AssignmentValidationError(:final reason):
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed: $reason'),
              backgroundColor: AppColors.error,
            ),
          );
        case AssignmentPartialSuccess():
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Assigned, but chat creation failed — will recover on first open',
              ),
              backgroundColor: Colors.amber,
            ),
          );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  Widget _buildReviewsModerationSection(
    TherapistProfile therapist,
    Color textColor,
    bool isAr,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final reviewsAsync = ref.watch(therapistReviewsProvider(therapist.id));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Policy banner: stars are NEVER deleted; only offensive comments can be hidden with reason
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          margin: const EdgeInsets.only(bottom: 14),
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: AppColors.primary.withValues(alpha: 0.3),
            ),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.shield_outlined,
                color: AppColors.primary,
                size: 18,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  therapist.reviewCount < kMinReviewsForPublicRating
                      ? (isAr
                            ? 'جديد على سند (${therapist.reviewCount}/$kMinReviewsForPublicRating تقييمات — التقييم الرقمي مخفي عن العملاء). تقييم النجوم ثابت ولا يمكن حذفه؛ يمكن للإدارة فقط إخفاء التعليقات المسيئة مع تسجيل السبب.'
                            : 'New on Sanad (${therapist.reviewCount}/$kMinReviewsForPublicRating reviews — numeric rating hidden from patients). Star ratings are immutable and cannot be deleted; admins may only hide offensive comments with a logged reason.')
                      : (isAr
                            ? 'التقييم العام: ★ ${therapist.rating.toStringAsFixed(1)} (${therapist.reviewCount} تقييم موثق). تقييم النجوم ثابت ولا يمكن حذفه؛ يمكن للإدارة فقط إخفاء التعليقات المسيئة مع تسجيل السبب.'
                            : 'Public Rating: ★ ${therapist.rating.toStringAsFixed(1)} (${therapist.reviewCount} verified). Star ratings are immutable and cannot be deleted; admins may only hide offensive comments with a logged reason.'),
                  style: TextStyle(
                    color: textColor.withValues(alpha: 0.85),
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ),
        reviewsAsync.when(
          loading: () => const Center(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
          error: (err, _) => Text(
            isAr ? 'تعذر تحميل التقييمات: $err' : 'Could not load reviews: $err',
            style: const TextStyle(color: Colors.redAccent, fontSize: 12),
          ),
          data: (reviews) {
            if (reviews.isEmpty) {
              return Text(
                isAr
                    ? 'لا توجد تقييمات جلسات موثقة بعد.'
                    : 'No verified session reviews yet.',
                style: TextStyle(
                  color: textColor.withValues(alpha: 0.6),
                  fontStyle: FontStyle.italic,
                ),
              );
            }

            return Column(
              children: reviews.map((review) {
                return Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.04)
                        : AppColors.backgroundLight,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: review.commentHidden
                          ? Colors.amber.withValues(alpha: 0.45)
                          : (isDark
                                ? Colors.white.withValues(alpha: 0.1)
                                : AppColors.borderLight),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            review.visibleAuthorLabel(isArabic: isAr),
                            style: TextStyle(
                              color: textColor,
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: List.generate(
                              5,
                              (i) => Icon(
                                i < review.rating
                                    ? Icons.star_rounded
                                    : Icons.star_outline_rounded,
                                size: 14,
                                color: Colors.amber,
                              ),
                            ),
                          ),
                          const Spacer(),
                          Text(
                            '${isAr ? 'الحجز' : 'Booking'}: ${review.bookingId.length > 8 ? review.bookingId.substring(0, 8) : review.bookingId}',
                            style: TextStyle(
                              color: textColor.withValues(alpha: 0.5),
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                      if (review.hasComment) ...[
                        const SizedBox(height: 8),
                        Text(
                          review.comment!,
                          style: TextStyle(
                            color: review.commentHidden
                                ? textColor.withValues(alpha: 0.55)
                                : textColor.withValues(alpha: 0.9),
                            fontSize: 12.5,
                            decoration: review.commentHidden
                                ? TextDecoration.lineThrough
                                : null,
                          ),
                        ),
                      ],
                      if (review.commentHidden) ...[
                        const SizedBox(height: 6),
                        Text(
                          isAr
                              ? 'تعليق مخفي — السبب: ${review.hiddenReason ?? 'غير محدد'}'
                              : 'Hidden comment — Reason: ${review.hiddenReason ?? 'Not specified'}',
                          style: const TextStyle(
                            color: Colors.amber,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                      if (review.hasComment) ...[
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerRight,
                          child: review.commentHidden
                              ? OutlinedButton.icon(
                                  onPressed: () =>
                                      _restoreReviewComment(review.id, isAr),
                                  icon: const Icon(
                                    Icons.visibility_outlined,
                                    size: 15,
                                  ),
                                  label: Text(
                                    isAr ? 'استعادة التعليق' : 'Restore Comment',
                                    style: const TextStyle(fontSize: 11.5),
                                  ),
                                )
                              : OutlinedButton.icon(
                                  onPressed: () =>
                                      _showHideCommentDialog(review, isAr),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: Colors.amber.shade800,
                                    side: BorderSide(
                                      color: Colors.amber.withValues(
                                        alpha: 0.45,
                                      ),
                                    ),
                                  ),
                                  icon: const Icon(
                                    Icons.visibility_off_outlined,
                                    size: 15,
                                  ),
                                  label: Text(
                                    isAr
                                        ? 'إخفاء التعليق المسيء'
                                        : 'Hide Offensive Comment',
                                    style: const TextStyle(fontSize: 11.5),
                                  ),
                                ),
                        ),
                      ],
                    ],
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }

  Future<void> _showHideCommentDialog(Review review, bool isAr) async {
    final reasonController = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isAr ? 'إخفاء تعليق مسيء' : 'Hide Offensive Comment'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isAr
                  ? 'يبقى تقييم النجوم ثابتاً ومحسوباً. سيتم استبدال نص التعليق فقط بإشعار سياسة محايد.'
                  : 'The star rating remains intact and counted. Only the comment text will be replaced with a neutral policy notice.',
              style: const TextStyle(fontSize: 12.5),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: reasonController,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: isAr
                    ? 'سبب الإخفاء (إلزامي)'
                    : 'Mandatory moderation reason',
                hintText: isAr
                    ? 'مثال: ألفاظ مسيئة / محتوى مزعج'
                    : 'e.g., Profanity / hate speech / spam',
                border: const OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(isAr ? 'إلغاء' : 'Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final text = reasonController.text.trim();
              if (text.isEmpty) return;
              Navigator.pop(ctx, text);
            },
            child: Text(isAr ? 'إخفاء التعليق' : 'Hide Comment'),
          ),
        ],
      ),
    );
    reasonController.dispose();

    if (reason == null || reason.isEmpty || !mounted) return;
    try {
      final adminId = ref.read(authProvider).user?.uid ?? 'admin';
      await ref
          .read(reviewRepositoryProvider)
          .hideReviewComment(
            reviewId: review.id,
            reason: reason,
            adminId: adminId,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isAr
                  ? 'تم إخفاء التعليق مع الحفاظ على تقييم النجوم.'
                  : 'Comment hidden (star rating preserved).',
            ),
            backgroundColor: AppColors.statusSuccess,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isAr ? 'فشل إخفاء التعليق: $e' : 'Failed to hide comment: $e',
            ),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  Future<void> _restoreReviewComment(String reviewId, bool isAr) async {
    try {
      final adminId = ref.read(authProvider).user?.uid ?? 'admin';
      await ref
          .read(reviewRepositoryProvider)
          .restoreReviewComment(reviewId: reviewId, adminId: adminId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(isAr ? 'تمت استعادة التعليق.' : 'Comment restored.'),
            backgroundColor: AppColors.statusSuccess,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isAr
                  ? 'فشلت استعادة التعليق: $e'
                  : 'Failed to restore comment: $e',
            ),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  Widget _buildSection(String title, Widget content, Color textColor) {
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: textColor,
            ),
          ),
          const SizedBox(height: 16),
          content,
        ],
      ),
    );
  }

  Widget _buildStatusBadge(TherapistApprovalStatus status) {
    Color color = switch (status) {
      TherapistApprovalStatus.pending => Colors.orange,
      TherapistApprovalStatus.approved => Colors.green,
      TherapistApprovalStatus.rejected => Colors.red,
      TherapistApprovalStatus.suspended => Colors.grey,
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Text(
        status.name.toUpperCase(),
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  final Color textColor;

  const _InfoRow(this.label, this.value, this.textColor);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(value, style: TextStyle(color: textColor, fontSize: 13)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
