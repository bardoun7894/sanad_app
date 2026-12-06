'use strict';

const admin = require('firebase-admin');
const functions = require('firebase-functions');
const {
  shouldNotifyOnComment,
  buildCommentNotification,
  shouldNotifyOnReaction,
  buildReactionNotification,
  buildOfficialPostNotification,
} = require('./communityNotifications');

const {
  shouldDeliverPush,
  extractUserFcmTokens,
} = require('./hookedRetention');

const HIGH_PRIORITY_DELIVERY_OPTIONS = {
  // HIGH priority so Android delivers immediately instead of holding in Doze,
  // matching the high-importance 'sanad_chat_channel' created in fcm_service.dart.
  android: {
    priority: 'high',
    notification: {
      sound: 'default',
      channelId: 'sanad_chat_channel',
    },
  },
  apns: {
    headers: {
      'apns-priority': '10',
      'apns-push-type': 'alert',
    },
    payload: {
      aps: {
        sound: 'default',
      },
    },
  },
};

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

    const baseMessage = {
      notification: { title: payload.title, body: payload.body },
      data: dataPayload,
      ...HIGH_PRIORITY_DELIVERY_OPTIONS,
    };

    if (tokens.length === 1) {
      await admin.messaging().send({
        token: tokens[0],
        ...baseMessage,
      });
    } else {
      await admin.messaging().sendEachForMulticast({
        tokens,
        ...baseMessage,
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
      const afterData = change.after.data() || {};
      const afterList = Array.isArray(afterData.reactions) ? afterData.reactions : [];

      // Only notify when a new reaction was added (ignore removals/toggles off).
      const beforeSet = new Set(beforeList);
      const addedReactions = afterList.filter((r) => !beforeSet.has(r));
      if (addedReactions.length === 0) return null;
      const addedReactionType = addedReactions[addedReactions.length - 1];

      const postId = context.params.postId;
      const reactorId = context.params.reactorId;
      const postRef = db.collection('posts').doc(postId);
      const postDoc = await postRef.get();
      if (!postDoc.exists) return null;
      const post = postDoc.data() || {};

      if (
        !shouldNotifyOnReaction({
          postAuthorId: post.author_id,
          reactorId,
        })
      ) {
        return null;
      }

      let reactorName =
        typeof afterData.reactor_name === 'string' && afterData.reactor_name.trim().length > 0
          ? afterData.reactor_name.trim()
          : null;
      if (!reactorName) {
        const reactorDoc = await db.collection('users').doc(reactorId).get();
        reactorName = reactorDoc.exists
          ? reactorDoc.data().display_name || reactorDoc.data().name
          : null;
      }

      const payload = buildReactionNotification({
        postId,
        reactorName,
        reactionType: addedReactionType,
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
          reactor_id: reactorId,
          reaction_type: String(addedReactionType || 'like'),
        },
        created_at: admin.firestore.FieldValue.serverTimestamp(),
      });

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
          ...HIGH_PRIORITY_DELIVERY_OPTIONS,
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
