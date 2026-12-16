import 'package:flutter/material.dart';

import '../admin_bento_ui.dart';

class JourneyKpiData {
  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color color;

  const JourneyKpiData({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.color,
  });
}

class JourneySectionHeaderRow extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool isDark;
  final bool isAr;
  final VoidCallback? onExport;

  const JourneySectionHeaderRow({
    super.key,
    required this.title,
    required this.subtitle,
    required this.isDark,
    required this.isAr,
    this.onExport,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AdminBento.textPrimary(isDark),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 12.5,
                  color: AdminBento.textSecondary(isDark),
                ),
              ),
            ],
          ),
        ),
        if (onExport != null)
          OutlinedButton.icon(
            onPressed: onExport,
            icon: const Icon(Icons.download_rounded, size: 16),
            label: Text(isAr ? 'تصدير Excel' : 'Excel'),
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFF15803D),
              side: const BorderSide(color: Color(0xFF15803D)),
              minimumSize: const Size(0, 34),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
      ],
    );
  }
}

class JourneyBentoCard extends StatelessWidget {
  final bool isDark;
  final bool isAr;
  final String title;
  final String subtitle;
  final VoidCallback? onExport;
  final Widget child;

  const JourneyBentoCard({
    super.key,
    required this.isDark,
    required this.isAr,
    required this.title,
    required this.subtitle,
    this.onExport,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: AdminBento.cardDecoration(isDark),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          JourneySectionHeaderRow(
            title: title,
            subtitle: subtitle,
            isDark: isDark,
            isAr: isAr,
            onExport: onExport,
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}

class JourneyStatusPill extends StatelessWidget {
  final String label;
  final Color color;

  const JourneyStatusPill({
    super.key,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}
