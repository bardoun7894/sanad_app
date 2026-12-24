#!/usr/bin/env node
'use strict';

/**
 * Syncs Sanad Therapy's official YouTube Shorts playlist (`UUSH...`) into the
 * Firestore `reels` collection so installed mobile apps immediately display
 * Reels even when YouTube's public Atom RSS feed (`videos.xml`) returns 503.
 *
 * - Paginates all YouTube Data API v3 playlist pages (`nextPageToken`).
 * - Deterministic doc IDs (`youtube_<videoId>`, intentionally NOT `yt_...` so
 *   live apps treat them as persisted Firestore docs for likes/views while
 *   `YouTubeShortsFeedService.mergeReels` still deduplicates by video ID).
 * - Never overwrites admin-edited titles, captions, categories, or counts on
 *   existing docs; only inserts missing Shorts.
 * - Optional `--prune` safely removes auto-synced YouTube Shorts that were
 *   deleted or privated on YouTube (guarded by a complete non-empty fetch and
 *   always preserving manual reels).
 * - Dry-run by default. Pass `--execute` to write to Firestore.
 *
 * Usage:
 *   GOOGLE_CLOUD_PROJECT=sanad-app-beldify node functions/scripts/sync-youtube-shorts-to-reels.js
 *   GOOGLE_CLOUD_PROJECT=sanad-app-beldify node functions/scripts/sync-youtube-shorts-to-reels.js --prune
 *   GOOGLE_CLOUD_PROJECT=sanad-app-beldify node functions/scripts/sync-youtube-shorts-to-reels.js --execute --prune
 */

const fs = require('fs');
const path = require('path');
const admin = require('firebase-admin');
const {
  DEFAULT_CHANNEL_ID,
  shortsPlaylistIdForChannel,
  extractVideoId,
  isManagedYouTubeShortDoc,
  fetchChannelShortsWithMeta,
  syncShortsToFirestore,
} = require('../lib/youtubeShortsSync');

const CHANNEL_ID = DEFAULT_CHANNEL_ID;
const SHORTS_PLAYLIST_ID = shortsPlaylistIdForChannel(CHANNEL_ID);
const EXECUTE = process.argv.includes('--execute');
const PRUNE = process.argv.includes('--prune');

function loadYouTubeApiKey() {
  if (process.env.YOUTUBE_API_KEY && process.env.YOUTUBE_API_KEY.trim()) {
    return process.env.YOUTUBE_API_KEY.trim();
  }
  const envCandidates = [
    path.resolve(__dirname, '../../.env'),
    path.resolve(__dirname, '../.env.sanad-app-beldify'),
  ];
  for (const envPath of envCandidates) {
    if (!fs.existsSync(envPath)) continue;
    const raw = fs.readFileSync(envPath, 'utf8');
    for (const line of raw.split(/\r?\n/)) {
      const trimmed = line.trim();
      if (!trimmed || trimmed.startsWith('#') || !trimmed.includes('=')) continue;
      const eq = trimmed.indexOf('=');
      const key = trimmed.slice(0, eq).trim();
      if (key === 'YOUTUBE_API_KEY') {
        const val = trimmed.slice(eq + 1).trim().replace(/^["']|["']$/g, '');
        if (val) return val;
      }
    }
  }
  return '';
}

async function run() {
  const modeLabel = EXECUTE ? 'EXECUTE (will write to Firestore)' : 'DRY-RUN';
  console.log(`Mode: ${modeLabel} | Prune: ${PRUNE ? 'ON' : 'OFF'}`);
  console.log(`Project: sanad-app-beldify | Playlist: ${SHORTS_PLAYLIST_ID}\n`);

  const apiKey = loadYouTubeApiKey();
  if (!apiKey) {
    throw new Error('YOUTUBE_API_KEY is missing from environment, root .env, and functions/.env.sanad-app-beldify');
  }

  const { shorts, isComplete, source, pagesFetched } = await fetchChannelShortsWithMeta({
    channelId: CHANNEL_ID,
    apiKey,
  });
  console.log(
    `Fetched ${shorts.length} published YouTube Shorts (source=${source}, pages=${pagesFetched}, complete=${isComplete}).`
  );

  if (!admin.apps.length) {
    admin.initializeApp({ projectId: 'sanad-app-beldify' });
  }
  const db = admin.firestore();
  const existingSnap = await db.collection('reels').get();
  const existingVideoIds = new Set();
  const liveVideoIds = new Set(shorts.map((s) => s.videoId).filter(Boolean));
  const canPrune = PRUNE && isComplete && liveVideoIds.size > 0;
  const toPrune = [];
  let manualReelsCount = 0;

  for (const doc of existingSnap.docs) {
    const data = doc.data() || {};
    const vid = extractVideoId(data.video_url);
    if (vid) existingVideoIds.add(vid);
    const managed = isManagedYouTubeShortDoc(doc.id, data);
    if (!managed) {
      manualReelsCount += 1;
      continue;
    }
    if (canPrune) {
      const managedVid =
        vid || (doc.id.startsWith('youtube_') ? extractVideoId(doc.id.slice('youtube_'.length)) : null);
      if (!managedVid || !liveVideoIds.has(managedVid)) {
        toPrune.push({
          id: doc.id,
          title: String(data.title || '').trim(),
          videoUrl: String(data.video_url || '').trim(),
        });
      }
    }
  }

  console.log(
    `Existing Firestore reels: ${existingSnap.size} (${existingVideoIds.size} with YouTube IDs, ${manualReelsCount} manual preserved).\n`
  );

  if (PRUNE && !canPrune) {
    console.warn(
      'Safety guard: skipping prune because the YouTube fetch was incomplete or returned 0 Shorts.\n'
    );
  }

  const toCreate = shorts.filter((s) => s.videoId && !existingVideoIds.has(s.videoId));
  if (toCreate.length === 0 && toPrune.length === 0) {
    console.log('Firestore `reels` is already in sync with YouTube Shorts. Nothing to do.');
    return;
  }

  if (toCreate.length > 0) {
    console.log(`Will create ${toCreate.length} reel document(s):`);
    for (const s of toCreate) {
      console.log(`  + youtube_${s.videoId} | ${s.publishedAt.toISOString()} | ${s.title}`);
    }
  }

  if (toPrune.length > 0) {
    console.log(`Will prune ${toPrune.length} deleted/privated YouTube Short document(s):`);
    for (const item of toPrune) {
      console.log(`  - ${item.id} | ${item.title} | ${item.videoUrl}`);
    }
  }

  if (!EXECUTE) {
    console.log('\nDry-run complete. Re-run with --execute to apply these changes.');
    return;
  }

  const result = await syncShortsToFirestore({
    db,
    admin,
    shorts,
    prune: PRUNE,
    isCompleteFetch: isComplete,
  });
  console.log(
    `\nCommitted Firestore sync: created=${result.created}, pruned=${result.pruned}, skipped=${result.skipped}.`
  );
}

run()
  .then(() => process.exit(0))
  .catch((err) => {
    console.error('Sync failed:', err.message || err);
    process.exit(1);
  });
