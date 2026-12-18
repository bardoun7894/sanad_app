import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

/// Numberless usage-limit banner shown in Musaid AI chat when the daily or
/// monthly quota is reached. Avoids embedding hardcoded counts so admin limit
/// changes never leave stale numbers in copy.
class MusaidAiQuotaBanner extends StatelessWidget {
  final bool isAr;
  final bool isDark;
  final bool isPremium;
  final bool monthlyCapReached;
  final VoidCallback onOpenSupport;
  final VoidCallback onReturnHome;
  final VoidCallback onUpgradePremium;

  const MusaidAiQuotaBanner({
    super.key,
    required this.isAr,
    required this.isDark,
    required this.isPremium,
    required this.monthlyCapReached,
    required this.onOpenSupport,
    required this.onReturnHome,
    required this.onUpgradePremium,
  });

  @override
  Widget build(BuildContext context) {
    final headline = monthlyCapReached
        ? (isAr
              ? 'نعتذر، المحادثة الذكية متوقفة مؤقتاً هسي 🌿'
              : 'Sorry, AI chat is temporarily paused right now 🌿')
        : (isAr
              ? 'نعتذر منك، وصلت لحد الاستخدام اليومي لمحادثات الذكاء الاصطناعي 🌿'
              : 'We’re sorry — you’ve reached today’s AI chat usage limit 🌿');

    final body = monthlyCapReached
        ? (isAr
              ? 'يسعدنا نكمل معاك الحديث مباشرة مع فريق دعم سند ثيرابي — اضغط على البطاقة دي لفتح الدردشة مع الفريق هسي.'
              : 'You can continue directly with the Sanad Therapy Support team — tap this card to open support chat right now.')
        : (isAr
              ? 'وصلت لحد الاستخدام اليومي لمحادثات الذكاء الاصطناعي. يسعدنا نكمل معاك الحديث هسي مع فريق دعم سند ثيرابي — اضغط على البطاقة دي لفتح الدردشة مباشرة.'
              : 'You have reached today’s AI chat usage limit. Continue chatting with the Sanad Therapy Support team right now — tap this card to open support chat directly.');

    return Padding(
      key: const ValueKey('musaid_chat_quota_banner'),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Material(
        color: isDark ? const Color(0xFF15242C) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        elevation: 0,
        child: InkWell(
          key: const ValueKey('musaid_quota_support_card'),
          borderRadius: BorderRadius.circular(18),
          onTap: onOpenSupport,
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              gradient: LinearGradient(
                begin: AlignmentDirectional.topStart,
                end: AlignmentDirectional.bottomEnd,
                colors: isDark
                    ? [const Color(0xFF132A33), const Color(0xFF172330)]
                    : [const Color(0xFFF0FDFA), const Color(0xFFFFFFFF)],
              ),
              border: Border.all(
                color: const Color(0xFF0EA5A4).withValues(alpha: 0.45),
                width: 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF0EA5A4).withValues(
                    alpha: isDark ? 0.14 : 0.08,
                  ),
                  blurRadius: 14,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: const Color(0xFF0EA5A4).withValues(
                          alpha: isDark ? 0.22 : 0.14,
                        ),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        Icons.support_agent_rounded,
                        color: Color(0xFF0EA5A4),
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            headline,
                            style: TextStyle(
                              fontSize: 13.5,
                              height: 1.4,
                              fontWeight: FontWeight.w800,
                              color: isDark
                                  ? Colors.white
                                  : const Color(0xFF0F172A),
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            body,
                            style: TextStyle(
                              fontSize: 12.5,
                              height: 1.5,
                              fontWeight: FontWeight.w500,
                              color: isDark
                                  ? const Color(0xFFCBD5E1)
                                  : const Color(0xFF475569),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.chat_bubble_outline_rounded,
                        color: Colors.white,
                        size: 17,
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          isAr
                              ? 'استكمال الدردشة مع فريق دعم سند ثيرابي'
                              : 'Continue chatting with Sanad Therapy Support',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Icon(
                        Icons.arrow_forward_ios_rounded,
                        color: Colors.white,
                        size: 14,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      key: const ValueKey('musaid_quota_return_home_button'),
                      onPressed: onReturnHome,
                      icon: const Icon(Icons.home_outlined, size: 15),
                      label: Text(isAr ? 'الرجوع للرئيسية' : 'Back to Home'),
                    ),
                    if (!isPremium && !monthlyCapReached)
                      OutlinedButton.icon(
                        onPressed: onUpgradePremium,
                        icon: const Icon(
                          Icons.workspace_premium_rounded,
                          size: 15,
                          color: Color(0xFF0EA5A4),
                        ),
                        label: Text(
                          isAr
                              ? 'ترقية لبريميوم لمساحة أكبر'
                              : 'Upgrade to Premium for more',
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
