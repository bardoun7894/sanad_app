#!/usr/bin/env node
'use strict';

/**
 * Syncs Sanad Therapy's official YouTube Shorts playlist (`UUSH...`) into the
 * Firestore `reels` collection so installed mobile apps immediately display
 * Reels even when YouTube's public Atom RSS feed (`videos.xml`) returns 503.
 *
 * - Deterministic doc IDs (`youtube_<videoId>`, intentionally NOT `yt_...` so
 *   live apps treat them as persisted Firestore docs for likes/views while
 *   `YouTubeShortsFeedService.mergeReels` still deduplicates by video ID).
 * - Never overwrites admin-edited titles, captions, categories, or counts on
 *   existing docs; only inserts missing Shorts.
 * - Dry-run by default. Pass `--execute` to write to Firestore.
 *
 * Usage:
 *   GOOGLE_CLOUD_PROJECT=sanad-app-beldify node functions/scripts/sync-youtube-shorts-to-reels.js
 *   GOOGLE_CLOUD_PROJECT=sanad-app-beldify node functions/scripts/sync-youtube-shorts-to-reels.js --execute
 */

const fs = require('fs');
const path = require('path');
const admin = require('firebase-admin');

const CHANNEL_ID = 'UCWS5K6VFx3YrGBqhoVmMRSQ';
const SHORTS_PLAYLIST_ID = `UUSH${CHANNEL_ID.slice(2)}`;
const EXECUTE = process.argv.includes('--execute');

function loadYouTubeApiKey() {
  if (process.env.YOUTUBE_API_KEY && process.env.YOUTUBE_API_KEY.trim()) {
    return process.env.YOUTUBE_API_KEY.trim();
  }
  const envPath = path.resolve(__dirname, '../../.env');
  if (!fs.existsSync(envPath)) return '';
  const raw = fs.readFileSync(envPath, 'utf8');
  for (const line of raw.split(/\r?\n/)) {
    const trimmed = line.trim();
    if (!trimmed || trimmed.startsWith('#') || !trimmed.includes('=')) continue;
    const eq = trimmed.indexOf('=');
    const key = trimmed.slice(0, eq).trim();
    if (key === 'YOUTUBE_API_KEY') {
      return trimmed.slice(eq + 1).trim().replace(/^["']|["']$/g, '');
    }
  }
  return '';
}

function extractVideoId(url) {
  if (!url || typeof url !== 'string') return null;
  const patterns = [
    /youtube\.com\/shorts\/([A-Za-z0-9_-]{11})/,
    /youtu\.be\/([A-Za-z0-9_-]{11})/,
    /youtube\.com\/watch\?.*v=([A-Za-z0-9_-]{11})/,
    /youtube\.com\/embed\/([A-Za-z0-9_-]{11})/,
  ];
  for (const rx of patterns) {
    const m = url.match(rx);
    if (m) return m[1];
  }
  return null;
}

async function fetchShortsFromDataApi(apiKey) {
  const url = new URL('https://www.googleapis.com/youtube/v3/playlistItems');
  url.searchParams.set('part', 'snippet');
  url.searchParams.set('playlistId', SHORTS_PLAYLIST_ID);
  url.searchParams.set('maxResults', '50');
  url.searchParams.set('key', apiKey);

  const res = await fetch(url);
  if (!res.ok) {
    throw new Error(`YouTube Data API v3 returned HTTP ${res.status}`);
  }
  const data = await res.json();
  const items = Array.isArray(data.items) ? data.items : [];
  const seen = new Set();
  const out = [];

  for (const raw of items) {
    const snippet = raw && raw.snippet;
    if (!snippet) continue;
    const videoId = snippet.resourceId && String(snippet.resourceId.videoId || '').trim();
    if (!videoId || seen.has(videoId)) continue;
    const title = String(snippet.title || '').trim();
    if (title === 'Private video' || title === 'Deleted video') continue;
    seen.add(videoId);

    const thumbs = snippet.thumbnails || {};
    const picked = thumbs.high || thumbs.medium || thumbs.default;
    const thumbnailUrl =
      (picked && picked.url) || `https://img.youtube.com/vi/${videoId}/hqdefault.jpg`;
    const publishedAt = snippet.publishedAt ? new Date(snippet.publishedAt) : new Date();

    out.push({
      videoId,
      title: title || 'سند ريلز',
      caption: String(snippet.description || '').trim(),
      thumbnailUrl,
      publishedAt: Number.isNaN(publishedAt.getTime()) ? new Date() : publishedAt,
    });
  }

  return out;
}

async function run() {
  console.log(`Mode: ${EXECUTE ? 'EXECUTE (will write to Firestore)' : 'DRY-RUN'}`);
  console.log(`Project: sanad-app-beldify | Playlist: ${SHORTS_PLAYLIST_ID}\n`);

  const apiKey = loadYouTubeApiKey();
  if (!apiKey) {
    throw new Error('YOUTUBE_API_KEY is missing from environment and root .env');
  }

  const shorts = await fetchShortsFromDataApi(apiKey);
  console.log(`Fetched ${shorts.length} published YouTube Shorts from Data API v3.`);

  if (!admin.apps.length) {
    admin.initializeApp({ projectId: 'sanad-app-beldify' });
  }
  const db = admin.firestore();
  const existingSnap = await db.collection('reels').get();
  const existingVideoIds = new Set();
  for (const doc of existingSnap.docs) {
    const data = doc.data() || {};
    const vid = extractVideoId(data.video_url);
    if (vid) existingVideoIds.add(vid);
  }

  console.log(`Existing Firestore reels: ${existingSnap.size} (${existingVideoIds.size} with YouTube IDs).\n`);

  const toCreate = shorts.filter((s) => !existingVideoIds.has(s.videoId));
  if (toCreate.length === 0) {
    console.log('All YouTube Shorts are already present in Firestore `reels`. Nothing to do.');
    return;
  }

  console.log(`Will create ${toCreate.length} reel document(s):`);
  for (const s of toCreate) {
    console.log(`  + youtube_${s.videoId} | ${s.publishedAt.toISOString()} | ${s.title}`);
  }

  if (!EXECUTE) {
    console.log('\nDry-run complete. Re-run with --execute to write these documents.');
    return;
  }

  const batch = db.batch();
  toCreate.forEach((s, idx) => {
    const ref = db.collection('reels').doc(`youtube_${s.videoId}`);
    batch.set(ref, {
      title: s.title,
      title_en: s.title,
      caption: s.caption,
      caption_en: s.caption,
      video_url: `https://www.youtube.com/shorts/${s.videoId}`,
      source_type: 'youtube_short',
      thumbnail_url: s.thumbnailUrl,
      duration_seconds: 45,
      category: 'سند ريلز',
      category_en: 'Sanad Reels',
      is_published: true,
      order: 100 + idx,
      views_count: 0,
      likes_count: 0,
      created_at: admin.firestore.Timestamp.fromDate(s.publishedAt),
      updated_at: admin.firestore.FieldValue.serverTimestamp(),
      sync_source: 'youtube_data_api_v3',
    });
  });

  await batch.commit();
  console.log(`\nCommitted ${toCreate.length} reel document(s) to Firestore.`);
}

run()
  .then(() => process.exit(0))
  .catch((err) => {
    console.error('Sync failed:', err.message || err);
    process.exit(1);
  });
