'use strict';

const admin = require('firebase-admin');
const functions = require('firebase-functions');
const {
  shouldNotifyOnComment,
  buildCommentNotification,
  selectCoCommenterRecipients,
  buildCoCommentNotification,
  shouldNotifyOnReaction,
  buildReactionNotification,
  buildOfficialPostNotification,
  shouldBroadcastCommunityPost,
  buildCommunityPostNotification,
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

function notificationDoc(userId, payload, postId, commentId, isOfficialReply) {
  return {
    user_id: userId,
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
      comment_id: commentId,
      is_official_reply: isOfficialReply,
    },
    created_at: admin.firestore.FieldValue.serverTimestamp(),
  };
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
      const commentId = context.params.commentId;
      const notifyPostAuthor = shouldNotifyOnComment({
        postAuthorId: post.author_id,
        commentAuthorId: comment.author_id,
      });

      if (notifyPostAuthor) {
        const payload = buildCommentNotification({
          postId,
          commentAuthorName: comment.author_name,
          isOfficialReply,
        });
        await db.collection('notifications').add(
          notificationDoc(post.author_id, payload, postId, commentId, isOfficialReply)
        );
        await sendUserFcm(db, post.author_id, { ...payload, postId });
      }

      // Also tell everyone else who already commented on this post.
      const others = await db
        .collection('posts')
        .doc(postId)
        .collection('comments')
        .select('author_id')
        .limit(500)
        .get();
      const recipients = selectCoCommenterRecipients({
        commentAuthorIds: others.docs
          .filter((d) => d.id !== commentId)
          .map((d) => d.get('author_id')),
        postAuthorId: post.author_id,
        commentAuthorId: comment.author_id,
      });
      if (recipients.length === 0) return null;

      const coPayload = buildCoCommentNotification({
        postId,
        commentAuthorName: comment.author_name,
        isOfficialReply,
      });
      const batch = db.batch();
      for (const uid of recipients) {
        batch.set(
          db.collection('notifications').doc(),
          notificationDoc(uid, coPayload, postId, commentId, isOfficialReply)
        );
      }
      await batch.commit();
      await Promise.all(
        recipients.map((uid) => sendUserFcm(db, uid, { ...coPayload, postId }))
      );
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

async function broadcastCommunityPostFcm(db, { postId, authorId, payload }) {
  try {
    const snap = await db.collection('user_fcm_tokens').get();
    if (!snap || snap.empty) return { sentBatches: 0, tokenCount: 0 };

    const tokenSet = new Set();
    for (const doc of snap.docs) {
      if (authorId && doc.id === authorId) continue;
      const data = doc.data() || {};
      const settings = data.notification_settings || {};
      if (settings.community_enabled === false) continue;
      const tokens = extractUserFcmTokens(data, null);
      for (const token of tokens) {
        if (token) tokenSet.add(token);
      }
    }

    const allTokens = Array.from(tokenSet);
    if (allTokens.length === 0) return { sentBatches: 0, tokenCount: 0 };

    const baseMessage = {
      notification: { title: payload.title, body: payload.body },
      data: {
        type: String(payload.type || 'community'),
        subtype: String(payload.subtype || 'community_new_post'),
        action_route: String(payload.route || `/community?postId=${postId}`),
        route: String(payload.route || `/community?postId=${postId}`),
        post_id: String(postId || ''),
        author_id: String(authorId || ''),
      },
      ...HIGH_PRIORITY_DELIVERY_OPTIONS,
    };

    const BATCH_SIZE = 500;
    let sentBatches = 0;
    for (let i = 0; i < allTokens.length; i += BATCH_SIZE) {
      const chunk = allTokens.slice(i, i + BATCH_SIZE);
      await admin.messaging().sendEachForMulticast({
        tokens: chunk,
        ...baseMessage,
      });
      sentBatches += 1;
    }
    return { sentBatches, tokenCount: allTokens.length };
  } catch (err) {
    console.warn('broadcastCommunityPostFcm skipped:', err.message);
    return { sentBatches: 0, tokenCount: 0 };
  }
}

  const onOfficialSanadPostCreated = functions.firestore
    .document('posts/{postId}')
    .onCreate(async (snap, context) => {
      const post = snap.data() || {};
      if (post.notify_users === false) return null;

      const postId = context.params.postId;

      if (post.post_source === 'sanad_official') {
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
      }

      // Regular community post: notify all users (excluding author) so they can
      // be the first to comment and tap directly into the post.
      if (!shouldBroadcastCommunityPost(post)) return null;

      const payload = buildCommunityPostNotification({
        postId,
        content: post.content,
      });
      await broadcastCommunityPostFcm(db, {
        postId,
        authorId: String(post.author_id || ''),
        payload,
      });

      return null;
    });

  return {
    onCommunityCommentCreated,
    onCommunityReactionWritten,
    onOfficialSanadPostCreated,
  };
}

module.exports = { createCommunityNotificationHandlers };
