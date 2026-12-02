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
    projectId: 'demo-sanad-gamification-rules',
    firestore: {
      rules: fs.readFileSync(path.join(__dirname, '../../firestore.rules'), 'utf8'),
    },
  });
});

after(async () => env?.cleanup());
beforeEach(async () => env.clearFirestore());

const patientDb = () =>
  env.authenticatedContext('patient1', { admin: false }).firestore();
const otherUserDb = () =>
  env.authenticatedContext('patient2', { admin: false }).firestore();
const therapistDb = () =>
  env.authenticatedContext('therapist1', { admin: false }).firestore();
const adminDb = () =>
  env.authenticatedContext('staff1', { admin: true }).firestore();

async function seedPatientAndGamification() {
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, 'users/patient1'), {
      role: 'user',
      name: 'Patient One',
      assigned_therapist_id: 'therapist1',
    });
    await setDoc(doc(db, 'users/therapist1'), {
      role: 'therapist',
      name: 'Dr. Therapist',
    });
    await setDoc(doc(db, 'users/patient1/monthly_challenge_logs/2026-12-01'), {
      year_month: '2026-12',
      status: 'started',
      challenge_id: 'monthly_2026-12_01',
    });
    await setDoc(doc(db, 'users/patient1/monthly_badges/2026-11'), {
      year_month: '2026-11',
      tier: 'gold',
      completed_days: 30,
      total_days: 30,
    });
    await setDoc(doc(db, 'users/patient1/gamification/summary'), {
      current_streak: 7,
      longest_streak: 14,
      completed_this_month: 7,
    });
  });
}

test('owner cannot forge equipped_badge_tier or equipped_badge_month on create or update', async () => {
  await assertFails(
    setDoc(doc(patientDb(), 'users/patient1'), {
      role: 'user',
      name: 'Patient One',
      equipped_badge_tier: 'gold',
    })
  );
  await assertFails(
    setDoc(doc(patientDb(), 'users/patient1'), {
      role: 'user',
      name: 'Patient One',
      equipped_badge_month: '2026-12',
    })
  );

  await seedPatientAndGamification();
  await assertSucceeds(
    updateDoc(doc(patientDb(), 'users/patient1'), { name: 'Updated Name' })
  );
  await assertFails(
    updateDoc(doc(patientDb(), 'users/patient1'), { equipped_badge_tier: 'gold' })
  );
  await assertFails(
    updateDoc(doc(patientDb(), 'users/patient1'), { equipped_badge_month: '2026-12' })
  );
});

test('monthly_challenge_logs: owner/assigned-therapist/admin read; only admin writes', async () => {
  await seedPatientAndGamification();

  await assertSucceeds(
    getDoc(doc(patientDb(), 'users/patient1/monthly_challenge_logs/2026-12-01'))
  );
  await assertSucceeds(
    getDoc(doc(therapistDb(), 'users/patient1/monthly_challenge_logs/2026-12-01'))
  );
  await assertSucceeds(
    getDoc(doc(adminDb(), 'users/patient1/monthly_challenge_logs/2026-12-01'))
  );
  await assertFails(
    getDoc(doc(otherUserDb(), 'users/patient1/monthly_challenge_logs/2026-12-01'))
  );

  // Client cannot self-complete or tamper with timer ledger
  await assertFails(
    setDoc(doc(patientDb(), 'users/patient1/monthly_challenge_logs/2026-12-02'), {
      status: 'completed',
    })
  );
  await assertFails(
    updateDoc(doc(patientDb(), 'users/patient1/monthly_challenge_logs/2026-12-01'), {
      status: 'completed',
    })
  );
  await assertFails(
    deleteDoc(doc(patientDb(), 'users/patient1/monthly_challenge_logs/2026-12-01'))
  );

  await assertSucceeds(
    updateDoc(doc(adminDb(), 'users/patient1/monthly_challenge_logs/2026-12-01'), {
      status: 'completed',
    })
  );
});

test('monthly_badges: owner/assigned-therapist/admin read; owner cannot forge badges', async () => {
  await seedPatientAndGamification();

  await assertSucceeds(getDoc(doc(patientDb(), 'users/patient1/monthly_badges/2026-11')));
  await assertSucceeds(getDoc(doc(therapistDb(), 'users/patient1/monthly_badges/2026-11')));
  await assertFails(getDoc(doc(otherUserDb(), 'users/patient1/monthly_badges/2026-11')));

  await assertFails(
    setDoc(doc(patientDb(), 'users/patient1/monthly_badges/2026-12'), {
      tier: 'gold',
      completed_days: 31,
      total_days: 31,
    })
  );
  await assertSucceeds(
    setDoc(doc(adminDb(), 'users/patient1/monthly_badges/2026-12'), {
      tier: 'silver',
      completed_days: 22,
      total_days: 31,
    })
  );
});

test('gamification/summary: owner/assigned-therapist/admin read; owner cannot tamper with streaks', async () => {
  await seedPatientAndGamification();

  await assertSucceeds(getDoc(doc(patientDb(), 'users/patient1/gamification/summary')));
  await assertSucceeds(getDoc(doc(therapistDb(), 'users/patient1/gamification/summary')));
  await assertFails(getDoc(doc(otherUserDb(), 'users/patient1/gamification/summary')));

  await assertFails(
    updateDoc(doc(patientDb(), 'users/patient1/gamification/summary'), {
      current_streak: 999,
    })
  );
  await assertSucceeds(
    updateDoc(doc(adminDb(), 'users/patient1/gamification/summary'), {
      current_streak: 8,
    })
  );
});

test('wallet_transactions: owner and admin read; client cannot forge gold coins', async () => {
  await seedPatientAndGamification();
  await env.withSecurityRulesDisabled(async (ctx) => {
    await setDoc(
      doc(ctx.firestore(), 'users/patient1/wallet_transactions/2026-12-01'),
      {
        uid: 'patient1',
        type: 'challenge_reward',
        amount: 1,
        date_key: '2026-12-01',
        balance_after: 1,
      }
    );
  });

  await assertSucceeds(
    getDoc(doc(patientDb(), 'users/patient1/wallet_transactions/2026-12-01'))
  );
  await assertSucceeds(
    getDoc(doc(adminDb(), 'users/patient1/wallet_transactions/2026-12-01'))
  );
  await assertFails(
    getDoc(doc(otherUserDb(), 'users/patient1/wallet_transactions/2026-12-01'))
  );

  // Client cannot forge or delete coin transactions
  await assertFails(
    setDoc(doc(patientDb(), 'users/patient1/wallet_transactions/2026-12-02'), {
      amount: 999,
    })
  );
  await assertFails(
    deleteDoc(doc(patientDb(), 'users/patient1/wallet_transactions/2026-12-01'))
  );

  // Admin can write
  await assertSucceeds(
    setDoc(doc(adminDb(), 'users/patient1/wallet_transactions/2026-12-02'), {
      uid: 'patient1',
      type: 'challenge_reward',
      amount: 1,
      balance_after: 2,
    })
  );
});
