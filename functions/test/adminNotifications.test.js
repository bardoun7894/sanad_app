'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const {
  AUDIENCE_SEGMENTS,
  matchesAudienceSegment,
  estimateAudienceCounts,
  validateCampaignPayload,
  buildNotificationDoc,
} = require('../lib/adminNotifications');

const NOW = new Date('2026-12-16T18:00:00Z');

const SAMPLE_USERS = [
  {
    uid: 'u-premium-active',
    role: 'user',
    name: 'Ahmed',
    phone: '+249900001',
    email: 'ahmed@example.com',
    is_premium: true,
    subscription_status: 'active',
    profile_completed: false, // stale flag must NOT mark user incomplete when name+phone+email exist
    last_active_at: new Date('2026-12-15T12:00:00Z'),
    fcm_token: 'tok-1',
  },
  {
    uid: 'u-free-incomplete',
    role: 'user',
    auth_provider: 'google',
    name: '',
    phone: '',
    email: 'No Email',
    is_premium: false,
    subscription_status: 'free',
    profile_completed: false,
    last_active_at: new Date('2026-11-20T12:00:00Z'),
  },
  {
    uid: 'u-free-inactive',
    role: 'user',
    display_name: 'User',
    name: 'Sara',
    phone: '+249900002',
    email: 'sara@example.com',
    is_premium: false,
    subscription_status: 'free',
    profile_completed: true,
    last_active_at: new Date('2026-11-01T12:00:00Z'),
    notifications_enabled: false,
    fcm_token: 'tok-disabled',
  },
  {
    uid: 'u-therapist',
    role: 'therapist',
    name: 'Dr. Layla',
    phone: '+249900003',
    email: 'layla@example.com',
    is_premium: false,
    profile_completed: true,
    last_active_at: new Date('2026-12-16T10:00:00Z'),
  },
  {
    uid: 'u-deleted',
    role: 'user',
    name: 'Deleted',
    is_deleted: true,
  },
  {
    uid: 'u-guest-anon',
    role: 'user',
    auth_provider: 'anonymous',
    name: '',
    phone: '',
    email: '',
  },
  {
    uid: 'u-demo-store',
    role: 'user',
    is_demo: true,
    name: 'Demo Reviewer',
    phone: '+1555000000',
    email: 'demo@example.com',
  },
];

test('matchesAudienceSegment accurately segments users', () => {
  const tokenUids = new Set(['u-therapist']);

  assert.equal(matchesAudienceSegment(SAMPLE_USERS[0], 'all', NOW, tokenUids), true);
  assert.equal(matchesAudienceSegment(SAMPLE_USERS[0], 'premium', NOW, tokenUids), true);
  assert.equal(matchesAudienceSegment(SAMPLE_USERS[0], 'free', NOW, tokenUids), false);
  assert.equal(matchesAudienceSegment(SAMPLE_USERS[0], 'incomplete_profile', NOW, tokenUids), false);
  assert.equal(matchesAudienceSegment(SAMPLE_USERS[0], 'active_7d', NOW, tokenUids), true);
  assert.equal(matchesAudienceSegment(SAMPLE_USERS[0], 'push_enabled', NOW, tokenUids), true);

  assert.equal(matchesAudienceSegment(SAMPLE_USERS[1], 'free', NOW, tokenUids), true);
  assert.equal(matchesAudienceSegment(SAMPLE_USERS[1], 'incomplete_profile', NOW, tokenUids), true);
  assert.equal(matchesAudienceSegment(SAMPLE_USERS[1], 'inactive_14d', NOW, tokenUids), true);
  assert.equal(matchesAudienceSegment(SAMPLE_USERS[1], 'push_enabled', NOW, tokenUids), false);

  assert.equal(matchesAudienceSegment(SAMPLE_USERS[2], 'incomplete_profile', NOW, tokenUids), false);
  assert.equal(matchesAudienceSegment(SAMPLE_USERS[2], 'push_enabled', NOW, tokenUids), false);
  assert.equal(matchesAudienceSegment(SAMPLE_USERS[2], 'inactive_14d', NOW, tokenUids), true);

  // Missing email only must be flagged as incomplete_profile
  assert.equal(
    matchesAudienceSegment(
      { uid: 'u-no-email', role: 'user', name: 'Tariq', phone: '+24991111', email: 'No Email' },
      'incomplete_profile',
      NOW,
      tokenUids
    ),
    true
  );

  assert.equal(matchesAudienceSegment(SAMPLE_USERS[3], 'therapists', NOW, tokenUids), true);
  assert.equal(matchesAudienceSegment(SAMPLE_USERS[3], 'free', NOW, tokenUids), false);
  assert.equal(matchesAudienceSegment(SAMPLE_USERS[3], 'push_enabled', NOW, tokenUids), true);

  assert.equal(matchesAudienceSegment(SAMPLE_USERS[4], 'all', NOW, tokenUids), false);
});

test('estimateAudienceCounts computes counts and push reachability for every segment', () => {
  const tokenUids = new Set(['u-therapist']);
  const estimate = estimateAudienceCounts(SAMPLE_USERS, NOW, tokenUids);

  assert.equal(estimate.totalUsers, 4);
  for (const seg of AUDIENCE_SEGMENTS) {
    assert.equal(typeof estimate.segmentCounts[seg], 'number');
    assert.equal(typeof estimate.pushReachableCounts[seg], 'number');
  }
  assert.equal(estimate.segmentCounts.all, 4);
  assert.equal(estimate.pushReachableCounts.all, 2);
  assert.equal(estimate.segmentCounts.premium, 1);
  assert.equal(estimate.segmentCounts.free, 2);
  assert.equal(estimate.segmentCounts.incomplete_profile, 1);
  assert.equal(estimate.segmentCounts.active_7d, 2);
  assert.equal(estimate.segmentCounts.inactive_14d, 2);
  assert.equal(estimate.segmentCounts.therapists, 1);
  assert.equal(estimate.segmentCounts.push_enabled, 2);
  assert.equal(estimate.notificationsOffCount, 1);
  assert.equal(estimate.excludedDemoOrGuestCount, 2);
});

test('validateCampaignPayload validates immediate and scheduled campaigns & deep links', () => {
  const immediate = validateCampaignPayload(
    {
      title: 'مقال جديد',
      body: 'اقرأ مقال إدارة القلق الآن',
      segment: 'premium',
      scheduleMode: 'now',
      actionRoute: '/content/item/art-42',
    },
    NOW
  );
  assert.equal(immediate.segment, 'premium');
  assert.equal(immediate.scheduleMode, 'now');
  assert.equal(immediate.actionRoute, '/content/item/art-42');
  assert.equal(immediate.linkUrl, null);

  const scheduled = validateCampaignPayload(
    {
      title: 'اختبار نفسي',
      body: 'جرّب مقياس القلق',
      segment: 'incomplete_profile',
      scheduleMode: 'scheduled',
      scheduledAt: '2026-12-16T19:30:00Z',
      actionRoute: '/psychological-tests/item/test-9',
    },
    NOW
  );
  assert.equal(scheduled.scheduleMode, 'scheduled');
  assert.equal(scheduled.scheduledAt.toISOString(), '2026-12-16T19:30:00.000Z');
  assert.equal(scheduled.actionRoute, '/psychological-tests/item/test-9');

  assert.throws(
    () =>
      validateCampaignPayload(
        {
          title: 'Past',
          body: 'Should fail',
          segment: 'all',
          scheduleMode: 'scheduled',
          scheduledAt: '2026-12-16T17:00:00Z',
        },
        NOW
      ),
    /future/i
  );

  assert.throws(
    () =>
      validateCampaignPayload(
        {
          title: 'Bad URL',
          body: 'Should fail',
          segment: 'all',
          scheduleMode: 'now',
          linkUrl: 'javascript:alert(1)',
        },
        NOW
      ),
    /http\(s\)/i
  );
});

test('buildNotificationDoc prefixes test notifications and preserves action_route', () => {
  const testDoc = buildNotificationDoc({
    userId: 'admin-1',
    title: 'تمرين التنفس',
    body: 'ابدأ الآن',
    actionRoute: '/content/item/ex-7',
    isTest: true,
    createdAt: 'TS',
  });

  assert.equal(testDoc.user_id, 'admin-1');
  assert.equal(testDoc.title, '[تجربة] تمرين التنفس');
  assert.equal(testDoc.action_route, '/content/item/ex-7');
  assert.equal(testDoc.push_fcm, true);
  assert.equal(testDoc.data.is_test, true);
  assert.equal(testDoc.data.is_announcement, false);

  const campaignDoc = buildNotificationDoc({
    userId: 'user-9',
    title: 'إعلان',
    body: 'محتوى',
    campaignId: 'camp-123',
    linkUrl: 'https://sanad.app/video',
    linkLabel: 'شاهد الآن',
    isTest: false,
    createdAt: 'TS',
  });
  assert.equal(campaignDoc.data.campaign_id, 'camp-123');
  assert.equal(campaignDoc.data.link_url, 'https://sanad.app/video');
  assert.equal(campaignDoc.data.link_label, 'شاهد الآن');
  assert.equal(campaignDoc.action_route, undefined);
});
