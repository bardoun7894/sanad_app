'use strict';

const admin = require('firebase-admin');
const functions = require('firebase-functions');
const {
  shouldNotifyOnComment,
  buildCommentNotification,
  shouldSendReactionDigest,
  buildReactionNotification,
  buildOfficialPostNotification,
} = require('./communityNotifications');

const {
  shouldDeliverPush,
  extractUserFcmTokens,
} = require('./hookedRetention');

async function sendUserFcm(db, userId, payload) {
  try {
    const [userDoc, tokenDoc] = await Promise.all([
      db.collection('users').doc(userId).get(),
      db.collection('user_fcm_tokens').doc(userId).get(),
    ]);
    const userData = userDoc.exists ? userDoc.data() : null;
    if (!shouldDeliverPush(userData, payload.type || 'community')) {
      return;
    }

    const tokens = extractUserFcmTokens(
      tokenDoc.exists ? tokenDoc.data() : null,
      userData
    );
    if (tokens.length === 0) return;

    const dataPayload = {
      type: String(payload.type || 'community'),
      action_route: String(payload.route || '/community'),
      route: String(payload.route || '/community'),
      post_id: String(payload.postId || ''),
    };

    if (tokens.length === 1) {
      await admin.messaging().send({
        token: tokens[0],
        notification: { title: payload.title, body: payload.body },
        data: dataPayload,
      });
    } else {
      await admin.messaging().sendEachForMulticast({
        tokens,
        notification: { title: payload.title, body: payload.body },
        data: dataPayload,
      });
    }
  } catch (err) {
    console.warn('communityNotification FCM skipped:', err.message);
  }
}

function createCommunityNotificationHandlers(db) {
  const onCommunityCommentCreated = functions.firestore
    .document('posts/{postId}/comments/{commentId}')
    .onCreate(async (snap, context) => {
      const postId = context.params.postId;
      const comment = snap.data() || {};
      const postDoc = await db.collection('posts').doc(postId).get();
      if (!postDoc.exists) return null;
      const post = postDoc.data() || {};

      const isOfficialReply = comment.is_official_reply === true;
      if (
        !shouldNotifyOnComment({
          postAuthorId: post.author_id,
          commentAuthorId: comment.author_id,
          isPostAnonymous: post.is_anonymous === true,
          isOfficialReply,
        })
      ) {
        return null;
      }

      const payload = buildCommentNotification({
        postId,
        commentAuthorName: comment.author_name,
        content: comment.content,
        isOfficialReply,
      });

      await db.collection('notifications').add({
        user_id: post.author_id,
        title: payload.title,
        body: payload.body,
        type: payload.type,
        is_read: false,
        action_route: payload.route,
        route: payload.route,
        data: {
          type: payload.type,
          action_route: payload.route,
          post_id: postId,
          comment_id: context.params.commentId,
          is_official_reply: isOfficialReply,
        },
        created_at: admin.firestore.FieldValue.serverTimestamp(),
      });

      await sendUserFcm(db, post.author_id, { ...payload, postId });
      return null;
    });

  const onCommunityReactionWritten = functions.firestore
    .document('posts/{postId}/user_reactions/{reactorId}')
    .onWrite(async (change, context) => {
      if (!change.after.exists) return null;
      const beforeList = (change.before.exists && change.before.data().reactions) || [];
      const afterList = change.after.data().reactions || [];
      // Only notify when a reaction was added (not removed).
      if (afterList.length <= beforeList.length) return null;

      const postId = context.params.postId;
      const reactorId = context.params.reactorId;
      const postRef = db.collection('posts').doc(postId);
      const postDoc = await postRef.get();
      if (!postDoc.exists) return null;
      const post = postDoc.data() || {};

      const nowMs = Date.now();
      const lastDigestMs = post.last_reaction_digest_ms || null;
      if (
        !shouldSendReactionDigest({
          postAuthorId: post.author_id,
          reactorId,
          isPostAnonymous: post.is_anonymous === true,
          lastDigestSentAtMs: lastDigestMs,
          nowMs,
        })
      ) {
        return null;
      }

      const reactorDoc = await db.collection('users').doc(reactorId).get();
      const reactorName = reactorDoc.exists
        ? reactorDoc.data().display_name || reactorDoc.data().name
        : null;

      const payload = buildReactionNotification({ postId, reactorName });
      const batch = db.batch();
      batch.set(db.collection('notifications').doc(), {
        user_id: post.author_id,
        title: payload.title,
        body: payload.body,
        type: payload.type,
        is_read: false,
        action_route: payload.route,
        route: payload.route,
        data: {
          type: payload.type,
          action_route: payload.route,
          post_id: postId,
          reactor_id: reactorId,
        },
        created_at: admin.firestore.FieldValue.serverTimestamp(),
      });
      batch.update(postRef, { last_reaction_digest_ms: nowMs });
      await batch.commit();

      await sendUserFcm(db, post.author_id, { ...payload, postId });
      return null;
    });

  const onOfficialSanadPostCreated = functions.firestore
    .document('posts/{postId}')
    .onCreate(async (snap, context) => {
      const post = snap.data() || {};
      if (post.post_source !== 'sanad_official') return null;
      if (post.notify_users === false) return null;

      const postId = context.params.postId;
      const payload = buildOfficialPostNotification({
        postId,
        content: post.content,
      });

      try {
        await admin.messaging().send({
          topic: 'official_sanad_posts',
          notification: { title: payload.title, body: payload.body },
          data: {
            type: payload.type,
            action_route: payload.route,
            route: payload.route,
            post_id: postId,
          },
        });
      } catch (err) {
        console.warn('onOfficialSanadPostCreated topic FCM skipped:', err.message);
      }

      return null;
    });

  return {
    onCommunityCommentCreated,
    onCommunityReactionWritten,
    onOfficialSanadPostCreated,
  };
}

module.exports = { createCommunityNotificationHandlers };
