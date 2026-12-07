import 'package:flutter/material.dart';

import '../../../content/models/content_models.dart';
import 'editorial_content_card.dart';

class ExerciseContentCard extends StatelessWidget {
  final ContentItem content;
  final VoidCallback onTap;

  const ExerciseContentCard({
    super.key,
    required this.content,
    required this.onTap,
  });

  static const style = EditorialStyle(
    kindIcon: Icons.spa_rounded,
    kindAr: 'تمرين',
    kindEn: 'Exercise',
    accent: Color(0xFF2F7D5B),
    ctaAr: 'ابدأ الآن',
    ctaEn: 'Start now',
    ctaIcon: Icons.play_arrow_rounded,
    ctaBg: Color(0xFF2F7D5B),
    ctaFg: Colors.white,
    fallbackAsset: 'assets/images/community_support.jpg',
  );

  @override
  Widget build(BuildContext context) =>
      EditorialContentCard(content: content, onTap: onTap, style: style);
}
