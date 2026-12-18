'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const {
  REACTION_DIGEST_COOLDOWN_MS,
  shouldNotifyOnComment,
  buildCommentNotification,
  selectCoCommenterRecipients,
  buildCoCommentNotification,
  shouldNotifyOnReaction,
  shouldSendReactionDigest,
  buildReactionNotification,
  buildOfficialPostNotification,
} = require('../lib/communityNotifications');

test('shouldNotifyOnComment skips self-comments and notifies author for normal & anonymous posts', () => {
  assert.equal(
    shouldNotifyOnComment({
      postAuthorId: 'u1',
      commentAuthorId: 'u1',
      isPostAnonymous: false,
      isOfficialReply: false,
    }),
    false,
  );
  assert.equal(
    shouldNotifyOnComment({
      postAuthorId: '',
      commentAuthorId: 'u2',
      isPostAnonymous: false,
      isOfficialReply: false,
    }),
    false,
  );
  assert.equal(
    shouldNotifyOnComment({
      postAuthorId: 'u1',
      commentAuthorId: 'u2',
      isPostAnonymous: true,
      isOfficialReply: false,
    }),
    true,
  );
  assert.equal(
    shouldNotifyOnComment({
      postAuthorId: 'u1',
      commentAuthorId: 'admin1',
      isPostAnonymous: true,
      isOfficialReply: true,
    }),
    true,
  );
});

test('buildCommentNotification produces exact Sanad Therapy Arabic wording and deep link', () => {
  const official = buildCommentNotification({
    postId: 'p1',
    commentAuthorName: 'Sanad Therapy',
    content: 'نحن هنا لدعمك دائماً',
    isOfficialReply: true,
  });
  assert.equal(official.type, 'community_official_reply');
  assert.match(official.title, /سند ثيرابي/);
  assert.equal(
    official.body,
    'قام فريق سند ثيرابي بالتعليق على منشورك في سند ثيرابي، اضغط لمراجعة التفاعلات على منشورك',
  );
  assert.equal(official.route, '/community?postId=p1');

  const normal = buildCommentNotification({
    postId: 'p1',
    commentAuthorName: 'سارة',
    content: 'شكراً لمشاركتك',
    isOfficialReply: false,
  });
  assert.equal(normal.type, 'community_comment');
  assert.equal(
    normal.body,
    'قام سارة بالتعليق على منشورك في سند ثيرابي، اضغط لمراجعة التفاعلات على منشورك',
  );
  assert.equal(normal.route, '/community?postId=p1');
});

test('shouldNotifyOnReaction delivers instantly for other users (including anonymous posts) and skips self', () => {
  assert.equal(REACTION_DIGEST_COOLDOWN_MS, 0);
  assert.equal(
    shouldNotifyOnReaction({
      postAuthorId: 'u1',
      reactorId: 'u1',
    }),
    false,
  );
  assert.equal(
    shouldNotifyOnReaction({
      postAuthorId: 'u1',
      reactorId: 'u2',
    }),
    true,
  );
  assert.equal(
    shouldSendReactionDigest({
      postAuthorId: 'u1',
      reactorId: 'u2',
      isPostAnonymous: true,
      lastDigestSentAtMs: Date.now() - 1000,
      nowMs: Date.now(),
    }),
    true,
  );
});

test('buildReactionNotification differentiates like vs other reactions and includes deep link', () => {
  const likeNotif = buildReactionNotification({
    postId: 'p42',
    reactorName: 'أحمد',
    reactionType: 'like',
  });
  assert.equal(likeNotif.route, '/community?postId=p42');
  assert.equal(likeNotif.type, 'community_reaction');
  assert.equal(
    likeNotif.body,
    'قام أحمد بالإعجاب بمنشورك في سند ثيرابي، اضغط لمراجعة التفاعلات على منشورك',
  );

  const supportNotif = buildReactionNotification({
    postId: 'p42',
    reactorName: 'منى',
    reactionType: 'support',
  });
  assert.equal(supportNotif.route, '/community?postId=p42');
  assert.equal(
    supportNotif.body,
    'قام منى بالتفاعل مع منشورك في سند ثيرابي، اضغط لمراجعة التفاعلات على منشورك',
  );

  const o = buildOfficialPostNotification({
    postId: 'p99',
    content: 'نصيحة اليوم للنوم الهادئ',
  });
  assert.equal(o.route, '/community?tab=official&postId=p99');
  assert.equal(o.type, 'official_sanad_post');
});

test('selectCoCommenterRecipients dedupes and skips post author + new commenter', () => {
  const ids = selectCoCommenterRecipients({
    commentAuthorIds: ['a', 'b', 'a', 'author', 'me', '', null, 'c'],
    postAuthorId: 'author',
    commentAuthorId: 'me',
  });
  assert.deepEqual(ids, ['a', 'b', 'c']);
  assert.deepEqual(
    selectCoCommenterRecipients({ commentAuthorIds: ['x', 'y', 'z'], limit: 2 }),
    ['x', 'y']
  );
  assert.deepEqual(selectCoCommenterRecipients({ commentAuthorIds: undefined }), []);
});

test('buildCoCommentNotification names the commenter and routes to the post', () => {
  const n = buildCoCommentNotification({ postId: 'p1', commentAuthorName: 'سارة' });
  assert.equal(n.type, 'community_comment');
  assert.equal(n.route, '/community?postId=p1');
  assert.match(n.body, /سارة/);
  const official = buildCoCommentNotification({ postId: 'p1', isOfficialReply: true });
  assert.match(official.body, /فريق سند ثيرابي/);
});

test('shouldBroadcastCommunityPost filters drafts, hidden, deleted, and muted posts', () => {
  const { shouldBroadcastCommunityPost } = require('../lib/communityNotifications');
  assert.equal(shouldBroadcastCommunityPost({ content: 'أهلاً بالجميع' }), true);
  assert.equal(shouldBroadcastCommunityPost({ notify_users: false }), false);
  assert.equal(shouldBroadcastCommunityPost({ is_hidden: true }), false);
  assert.equal(shouldBroadcastCommunityPost({ is_deleted: true }), false);
  assert.equal(shouldBroadcastCommunityPost({ status: 'draft' }), false);
  assert.equal(shouldBroadcastCommunityPost(null), false);
});

test('buildCommunityPostNotification produces Arabic invite title, snippet, and deep link', () => {
  const { buildCommunityPostNotification } = require('../lib/communityNotifications');
  const n = buildCommunityPostNotification({
    postId: 'post_777',
    content: 'أشارككم تجربتي اليوم مع تمارين التنفس العميق وكيف ساعدتني أهدأ قبل النوم',
  });
  assert.equal(n.title, 'منشور جديد في المجتمع.. كن أول من يترك تعليقاً');
  assert.equal(n.type, 'community');
  assert.equal(n.subtype, 'community_new_post');
  assert.equal(n.route, '/community?postId=post_777');
  assert.match(n.body, /تمارين التنفس/);

  const fallback = buildCommunityPostNotification({ postId: 'post_778', content: '   ' });
  assert.ok(fallback.body.length > 0);
});
