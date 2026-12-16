import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';

/// Header controls inside [AdminChatConversationPane] allowing admins to set
/// thread priority (`normal` / `high` / `urgent`) and toggle a clinical risk
/// flag directly inside the conversation.
class AdminChatTriageControls extends StatelessWidget {
  final String priority;
  final bool riskFlag;
  final bool busy;
  final bool isAr;
  final ValueChanged<String> onPrioritySelected;
  final VoidCallback onToggleRisk;

  const AdminChatTriageControls({
    super.key,
    required this.priority,
    required this.riskFlag,
    required this.busy,
    required this.isAr,
    required this.onPrioritySelected,
    required this.onToggleRisk,
  });

  String _priorityLabel() {
    switch (priority) {
      case 'urgent':
        return isAr ? 'عاجل' : 'Urgent';
      case 'high':
        return isAr ? 'مرتفع' : 'High';
      default:
        return isAr ? 'عادي' : 'Normal';
    }
  }

  Color _priorityColor() {
    switch (priority) {
      case 'urgent':
        return AppColors.statusDanger;
      case 'high':
        return AppColors.statusWarning;
      default:
        return AppColors.textSecondary;
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = _priorityColor();
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        PopupMenuButton<String>(
          tooltip: isAr ? 'أولوية المحادثة' : 'Conversation priority',
          enabled: !busy,
          onSelected: onPrioritySelected,
          itemBuilder: (_) => [
            PopupMenuItem(
              value: 'normal',
              child: Text(isAr ? 'أولوية: عادي' : 'Priority: Normal'),
            ),
            PopupMenuItem(
              value: 'high',
              child: Text(isAr ? 'أولوية: مرتفع' : 'Priority: High'),
            ),
            PopupMenuItem(
              value: 'urgent',
              child: Text(isAr ? 'أولوية: عاجل' : 'Priority: Urgent'),
            ),
          ],
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: color.withValues(alpha: 0.35)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.flag_outlined, size: 15, color: color),
                const SizedBox(width: 4),
                Text(
                  _priorityLabel(),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 6),
        Tooltip(
          message: isAr
              ? (riskFlag ? 'إزالة علم الخطر' : 'تفعيل علم الخطر')
              : (riskFlag ? 'Clear risk flag' : 'Flag clinical risk'),
          child: InkWell(
            onTap: busy ? null : onToggleRisk,
            borderRadius: BorderRadius.circular(10),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: riskFlag
                    ? AppColors.statusDanger
                    : AppColors.statusDanger.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: AppColors.statusDanger.withValues(
                    alpha: riskFlag ? 1 : 0.35,
                  ),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    riskFlag
                        ? Icons.warning_amber_rounded
                        : Icons.shield_outlined,
                    size: 15,
                    color: riskFlag ? Colors.white : AppColors.statusDanger,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    isAr ? 'علم خطر' : 'Risk',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: riskFlag ? Colors.white : AppColors.statusDanger,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Prominent banner displayed inside the conversation when risk flag or urgent
/// priority is active.
class AdminChatTriageBanner extends StatelessWidget {
  final bool riskFlag;
  final bool isDark;
  final bool isAr;

  const AdminChatTriageBanner({
    super.key,
    required this.riskFlag,
    required this.isDark,
    required this.isAr,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.statusDanger.withValues(alpha: isDark ? 0.22 : 0.10),
        border: Border(
          bottom: BorderSide(
            color: AppColors.statusDanger.withValues(alpha: 0.30),
          ),
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.warning_amber_rounded,
            size: 17,
            color: AppColors.statusDanger,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              riskFlag
                  ? (isAr
                      ? 'تنبيه خطر مفعّل لهذه المحادثة — يرجى المتابعة الفورية.'
                      : 'Clinical risk flag active on this thread — prioritize immediate follow-up.')
                  : (isAr
                      ? 'أولوية عاجلة — يرجى الرد في أقرب وقت.'
                      : 'Urgent priority thread — please respond promptly.'),
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppColors.statusDanger,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
