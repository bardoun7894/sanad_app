import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sanad_app/core/theme/soft_glass_tokens.dart';
import 'package:sanad_app/core/widgets/bottom_nav_bar.dart';
import 'package:sanad_app/features/community/models/post.dart';
import 'package:sanad_app/features/community/providers/community_provider.dart';
import 'package:sanad_app/features/community/repositories/community_repository.dart';
import 'package:sanad_app/features/community/widgets/comment_tile.dart';
import 'package:sanad_app/features/community/widgets/post_comments_sheet.dart';

class _FakeCommentsCommunityRepo implements CommunityRepository {
  @override
  Stream<PostsQueryResult> getPostsStream({int limit = 30}) =>
      const Stream.empty();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  final samplePost = Post(
    id: 'post-ux-1',
    author: const Author(id: 'u1', name: 'Ahmed'),
    content: 'A supportive community post',
    category: PostCategory.general,
    createdAt: DateTime(2026, 12, 5, 10, 0),
    commentsCount: 1,
  );

  final sampleComments = [
    Comment(
      id: 'c1',
      author: const Author(id: 'u2', name: 'Sara'),
      content: 'Great reflection, thank you!',
      createdAt: DateTime(2026, 12, 5, 10, 5),
    ),
  ];

  testWidgets(
    'showPostCommentsSheet opens with DraggableScrollableSheet, displays comments, and dismisses via close icon',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            communityRepositoryProvider.overrideWithValue(
              _FakeCommentsCommunityRepo(),
            ),
            postCommentsProvider(
              samplePost.id,
            ).overrideWith((ref) => Stream.value(sampleComments)),
          ],
          child: MaterialApp(
            theme: ThemeData(extensions: [SoftGlassTokens.light]),
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () => showPostCommentsSheet(context, samplePost),
                  child: const Text('Open Comments'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Comments'));
      await tester.pumpAndSettle();

      expect(find.byType(DraggableScrollableSheet), findsOneWidget);
      expect(find.byType(CommunityCommentTile), findsOneWidget);
      expect(find.text('Great reflection, thank you!'), findsOneWidget);

      // Verify ListView is present and uses onDrag keyboard dismiss behavior
      final listView = tester.widget<ListView>(find.byType(ListView));
      expect(
        listView.keyboardDismissBehavior,
        ScrollViewKeyboardDismissBehavior.onDrag,
      );

      // Dismiss cleanly via close button
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pumpAndSettle();
      expect(find.byType(DraggableScrollableSheet), findsNothing);
    },
  );

  testWidgets(
    'BottomNavBar center button sits aligned without negative vertical offset',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(extensions: [SoftGlassTokens.light]),
          home: Scaffold(
            bottomNavigationBar: BottomNavBar(
              currentIndex: 0,
              onTap: (_) {},
            ),
          ),
        ),
      );
      await tester.pump();

      // Verify no Transform.translate pulls the center button upward out of the bar
      final transforms = tester.widgetList<Transform>(find.byType(Transform));
      for (final t in transforms) {
        final ty = t.transform.storage[13];
        expect(ty, greaterThanOrEqualTo(0.0));
      }
    },
  );
}
