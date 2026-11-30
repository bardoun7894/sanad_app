'use strict';

const { test, before, after, beforeEach } = require('node:test');
const fs = require('node:fs');
const path = require('node:path');
const {
  initializeTestEnvironment,
  assertFails,
  assertSucceeds,
} = require('@firebase/rules-unit-testing');
const { doc, getDoc, setDoc, updateDoc, deleteDoc } = require('firebase/firestore');

let env;

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-sanad-community-rules',
    firestore: {
      rules: fs.readFileSync(path.join(__dirname, '../../firestore.rules'), 'utf8'),
    },
  });
});

after(async () => env?.cleanup());
beforeEach(async () => env.clearFirestore());

const user1Db = () => env.authenticatedContext('user1', { admin: false }).firestore();
const user2Db = () => env.authenticatedContext('user2', { admin: false }).firestore();
const adminDb = () => env.authenticatedContext('staff1', { admin: true }).firestore();
const anonDb = () => env.unauthenticatedContext().firestore();

async function seedPost(id = 'post1', overrides = {}) {
  await env.withSecurityRulesDisabled(async (ctx) => {
    await setDoc(doc(ctx.firestore(), `posts/${id}`), {
      author_id: 'user1',
      post_source: 'people',
      content: 'Feeling calmer today after breathing practice.',
      reactions: { like: 1 },
      comments_count: 0,
      ...overrides,
    });
  });
}

test('regular users can create text-only people posts but cannot attach image_url or sanad_official', async () => {
  await assertSucceeds(
    setDoc(doc(user1Db(), 'posts/p_ok'), {
      author_id: 'user1',
      post_source: 'people',
      content: 'Sharing a mindful moment.',
    })
  );

  // Empty or null image_url is still text-only
  await assertSucceeds(
    setDoc(doc(user1Db(), 'posts/p_empty_img'), {
      author_id: 'user1',
      post_source: 'people',
      content: 'No image attached.',
      image_url: '',
    })
  );

  // Regular user attaching image_url is blocked
  await assertFails(
    setDoc(doc(user1Db(), 'posts/p_img_blocked'), {
      author_id: 'user1',
      post_source: 'people',
      content: 'Trying to upload an image',
      image_url: 'https://example.com/photo.jpg',
    })
  );

  // Regular user impersonating sanad_official is blocked
  await assertFails(
    setDoc(doc(user1Db(), 'posts/p_official_blocked'), {
      author_id: 'user1',
      post_source: 'sanad_official',
      content: 'Fake official announcement',
    })
  );

  // Regular user forging another author_id is blocked
  await assertFails(
    setDoc(doc(user1Db(), 'posts/p_forged'), {
      author_id: 'user2',
      post_source: 'people',
      content: 'Spoofed author',
    })
  );

  // Unauthenticated cannot create
  await assertFails(
    setDoc(doc(anonDb(), 'posts/p_anon'), {
      author_id: 'anon',
      post_source: 'people',
      content: 'Unauthenticated',
    })
  );
});

test('admins can publish official Sanad Therapy posts with image_url', async () => {
  await assertSucceeds(
    setDoc(doc(adminDb(), 'posts/p_official'), {
      author_id: 'sanad_therapy',
      post_source: 'sanad_official',
      content: 'Weekly wellness guidance from Sanad.',
      image_url: 'https://storage.googleapis.com/sanad/official-1.jpg',
    })
  );
  await assertSucceeds(getDoc(doc(anonDb(), 'posts/p_official')));
});

test('author can edit text post but cannot escalate to official or add image_url; others only update engagement', async () => {
  await seedPost();

  await assertSucceeds(
    updateDoc(doc(user1Db(), 'posts/post1'), { content: 'Updated reflection.' })
  );
  await assertFails(
    updateDoc(doc(user1Db(), 'posts/post1'), {
      image_url: 'https://example.com/sneaky.jpg',
    })
  );
  await assertFails(
    updateDoc(doc(user1Db(), 'posts/post1'), { post_source: 'sanad_official' })
  );

  // Other user may update engagement counters only
  await assertSucceeds(
    updateDoc(doc(user2Db(), 'posts/post1'), {
      reactions: { like: 2 },
      comments_count: 1,
    })
  );
  await assertFails(
    updateDoc(doc(user2Db(), 'posts/post1'), { content: 'Tampered content' })
  );

  // Non-author cannot delete, author can delete
  await assertFails(deleteDoc(doc(user2Db(), 'posts/post1')));
  await assertSucceeds(deleteDoc(doc(user1Db(), 'posts/post1')));
});

test('comments enforce admin-only is_official_reply on create and update', async () => {
  await seedPost();

  await assertSucceeds(
    setDoc(doc(user2Db(), 'posts/post1/comments/c_regular'), {
      author_id: 'user2',
      content: 'Supporting you!',
      is_official_reply: false,
    })
  );

  // Regular user cannot create official reply
  await assertFails(
    setDoc(doc(user2Db(), 'posts/post1/comments/c_fake_official'), {
      author_id: 'user2',
      content: 'Official advice',
      is_official_reply: true,
    })
  );

  // Regular user cannot escalate existing comment to official reply
  await assertFails(
    updateDoc(doc(user2Db(), 'posts/post1/comments/c_regular'), {
      is_official_reply: true,
    })
  );

  // Admin can post official reply
  await assertSucceeds(
    setDoc(doc(adminDb(), 'posts/post1/comments/c_admin_official'), {
      author_id: 'staff1',
      content: 'Thank you for sharing with Sanad.',
      is_official_reply: true,
    })
  );
});

test('user_reactions enforces self-only writes', async () => {
  await seedPost();

  await assertSucceeds(
    setDoc(doc(user2Db(), 'posts/post1/user_reactions/user2'), { type: 'care' })
  );
  await assertFails(
    setDoc(doc(user2Db(), 'posts/post1/user_reactions/user1'), { type: 'angry' })
  );
});
