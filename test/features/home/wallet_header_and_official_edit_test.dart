import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sanad_app/core/l10n/language_provider.dart';
import 'package:sanad_app/core/services/sanad_sound_service.dart';
import 'package:sanad_app/core/theme/soft_glass_tokens.dart';
import 'package:sanad_app/features/admin/screens/cms/official_posts_management_screen.dart';
import 'package:sanad_app/features/auth/providers/auth_provider.dart';
import 'package:sanad_app/features/community/models/post.dart';
import 'package:sanad_app/features/community/repositories/community_repository.dart';
import 'package:sanad_app/features/engagement/providers/streak_provider.dart';
import 'package:sanad_app/features/gamification/models/monthly_gamification_models.dart';
import 'package:sanad_app/features/gamification/providers/monthly_gamification_provider.dart';
import 'package:sanad_app/features/gamification/repositories/monthly_gamification_repository.dart';
import 'package:sanad_app/features/gamification/widgets/flying_coin_overlay.dart';
import 'package:sanad_app/features/gamification/widgets/gold_vault_hero.dart';
import 'package:sanad_app/features/home/widgets/greeting_header.dart';

class _ArabicLanguageNotifier extends LanguageNotifier {
  _ArabicLanguageNotifier() {
    state = LanguageState.arabic();
  }
}

class _SilentSoundBackend implements SoundPlayerBackend {
  final List<String> played = [];

  @override
  Future<void> configureAmbient() async {}

  @override
  Future<void> dispose() async {}

  @override
  Future<void> playAsset(String assetPath, double volume) async {
    played.add(assetPath);
  }
}

class _FakeGamificationNotifier extends MonthlyGamificationNotifier {
  _FakeGamificationNotifier(MonthlyGamificationState initial)
      : super(repository: MonthlyGamificationRepository(), uid: null) {
    state = initial;
  }
}

class _RecordingOfficialPostsRepo implements CommunityRepository {
  final List<Post> _posts;
  String? lastUpdatedPostId;
  String? lastUpdatedContent;
  PostCategory? lastUpdatedCategory;
  String? lastUpdatedImageUrl;

  _RecordingOfficialPostsRepo(this._posts);

  @override
  Stream<PostsQueryResult> getOfficialPostsStream({int limit = 50}) =>
      Stream.value(PostsQueryResult(posts: _posts));

  @override
  Future<void> updateOfficialPost({
    required String postId,
    required String content,
    required PostCategory category,
    String? imageUrl,
  }) async {
    lastUpdatedPostId = postId;
    lastUpdatedContent = content;
    lastUpdatedCategory = category;
    lastUpdatedImageUrl = imageUrl;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('Header labeled 3D tiles & Wallet coin catch', () {
    testWidgets(
      'GreetingHeader shows Journal, Wallet (with coin badge), and Alerts labels under icons',
      (tester) async {
        bool journalTapped = false;
        bool walletTapped = false;
        bool alertsTapped = false;
        final walletKey = GlobalKey();
        final fakeGamification = _FakeGamificationNotifier(
          const MonthlyGamificationState(
            summary: GamificationSummary(
              currentYearMonth: '2026-12',
              currentMonthCompleted: 4,
              currentMonthTotalDays: 31,
              goldCoins: 12,
              currentMonthCoins: 4,
            ),
          ),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              languageProvider.overrideWith((_) => _ArabicLanguageNotifier()),
              currentUserProvider.overrideWithValue(null),
              unifiedStreakCountProvider.overrideWithValue(3),
              streakProvider.overrideWith((_) => StreakNotifier(null)),
              monthlyGamificationProvider.overrideWith((_) => fakeGamification),
              sanadSoundServiceProvider.overrideWithValue(
                SanadSoundService(
                  backend: _SilentSoundBackend(),
                  isInCall: () => false,
                  triggerHaptics: false,
                ),
              ),
            ],
            child: MaterialApp(
              theme: ThemeData(extensions: [SoftGlassTokens.light]),
              home: Directionality(
                textDirection: TextDirection.rtl,
                child: Scaffold(
                  body: GreetingHeader(
                    userName: 'مهند جونيور',
                    notificationCount: 3,
                    walletIconKey: walletKey,
                    onJournalTap: () => journalTapped = true,
                    onWalletTap: () => walletTapped = true,
                    onNotificationTap: () => alertsTapped = true,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(find.text('مذكرتي'), findsOneWidget);
        expect(find.text('المحفظة'), findsOneWidget);
        expect(find.text('الإشعارات'), findsOneWidget);
        expect(find.text('12'), findsOneWidget);
        expect(find.text('3'), findsAtLeastNWidgets(1));

        await tester.tap(find.text('مذكرتي'));
        await tester.tap(find.text('المحفظة'));
        await tester.tap(find.text('الإشعارات'));
        expect(journalTapped, isTrue);
        expect(walletTapped, isTrue);
        expect(alertsTapped, isTrue);
      },
    );

    testWidgets(
      'launchFlyingGoldCoin flies from source to wallet target and fires onLand',
      (tester) async {
        final sourceKey = GlobalKey();
        final targetKey = GlobalKey();
        bool landed = false;
        late BuildContext capturedContext;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Stack(
                children: [
                  Positioned(
                    top: 24,
                    left: 24,
                    child: SizedBox(key: targetKey, width: 44, height: 44),
                  ),
                  Positioned(
                    bottom: 80,
                    right: 40,
                    child: Builder(
                      builder: (context) {
                        capturedContext = context;
                        return SizedBox(
                          key: sourceKey,
                          width: 140,
                          height: 44,
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pump();

        final flightFuture = launchFlyingGoldCoin(
          context: capturedContext,
          sourceKey: sourceKey,
          targetKey: targetKey,
          coinCount: 3,
          onLand: () => landed = true,
        );

        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(landed, isFalse);

        await tester.pump(const Duration(milliseconds: 650));
        await flightFuture;
        expect(landed, isTrue);
      },
    );
  });

  group('GoldVaultHeroCard tactile vault', () {
    testWidgets(
      'displays balance, goal-gradient remaining coins, and plays clink sound on tap',
      (tester) async {
        final soundBackend = _SilentSoundBackend();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sanadSoundServiceProvider.overrideWithValue(
                SanadSoundService(
                  backend: soundBackend,
                  isInCall: () => false,
                  triggerHaptics: false,
                ),
              ),
            ],
            child: MediaQuery(
              data: const MediaQueryData(disableAnimations: true),
              child: const MaterialApp(
                home: Scaffold(
                  body: Padding(
                    padding: EdgeInsets.all(16),
                    child: GoldVaultHeroCard(
                      goldCoins: 9,
                      monthCoins: 4,
                      completedThisMonth: 4,
                      totalMonthDays: 31,
                      isArabic: true,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(find.text('خزينة ذهب سند'), findsOneWidget);
        expect(find.text('9'), findsOneWidget);
        expect(find.text('متبقي 6'), findsOneWidget);
        expect(find.text('+4'), findsOneWidget);
        expect(find.text('4/31'), findsOneWidget);

        await tester.tap(find.byType(GestureDetector).first);
        await tester.pump();
        expect(soundBackend.played, contains(SanadSoundCue.unlock.assetPath));
      },
    );
  });

  group('Admin OfficialPostsManagementScreen Edit Post', () {
    testWidgets(
      'renders Edit button, pre-fills dialog, and saves updated content via updateOfficialPost',
      (tester) async {
        final repo = _RecordingOfficialPostsRepo([
          Post(
            id: 'off-1',
            author: const Author(id: 'admin', name: 'سند ثيرابي'),
            content: 'محتوى قديم للمنشور الرسمي',
            category: PostCategory.motivation,
            createdAt: DateTime(2026, 12, 4),
            postSource: PostSource.sanadOfficial,
          ),
        ]);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              languageProvider.overrideWith((_) => _ArabicLanguageNotifier()),
              communityRepositoryProvider.overrideWithValue(repo),
            ],
            child: const MaterialApp(
              home: OfficialPostsManagementScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final editBtn = find.byTooltip('تعديل المنشور');
        expect(editBtn, findsOneWidget);

        await tester.tap(editBtn);
        await tester.pumpAndSettle();

        expect(find.text('تعديل المنشور الرسمي'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(Dialog),
            matching: find.text('محتوى قديم للمنشور الرسمي'),
          ),
          findsOneWidget,
        );

        await tester.enterText(
          find.byType(TextField).first,
          'محتوى محدّث بعد التعديل',
        );
        await tester.tap(find.text('حفظ التعديلات'));
        await tester.pumpAndSettle();

        expect(repo.lastUpdatedPostId, 'off-1');
        expect(repo.lastUpdatedContent, 'محتوى محدّث بعد التعديل');
        expect(repo.lastUpdatedCategory, PostCategory.motivation);
        expect(repo.lastUpdatedImageUrl, isNull);
      },
    );
  });
}
