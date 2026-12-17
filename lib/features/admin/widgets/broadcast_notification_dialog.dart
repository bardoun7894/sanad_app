import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../services/admin_chat_service.dart';
import '../services/duplicate_message_guard.dart';
import 'notification_destination_picker.dart';

/// Admin-only composer for sending a general announcement to every user's
/// in-app notification bell.
///
/// Writes one doc per user to `notifications/` (no chat thread). The bell
/// stream picks them up immediately. Open via showDialog.
class BroadcastNotificationDialog extends StatefulWidget {
  final AdminChatService? chatService;

  const BroadcastNotificationDialog({super.key, this.chatService});

  @override
  State<BroadcastNotificationDialog> createState() =>
      _BroadcastNotificationDialogState();
}

class _BroadcastNotificationDialogState
    extends State<BroadcastNotificationDialog> {
  final _titleController = TextEditingController();
  final _bodyController = TextEditingController();
  final _linkUrlController = TextEditingController();
  final _linkLabelController = TextEditingController();
  NotificationLinkMode _linkMode = NotificationLinkMode.none;
  String? _selectedRoute = kNotificationDestinations.first.route;
  bool _isSending = false;
  String? _error;
  BroadcastReport? _report;

  @override
  void dispose() {
    _titleController.dispose();
    _bodyController.dispose();
    _linkUrlController.dispose();
    _linkLabelController.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final title = _titleController.text.trim();
    final body = _bodyController.text.trim();

    if (title.isEmpty || body.isEmpty) {
      setState(() => _error = 'العنوان والرسالة مطلوبان / Title and message are both required.');
      return;
    }

    final target = resolveNotificationTarget(
      mode: _linkMode,
      selectedRoute: _selectedRoute,
      rawLinkUrl: _linkUrlController.text,
      rawLinkLabel: _linkLabelController.text,
    );
    if (!target.isValid) {
      setState(() => _error = target.validationError);
      return;
    }

    if (Firebase.apps.isNotEmpty) {
      final dupCheck = await DuplicateMessageGuard.checkBroadcast(
        firestore: FirebaseFirestore.instance,
        title: title,
        body: body,
      );
      if (!mounted) return;
      if (dupCheck.isDuplicate) {
        final proceed = await DuplicateMessageGuard.confirmDuplicateSend(
          context,
          result: dupCheck,
          recipientLabel: 'جميع المستخدمين',
        );
        if (!proceed || !mounted) return;
      }
    }

    setState(() {
      _isSending = true;
      _error = null;
      _report = null;
    });

    try {
      final service = widget.chatService ?? AdminChatService();
      final report = await service.broadcastNotificationToAllUsers(
        title: title,
        body: body,
        actionRoute: target.actionRoute,
        linkUrl: target.linkUrl,
        linkLabel: target.linkLabel,
      );
      if (!mounted) return;
      setState(() {
        _isSending = false;
        _report = report;
      });
      if (report.isSuccess) {
        await Future.delayed(const Duration(seconds: 2));
        if (mounted) Navigator.of(context).pop();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSending = false;
        _error = 'فشل الإرسال: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final report = _report;

    return AlertDialog(
      title: Row(
        children: [
          Icon(Icons.notifications_active_rounded, color: AppColors.primary),
          const SizedBox(width: 12),
          const Expanded(child: Text('إرسال إشعار جماعي')),
        ],
      ),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'سيظهر هذا الإشعار في أيقونة الجرس وكإشعار فوري لجميع المستخدمين.',
                style: TextStyle(
                  color: isDark
                      ? AppColors.adminTextSecondary
                      : AppColors.textSecondary,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _titleController,
                maxLength: 80,
                enabled: !_isSending,
                decoration: InputDecoration(
                  labelText: 'عنوان الإشعار',
                  hintText: 'مثلاً: ميزة جديدة متاحة الآن',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  filled: true,
                  fillColor:
                      isDark ? AppColors.adminSurface : AppColors.background,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _bodyController,
                maxLines: 4,
                maxLength: 280,
                enabled: !_isSending,
                decoration: InputDecoration(
                  labelText: 'نص الإشعار',
                  hintText: 'اكتب نص الإشعار هنا…',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  filled: true,
                  fillColor:
                      isDark ? AppColors.adminSurface : AppColors.background,
                ),
              ),
              const SizedBox(height: 8),
              NotificationDestinationSection(
                mode: _linkMode,
                selectedRoute: _selectedRoute,
                linkLabelController: _linkLabelController,
                linkUrlController: _linkUrlController,
                enabled: !_isSending,
                onModeChanged: (mode) => setState(() {
                  _linkMode = mode;
                  _error = null;
                }),
                onRouteChanged: (route) => setState(() {
                  _selectedRoute = route;
                  _error = null;
                }),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                _ResultBanner(
                  text: _error!,
                  color: AppColors.error,
                  background: AppColors.error.withValues(alpha: 0.1),
                ),
              ],
              if (report != null) ...[
                const SizedBox(height: 12),
                _ResultBanner(
                  text: report.isSuccess
                      ? 'تم الإرسال إلى ${report.sentCount} مستخدم.'
                      : 'تم الإرسال إلى ${report.sentCount}، فشل ${report.failedCount}.',
                  color: report.isSuccess
                      ? Colors.green
                      : AppColors.statusWarning,
                  background: (report.isSuccess
                          ? Colors.green
                          : AppColors.statusWarning)
                      .withValues(alpha: 0.1),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSending ? null : () => Navigator.of(context).pop(),
          child: const Text('إلغاء'),
        ),
        ElevatedButton.icon(
          onPressed: _isSending ? null : _send,
          icon: _isSending
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.campaign_rounded),
          label: Text(_isSending ? 'جارٍ الإرسال...' : 'إرسال للجميع'),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
          ),
        ),
      ],
    );
  }
}

class _ResultBanner extends StatelessWidget {
  final String text;
  final Color color;
  final Color background;

  const _ResultBanner({
    required this.text,
    required this.color,
    required this.background,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: TextStyle(color: color, fontWeight: FontWeight.w500),
      ),
    );
  }
}
