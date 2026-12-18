'use strict';

// Instant delivery for community reactions (no 60-minute suppression window).
const REACTION_DIGEST_COOLDOWN_MS = 0;

/**
 * Pure notification decision helpers for Sanad Community notifications.
 * Notifications are always delivered privately to `postAuthorId` only
 * (never exposing identity on anonymous posts).
 */
function shouldNotifyOnComment({
  postAuthorId,
  commentAuthorId,
}) {
  if (!postAuthorId) return false;
  if (postAuthorId === commentAuthorId) return false;
  return true;
}

function buildCommentNotification({
  postId,
  commentAuthorName,
  isOfficialReply,
}) {
  if (isOfficialReply) {
    return {
      title: 'رد رسمي من سند ثيرابي',
      body: 'قام فريق سند ثيرابي بالتعليق على منشورك في سند ثيرابي، اضغط لمراجعة التفاعلات على منشورك',
      type: 'community_official_reply',
      route: `/community?postId=${postId}`,
    };
  }
  const actor = String(commentAuthorName || 'عضو في المجتمع').trim() || 'عضو في المجتمع';
  return {
    title: 'تعليق جديد على منشورك',
    body: `قام ${actor} بالتعليق على منشورك في سند ثيرابي، اضغط لمراجعة التفاعلات على منشورك`,
    type: 'community_comment',
    route: `/community?postId=${postId}`,
  };
}

/**
 * People who already commented on the post (excluding the new comment's
 * author and the post author, who gets the dedicated notification).
 */
function selectCoCommenterRecipients({
  commentAuthorIds,
  postAuthorId,
  commentAuthorId,
  limit = 50,
}) {
  const out = [];
  const seen = new Set([postAuthorId, commentAuthorId].filter(Boolean));
  for (const raw of commentAuthorIds || []) {
    const id = typeof raw === 'string' ? raw.trim() : '';
    if (!id || seen.has(id)) continue;
    seen.add(id);
    out.push(id);
    if (out.length >= limit) break;
  }
  return out;
}

function buildCoCommentNotification({ postId, commentAuthorName, isOfficialReply }) {
  const fallback = 'عضو في المجتمع';
  const actor = isOfficialReply
    ? 'فريق سند ثيرابي'
    : String(commentAuthorName || fallback).trim() || fallback;
  return {
    title: 'تعليق جديد على منشور علّقت عليه',
    body: `قام ${actor} بالتعليق على منشور شاركت فيه بتعليقك في سند ثيرابي، اضغط لمتابعة النقاش`,
    type: 'community_comment',
    route: `/community?postId=${postId}`,
  };
}

function shouldNotifyOnReaction({
  postAuthorId,
  reactorId,
}) {
  if (!postAuthorId) return false;
  if (postAuthorId === reactorId) return false;
  return true;
}

// Backward-compatible alias for older callers/tests.
function shouldSendReactionDigest({
  postAuthorId,
  reactorId,
}) {
  return shouldNotifyOnReaction({ postAuthorId, reactorId });
}

function buildReactionNotification({ postId, reactorName, reactionType }) {
  const actor = String(reactorName || 'عضو في المجتمع').trim() || 'عضو في المجتمع';
  const normalizedType = String(reactionType || 'like').trim().toLowerCase();
  const isLike = normalizedType === '' || normalizedType === 'like';
  return {
    title: isLike ? 'إعجاب جديد بمنشورك' : 'تفاعل جديد مع منشورك',
    body: isLike
      ? `قام ${actor} بالإعجاب بمنشورك في سند ثيرابي، اضغط لمراجعة التفاعلات على منشورك`
      : `قام ${actor} بالتفاعل مع منشورك في سند ثيرابي، اضغط لمراجعة التفاعلات على منشورك`,
    type: 'community_reaction',
    route: `/community?postId=${postId}`,
  };
}

function buildOfficialPostNotification({ postId, content }) {
  const snippet = String(content || '').trim();
  const preview = snippet.length > 85 ? `${snippet.slice(0, 85)}...` : snippet;
  return {
    title: 'منشور جديد من سند ثيرابي',
    body: preview || 'توجيه جديد متاح الآن في قسم منشورات سند ثيرابي.',
    type: 'official_sanad_post',
    route: `/community?tab=official&postId=${postId}`,
  };
}

function shouldBroadcastCommunityPost(post) {
  if (!post || typeof post !== 'object') return false;
  if (post.notify_users === false) return false;
  if (post.is_hidden === true || post.is_deleted === true) return false;
  const status = String(post.status || '').trim().toLowerCase();
  if (status === 'draft' || status === 'hidden' || status === 'deleted') {
    return false;
  }
  return true;
}

function buildCommunityPostNotification({ postId, content }) {
  const snippet = String(content || '').replace(/\s+/g, ' ').trim();
  const preview = snippet.length > 85 ? `${snippet.slice(0, 85)}...` : snippet;
  return {
    title: 'منشور جديد في المجتمع.. كن أول من يترك تعليقاً',
    body: preview || 'انضم للنقاش وشارك بدعمك في مجتمع سند ثيرابي.',
    // Keep type='community' so currently installed mobile builds route directly to postId
    type: 'community',
    subtype: 'community_new_post',
    route: `/community?postId=${postId}`,
  };
}

module.exports = {
  REACTION_DIGEST_COOLDOWN_MS,
  shouldNotifyOnComment,
  buildCommentNotification,
  selectCoCommenterRecipients,
  buildCoCommentNotification,
  shouldNotifyOnReaction,
  shouldSendReactionDigest,
  buildReactionNotification,
  buildOfficialPostNotification,
  shouldBroadcastCommunityPost,
  buildCommunityPostNotification,
};
