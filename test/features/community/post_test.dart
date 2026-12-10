import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sanad_app/core/services/notification_routing.dart';
import 'package:sanad_app/features/community/models/post.dart';
import 'package:sanad_app/features/community/providers/community_provider.dart';
import 'package:sanad_app/features/community/repositories/community_repository.dart';
import 'package:sanad_app/features/community/widgets/reaction_picker_pill.dart';

void main() {
  final now = DateTime(2026, 2, 15, 10, 30);

  group('Author', () {
    test('creates with required fields', () {
      const author = Author(id: 'author-1', name: 'Test User');

      expect(author.id, 'author-1');
      expect(author.name, 'Test User');
      expect(author.avatarUrl, isNull);
      expect(author.isAnonymous, isFalse);
    });

    test('displayName returns name for non-anonymous', () {
      const author = Author(id: 'author-1', name: 'Test User');
      expect(author.displayName, 'Test User');
    });

    test('displayName returns Anonymous for anonymous', () {
      const author = Author(
        id: 'author-1',
        name: 'Test User',
        isAnonymous: true,
      );
      expect(author.displayName, 'Anonymous');
    });

    test('toMap / fromMap round-trip', () {
      const author = Author(
        id: 'author-1',
        name: 'Test',
        avatarUrl: 'https://example.com/avatar.png',
        isAnonymous: true,
      );
      final map = author.toMap();
      final decoded = Author.fromMap(map);
      expect(decoded.id, 'author-1');
      expect(decoded.name, 'Test');
      expect(decoded.avatarUrl, 'https://example.com/avatar.png');
      expect(decoded.isAnonymous, isTrue);
    });
  });

  group('Post & PostSource (Spec 009)', () {
    const testAuthor = Author(id: 'a1', name: 'Author');

    test('defaults to people postSource with zero reactions', () {
      final post = Post(
        id: 'post-1',
        author: testAuthor,
        content: 'Test content',
        category: PostCategory.general,
        createdAt: now,
      );

      expect(post.id, 'post-1');
      expect(post.postSource, PostSource.people);
      expect(post.isOfficial, isFalse);
      expect(post.imageUrl, isNull);
      expect(post.totalReactions, 0);
      expect(post.commentCount, 0);
    });

    test('official post recognizes PostSource.sanadOfficial and imageUrl', () {
      final post = Post(
        id: 'post-official',
        author: const Author(id: 'admin', name: 'سند ثيرابي'),
        content: 'Official wellness guide',
        category: PostCategory.selfCare,
        createdAt: now,
        postSource: PostSource.sanadOfficial,
        imageUrl: 'https://example.com/guide.png',
      );

      expect(post.isOfficial, isTrue);
      expect(post.imageUrl, 'https://example.com/guide.png');
    });

    test('totalReactions sums all 6 reactions', () {
      final post = Post(
        id: 'post-1',
        author: testAuthor,
        content: 'Test',
        category: PostCategory.general,
        createdAt: now,
        reactions: const {
          ReactionType.like: 4,
          ReactionType.heart: 5,
          ReactionType.hug: 3,
          ReactionType.support: 2,
        },
      );

      expect(post.totalReactions, 14);
    });

    test('CommunityState splits peoplePosts and officialPosts cleanly', () {
      final people = Post(
        id: 'p1',
        author: testAuthor,
        content: 'Member text',
        category: PostCategory.general,
        createdAt: now,
        postSource: PostSource.people,
      );
      final official = Post(
        id: 'p2',
        author: const Author(id: 'admin', name: 'سند ثيرابي'),
        content: 'Official update',
        category: PostCategory.motivation,
        createdAt: now,
        postSource: PostSource.sanadOfficial,
        imageUrl: 'https://example.com/img.jpg',
      );
      final state = CommunityState(posts: [people, official]);

      expect(state.peoplePosts.map((p) => p.id), ['p1']);
      expect(state.officialPosts.map((p) => p.id), ['p2']);
    });
  });

  group('Zero-Emoji 6-Reaction Engine (Spec 009)', () {
    test('has 6 reaction types with backward-compatible wire names', () {
      expect(ReactionType.values.length, 6);
      expect(ReactionType.fromWire('like'), ReactionType.like);
      expect(ReactionType.fromWire('heart'), ReactionType.heart);
      expect(ReactionType.fromWire('love'), ReactionType.heart);
      expect(ReactionType.fromWire('support'), ReactionType.support);
      expect(ReactionType.fromWire('hug'), ReactionType.hug);
      expect(ReactionType.fromWire('strength'), ReactionType.strength);
      expect(ReactionType.fromWire('relate'), ReactionType.relate);
    });

    test('maps every ReactionType to a bespoke SVG asset (zero emojis)', () {
      for (final type in ReactionType.values) {
        final asset = ReactionData.getAssetPath(type);
        expect(asset, startsWith('assets/icons/soft_glass/react_'));
        expect(asset, endsWith('.svg'));
        expect(ReactionData.getLabel(type), isNotEmpty);
        expect(ReactionData.getLabel(type, isArabic: true), isNotEmpty);
      }
    });

    testWidgets('ReactionPickerPill renders all 6 reactions and fires callback', (
      tester,
    ) async {
      ReactionType? picked;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: ReactionPickerPill(
                userReactions: const {ReactionType.heart},
                isArabic: true,
                onSelect: (type) => picked = type,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('أعجبني'));
      expect(picked, ReactionType.like);
    });
  });

  group('Optimistic Comments Deduplication (Spec 009)', () {
    test('merges pending comments immediately and deduplicates once confirmed', () {
      final t1 = DateTime(2026, 12, 1, 10, 0);
      final t2 = DateTime(2026, 12, 1, 10, 1);

      final serverInitial = [
        Comment(
          id: 'srv-1',
          author: const Author(id: 'u1', name: 'Sara'),
          content: 'First',
          createdAt: t1,
        ),
      ];
      final pending = [
        Comment(
          id: 'tmp-1',
          author: const Author(id: 'u2', name: 'Ali'),
          content: 'Instant reply',
          createdAt: t2,
          clientTempId: 'tmp-1',
          isPending: true,
        ),
      ];

      final beforeConfirm = mergeServerAndPendingComments(
        serverInitial,
        pending,
      );
      expect(beforeConfirm.length, 2);
      expect(beforeConfirm.last.content, 'Instant reply');
      expect(beforeConfirm.last.isPending, isTrue);

      final serverAfterConfirm = [
        ...serverInitial,
        Comment(
          id: 'srv-2',
          author: const Author(id: 'u2', name: 'Ali'),
          content: 'Instant reply',
          createdAt: t2,
          clientTempId: 'tmp-1',
        ),
      ];
      final afterConfirm = mergeServerAndPendingComments(
        serverAfterConfirm,
        pending,
      );
      expect(afterConfirm.length, 2);
      expect(afterConfirm.last.id, 'srv-2');
      expect(afterConfirm.last.isPending, isFalse);
    });
  });

  group('Community Notification Routing (Spec 009)', () {
    test('routes comment & official post notifications to community postId', () {
      expect(
        communityNotificationRoute({
          'type': 'community_comment',
          'postId': 'post-42',
        }),
        '/community?postId=post-42',
      );
      expect(
        communityNotificationRoute({
          'type': 'community_official_post',
          'action_route': '/community?tab=official&postId=off-9',
        }),
        '/community?tab=official&postId=off-9',
      );
      expect(
        communityNotificationRoute({'type': 'new_booking'}),
        isNull,
      );
    });
  });

  group('PostCategoryData', () {
    test('getLabel returns English default', () {
      expect(PostCategoryData.getLabel(PostCategory.general), 'General');
      expect(PostCategoryData.getLabel(PostCategory.anxiety), 'Anxiety');
      expect(PostCategoryData.getLabel(PostCategory.selfCare), 'Self Care');
    });
  });

  group('CommunityNotifier.setCategory', () {
    test('passing null clears selectedCategory back to All', () {
      final container = ProviderContainer(
        overrides: [
          communityRepositoryProvider.overrideWithValue(_FakeCommunityRepo()),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(communityProvider.notifier);
      expect(container.read(communityProvider).selectedCategory, isNull);

      notifier.setCategory(PostCategory.general);
      expect(
        container.read(communityProvider).selectedCategory,
        PostCategory.general,
      );

      notifier.setCategory(PostCategory.anxiety);
      expect(
        container.read(communityProvider).selectedCategory,
        PostCategory.anxiety,
      );

      // Tapping "All" ("الكل") passes null and must clear back to null.
      notifier.setCategory(null);
      expect(container.read(communityProvider).selectedCategory, isNull);

      // Tapping the same category twice also toggles back to null.
      notifier.setCategory(PostCategory.general);
      notifier.setCategory(PostCategory.general);
      expect(container.read(communityProvider).selectedCategory, isNull);
    });
  });
}

class _FakeCommunityRepo implements CommunityRepository {
  @override
  Stream<PostsQueryResult> getPostsStream({int limit = 30}) =>
      const Stream.empty();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
