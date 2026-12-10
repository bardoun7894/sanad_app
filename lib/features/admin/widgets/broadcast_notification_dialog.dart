import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/link_text_parser.dart';
import '../services/admin_chat_service.dart';

/// Admin-only composer for sending a general announcement to every user's
/// in-app notification bell.
///
/// Writes one doc per user to `notifications/` (no chat thread). The bell
/// stream picks them up immediately. Open via showDialog.
class BroadcastNotificationDialog extends StatefulWidget {
  const BroadcastNotificationDialog({super.key});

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
    final rawLinkUrl = _linkUrlController.text.trim();
    final rawLinkLabel = _linkLabelController.text.trim();

    if (title.isEmpty || body.isEmpty) {
      setState(() => _error = 'العنوان والرسالة مطلوبان / Title and message are both required.');
      return;
    }

    String? normalizedUrl;
    if (rawLinkUrl.isNotEmpty) {
      normalizedUrl = normalizeSafeUrl(rawLinkUrl);
      if (normalizedUrl == null) {
        setState(
          () => _error =
              'الرجاء إدخال رابط صحيح يبدأ بـ https:// / Please enter a valid https:// URL.',
        );
        return;
      }
    }

    setState(() {
      _isSending = true;
      _error = null;
      _report = null;
    });

    try {
      final report =
          await AdminChatService().broadcastNotificationToAllUsers(
        title: title,
        body: body,
        linkUrl: normalizedUrl,
        linkLabel: normalizedUrl != null
            ? (rawLinkLabel.isNotEmpty ? rawLinkLabel : 'اضغط هنا')
            : null,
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
        _error = 'Send failed: $e';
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
          const Expanded(child: Text('إرسال إشعار / Send Notification')),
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
                  labelText: 'العنوان / Title',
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
                  labelText: 'نص الإشعار / Message',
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
              Container(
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
                          Icons.link_rounded,
                          size: 18,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          'إرفاق رابط (اختياري) · Attach Link',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _linkLabelController,
                      enabled: !_isSending,
                      decoration: InputDecoration(
                        labelText: 'اسم غلاف الرابط (مثلاً: اضغط هنا)',
                        hintText: 'اضغط هنا',
                        isDense: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        filled: true,
                        fillColor: isDark
                            ? AppColors.adminSurface
                            : Colors.white,
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _linkUrlController,
                      enabled: !_isSending,
                      keyboardType: TextInputType.url,
                      decoration: InputDecoration(
                        labelText: 'الرابط (URL)',
                        hintText: 'https://sanadtherapy.com/...',
                        isDense: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        filled: true,
                        fillColor: isDark
                            ? AppColors.adminSurface
                            : Colors.white,
                      ),
                    ),
                  ],
                ),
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
                      ? 'Sent to ${report.sentCount} users.'
                      : 'Sent to ${report.sentCount}, failed ${report.failedCount}.',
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
          child: const Text('Cancel'),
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
          label: Text(_isSending ? 'Sending…' : 'Send to All'),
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
