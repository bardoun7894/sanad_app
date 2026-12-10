import 'package:flutter/material.dart';

import '../../../content/models/content_models.dart';
import 'editorial_content_card.dart';

class ArticleContentCard extends StatelessWidget {
  final ContentItem content;
  final VoidCallback onTap;

  const ArticleContentCard({
    super.key,
    required this.content,
    required this.onTap,
  });

  static const style = EditorialStyle(
    kindIcon: Icons.menu_book_rounded,
    kindAr: 'مقال',
    kindEn: 'Article',
    accent: Color(0xFF0C5A67),
    ctaAr: 'اقرأ المزيد',
    ctaEn: 'Read more',
    ctaIcon: null,
    ctaBg: Color(0xFFE6F3F6),
    ctaFg: Color(0xFF0C5A67),
    fallbackAsset: 'assets/images/mental_peace.jpg',
  );

  @override
  Widget build(BuildContext context) =>
      EditorialContentCard(content: content, onTap: onTap, style: style);
}
