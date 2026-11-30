'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const {
  REACTION_DIGEST_COOLDOWN_MS,
  shouldNotifyOnComment,
  buildCommentNotification,
  shouldSendReactionDigest,
  buildReactionNotification,
  buildOfficialPostNotification,
} = require('../lib/communityNotifications');

test('shouldNotifyOnComment skips self-comments and anonymous posts unless official reply', () => {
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
      postAuthorId: 'u1',
      commentAuthorId: 'u2',
      isPostAnonymous: true,
      isOfficialReply: false,
    }),
    false,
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

test('buildCommentNotification distinguishes official Sanad Therapy replies', () => {
  const official = buildCommentNotification({
    postId: 'p1',
    commentAuthorName: 'Sanad Therapy',
    content: 'نحن هنا لدعمك دائماً',
    isOfficialReply: true,
  });
  assert.equal(official.type, 'community_official_reply');
  assert.match(official.title, /سند ثيرابي/);

  const normal = buildCommentNotification({
    postId: 'p1',
    commentAuthorName: 'سارة',
    content: 'شكراً لمشاركتك',
    isOfficialReply: false,
  });
  assert.equal(normal.type, 'community_comment');
  assert.match(normal.body, /سارة/);
});

test('shouldSendReactionDigest enforces 60-minute throttle and skips anonymous/self', () => {
  const now = 1_700_000_000_000;
  assert.equal(
    shouldSendReactionDigest({
      postAuthorId: 'u1',
      reactorId: 'u2',
      isPostAnonymous: false,
      lastDigestSentAtMs: now - 10 * 60 * 1000,
      nowMs: now,
    }),
    false,
  );
  assert.equal(
    shouldSendReactionDigest({
      postAuthorId: 'u1',
      reactorId: 'u2',
      isPostAnonymous: false,
      lastDigestSentAtMs: now - REACTION_DIGEST_COOLDOWN_MS - 1,
      nowMs: now,
    }),
    true,
  );
});

test('buildReactionNotification and buildOfficialPostNotification include deep links', () => {
  const r = buildReactionNotification({ postId: 'p42', reactorName: 'أحمد' });
  assert.equal(r.route, '/community?postId=p42');

  const o = buildOfficialPostNotification({
    postId: 'p99',
    content: 'نصيحة اليوم للنوم الهادئ',
  });
  assert.equal(o.route, '/community?tab=official&postId=p99');
  assert.equal(o.type, 'official_sanad_post');
});
