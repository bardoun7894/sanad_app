import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/language_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/loading_state_widget.dart';
import '../models/content_models.dart';
import '../models/psychological_test.dart';
import 'content_detail_screen.dart';
import 'test_intro_screen.dart';
import 'youtube_player_screen.dart';

/// Deep-link target for `/content/item/:contentId`.
/// Opens a specific article, exercise, podcast, or video directly by Firestore
/// document ID (used by targeted push notifications and Musaid Sanad steps).
class ContentItemByIdScreen extends ConsumerStatefulWidget {
  final String contentId;

  const ContentItemByIdScreen({super.key, required this.contentId});

  @override
  ConsumerState<ContentItemByIdScreen> createState() =>
      _ContentItemByIdScreenState();
}

class _ContentItemByIdScreenState extends ConsumerState<ContentItemByIdScreen> {
  late Future<ContentItem?> _itemFuture;

  @override
  void initState() {
    super.initState();
    _itemFuture = _load();
  }

  Future<ContentItem?> _load() async {
    final doc = await FirebaseFirestore.instance
        .collection('content')
        .doc(widget.contentId)
        .get();
    if (!doc.exists || doc.data() == null) return null;
    final data = Map<String, dynamic>.from(doc.data()!);
    data['id'] = doc.id;
    return ContentItem.fromJson(data);
  }

  @override
  Widget build(BuildContext context) {
    final isAr = ref.watch(languageProvider).language == AppLanguage.arabic;

    return FutureBuilder<ContentItem?>(
      future: _itemFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(body: Center(child: LoadingStateWidget()));
        }
        if (snapshot.hasError) {
          return _DeepLinkFallbackScaffold(
            message: isAr
                ? 'تعذر فتح المحتوى حالياً. حاول مرة أخرى.'
                : 'Unable to open this content right now.',
            onRetry: () => setState(() => _itemFuture = _load()),
            isAr: isAr,
          );
        }
        final item = snapshot.data;
        if (item == null) {
          return _DeepLinkFallbackScaffold(
            message: isAr
                ? 'المحتوى غير متوفر أو تم حذفه.'
                : 'This content item is no longer available.',
            isAr: isAr,
          );
        }
        if (item.isYouTubeVideo) {
          return YouTubePlayerScreen(content: item);
        }
        return ContentDetailScreen(item: item);
      },
    );
  }
}

/// Deep-link target for `/psychological-tests/item/:testId`.
/// Opens a specific psychological test directly by Firestore document ID.
class PsychTestByIdScreen extends ConsumerStatefulWidget {
  final String testId;

  const PsychTestByIdScreen({super.key, required this.testId});

  @override
  ConsumerState<PsychTestByIdScreen> createState() =>
      _PsychTestByIdScreenState();
}

class _PsychTestByIdScreenState extends ConsumerState<PsychTestByIdScreen> {
  late Future<PsychologicalTest?> _testFuture;

  @override
  void initState() {
    super.initState();
    _testFuture = _load();
  }

  Future<PsychologicalTest?> _load() async {
    final doc = await FirebaseFirestore.instance
        .collection('psychological_tests')
        .doc(widget.testId)
        .get();
    if (!doc.exists) return null;
    return PsychologicalTest.fromFirestore(doc);
  }

  @override
  Widget build(BuildContext context) {
    final isAr = ref.watch(languageProvider).language == AppLanguage.arabic;

    return FutureBuilder<PsychologicalTest?>(
      future: _testFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(body: Center(child: LoadingStateWidget()));
        }
        if (snapshot.hasError) {
          return _DeepLinkFallbackScaffold(
            message: isAr
                ? 'تعذر تحميل الاختبار حالياً. حاول مرة أخرى.'
                : 'Unable to load this assessment right now.',
            onRetry: () => setState(() => _testFuture = _load()),
            isAr: isAr,
          );
        }
        final test = snapshot.data;
        if (test == null) {
          return _DeepLinkFallbackScaffold(
            message: isAr
                ? 'الاختبار غير متوفر حالياً.'
                : 'This assessment is no longer available.',
            isAr: isAr,
          );
        }
        return TestIntroScreen(test: test);
      },
    );
  }
}

class _DeepLinkFallbackScaffold extends StatelessWidget {
  final String message;
  final VoidCallback? onRetry;
  final bool isAr;

  const _DeepLinkFallbackScaffold({
    required this.message,
    required this.isAr,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(isAr ? 'سند' : 'Sanad')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.info_outline_rounded,
                size: 48,
                color: AppColors.primary,
              ),
              const SizedBox(height: 14),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 15),
              ),
              if (onRetry != null) ...[
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: onRetry,
                  child: Text(isAr ? 'إعادة المحاولة' : 'Retry'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
