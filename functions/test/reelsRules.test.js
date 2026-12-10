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
    projectId: 'demo-sanad-reels-rules',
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

async function seedReels() {
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, 'reels/reel_pub'), {
      title: 'تنفس هادئ لمدة دقيقة',
      title_en: 'One-Minute Calm Breathing',
      video_url: 'https://storage.googleapis.com/sanad/reels/breath.mp4',
      is_published: true,
      order: 1,
      views_count: 10,
      likes_count: 2,
    });
    await setDoc(doc(db, 'reels/reel_draft'), {
      title: 'مسودة',
      title_en: 'Draft Reel',
      video_url: 'https://storage.googleapis.com/sanad/reels/draft.mp4',
      is_published: false,
      order: 2,
      views_count: 0,
      likes_count: 0,
    });
  });
}

test('published reels are publicly readable; drafts are admin-only', async () => {
  await seedReels();

  await assertSucceeds(getDoc(doc(anonDb(), 'reels/reel_pub')));
  await assertSucceeds(getDoc(doc(user1Db(), 'reels/reel_pub')));
  await assertSucceeds(getDoc(doc(adminDb(), 'reels/reel_pub')));

  await assertFails(getDoc(doc(anonDb(), 'reels/reel_draft')));
  await assertFails(getDoc(doc(user1Db(), 'reels/reel_draft')));
  await assertSucceeds(getDoc(doc(adminDb(), 'reels/reel_draft')));
});

test('only admins can create, delete, or edit metadata on reels', async () => {
  await seedReels();

  await assertFails(
    setDoc(doc(user1Db(), 'reels/reel_user'), {
      title: 'Unauthorized',
      is_published: true,
    })
  );
  await assertSucceeds(
    setDoc(doc(adminDb(), 'reels/reel_admin'), {
      title: 'Admin Reel',
      is_published: true,
      order: 3,
    })
  );

  // Regular user cannot mutate metadata or publish state
  await assertFails(
    updateDoc(doc(user1Db(), 'reels/reel_pub'), { title: 'Hacked title' })
  );
  await assertFails(
    updateDoc(doc(user1Db(), 'reels/reel_pub'), { is_published: false })
  );
  await assertFails(deleteDoc(doc(user1Db(), 'reels/reel_pub')));

  // Admin can update metadata and delete
  await assertSucceeds(
    updateDoc(doc(adminDb(), 'reels/reel_pub'), { title: 'Updated Calm Breathing' })
  );
  await assertSucceeds(deleteDoc(doc(adminDb(), 'reels/reel_admin')));
});

test('authenticated users can increment views_count and likes_count only', async () => {
  await seedReels();

  await assertSucceeds(
    updateDoc(doc(user1Db(), 'reels/reel_pub'), { views_count: 11 })
  );
  await assertSucceeds(
    updateDoc(doc(user1Db(), 'reels/reel_pub'), { likes_count: 3 })
  );
  await assertFails(
    updateDoc(doc(anonDb(), 'reels/reel_pub'), { views_count: 12 })
  );
  await assertFails(
    updateDoc(doc(user1Db(), 'reels/reel_pub'), {
      views_count: 12,
      video_url: 'https://evil.example/video.mp4',
    })
  );
});

test('reel likes subcollection allows authenticated reads and self-only writes', async () => {
  await seedReels();

  await assertSucceeds(
    setDoc(doc(user1Db(), 'reels/reel_pub/likes/user1'), { liked: true })
  );
  await assertSucceeds(getDoc(doc(user2Db(), 'reels/reel_pub/likes/user1')));
  await assertFails(getDoc(doc(anonDb(), 'reels/reel_pub/likes/user1')));

  // User2 cannot write or delete User1's like
  await assertFails(
    setDoc(doc(user2Db(), 'reels/reel_pub/likes/user1'), { liked: false })
  );
  await assertFails(deleteDoc(doc(user2Db(), 'reels/reel_pub/likes/user1')));

  // Owner and admin can remove like
  await assertSucceeds(deleteDoc(doc(user1Db(), 'reels/reel_pub/likes/user1')));
  await assertSucceeds(
    setDoc(doc(adminDb(), 'reels/reel_pub/likes/user2'), { liked: true })
  );
});
