'use strict';

const REACTION_DIGEST_COOLDOWN_MS = 60 * 60 * 1000; // 60 minutes

/**
 * Pure notification decision helpers for Spec 009 (Community Redesign).
 */
function shouldNotifyOnComment({
  postAuthorId,
  commentAuthorId,
  isPostAnonymous,
  isOfficialReply,
}) {
  if (!postAuthorId) return false;
  if (postAuthorId === commentAuthorId) return false;
  // Official Sanad replies can still notify even if post was anonymous
  // because notifications are delivered privately to postAuthorId only.
  if (isPostAnonymous && !isOfficialReply) return false;
  return true;
}

function buildCommentNotification({
  postId,
  commentAuthorName,
  content,
  isOfficialReply,
}) {
  const snippet = String(content || '').trim();
  const preview = snippet.length > 72 ? `${snippet.slice(0, 72)}...` : snippet;
  if (isOfficialReply) {
    return {
      title: 'رد رسمي من سند ثيرابي',
      body: preview || 'رد فريق سند ثيرابي على منشورك.',
      type: 'community_official_reply',
      route: `/community?postId=${postId}`,
    };
  }
  const actor = String(commentAuthorName || 'عضو في المجتمع').trim();
  return {
    title: 'تعليق جديد على منشورك',
    body: `${actor}: ${preview}`,
    type: 'community_comment',
    route: `/community?postId=${postId}`,
  };
}

function shouldSendReactionDigest({
  postAuthorId,
  reactorId,
  isPostAnonymous,
  lastDigestSentAtMs,
  nowMs,
}) {
  if (!postAuthorId) return false;
  if (postAuthorId === reactorId) return false;
  if (isPostAnonymous) return false;
  if (
    typeof lastDigestSentAtMs === 'number' &&
    nowMs - lastDigestSentAtMs < REACTION_DIGEST_COOLDOWN_MS
  ) {
    return false;
  }
  return true;
}

function buildReactionNotification({ postId, reactorName }) {
  const actor = String(reactorName || 'عضو في المجتمع').trim();
  return {
    title: 'تفاعل جديد مع منشورك',
    body: `تفاعل ${actor} مع منشورك في المجتمع.`,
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

module.exports = {
  REACTION_DIGEST_COOLDOWN_MS,
  shouldNotifyOnComment,
  buildCommentNotification,
  shouldSendReactionDigest,
  buildReactionNotification,
  buildOfficialPostNotification,
};
