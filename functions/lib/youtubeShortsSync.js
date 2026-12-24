'use strict';

const DEFAULT_CHANNEL_ID = 'UCWS5K6VFx3YrGBqhoVmMRSQ';
const AUTO_SYNC_ORDER = 100;
const MAX_DATA_API_PAGES = 20;
const FIRESTORE_BATCH_LIMIT = 400;

function shortsPlaylistIdForChannel(channelId = DEFAULT_CHANNEL_ID) {
  const trimmed = String(channelId || '').trim();
  if (trimmed.startsWith('UC') && trimmed.length > 2) {
    return `UUSH${trimmed.slice(2)}`;
  }
  return trimmed;
}

function extractVideoId(url) {
  if (!url || typeof url !== 'string') return null;
  const trimmed = url.trim();
  const patterns = [
    /youtube\.com\/shorts\/([A-Za-z0-9_-]{11})/,
    /youtu\.be\/([A-Za-z0-9_-]{11})/,
    /youtube\.com\/watch\?.*v=([A-Za-z0-9_-]{11})/,
    /youtube\.com\/embed\/([A-Za-z0-9_-]{11})/,
    /^([A-Za-z0-9_-]{11})$/,
  ];
  for (const rx of patterns) {
    const m = trimmed.match(rx);
    if (m) return m[1];
  }
  return null;
}

function defaultThumbnail(videoId) {
  return `https://img.youtube.com/vi/${videoId}/hqdefault.jpg`;
}

function unescapeXml(input) {
  return String(input || '')
    .replace(/&amp;/g, '&')
    .replace(/&lt;/g, '<')
    .replace(/&gt;/g, '>')
    .replace(/&quot;/g, '"')
    .replace(/&#39;/g, "'")
    .replace(/&apos;/g, "'");
}

function parseYouTubeDataApiJson(data) {
  const items = Array.isArray(data && data.items) ? data.items : [];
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
    const thumbnailUrl = (picked && picked.url) || defaultThumbnail(videoId);
    const parsedDate = snippet.publishedAt ? new Date(snippet.publishedAt) : new Date();

    out.push({
      videoId,
      title: title || 'سند ريلز',
      caption: String(snippet.description || '').trim(),
      thumbnailUrl,
      publishedAt: Number.isNaN(parsedDate.getTime()) ? new Date() : parsedDate,
      syncSource: 'youtube_data_api_v3',
    });
  }

  return out;
}

function parseAtomXml(xml) {
  if (!xml || typeof xml !== 'string') return [];
  const entryRegex = /<entry\b[^>]*>([\s\S]*?)<\/entry>/gm;
  const videoIdRegex = /<yt:videoId>([^<]+)<\/yt:videoId>/;
  const titleRegex = /<title>([\s\S]*?)<\/title>/;
  const publishedRegex = /<published>([^<]+)<\/published>/;
  const descRegex = /<media:description>([\s\S]*?)<\/media:description>/;
  const thumbRegex = /<media:thumbnail[^>]*url="([^"]+)"/;

  const seen = new Set();
  const out = [];
  let match;

  while ((match = entryRegex.exec(xml)) !== null) {
    const block = match[1] || '';
    const videoId = (videoIdRegex.exec(block)?.[1] || '').trim();
    if (!videoId || seen.has(videoId)) continue;
    seen.add(videoId);

    const title = unescapeXml(titleRegex.exec(block)?.[1] || '').trim();
    const caption = unescapeXml(descRegex.exec(block)?.[1] || '').trim();
    const thumbnailUrl = (thumbRegex.exec(block)?.[1] || '').trim() || defaultThumbnail(videoId);
    const publishedRaw = (publishedRegex.exec(block)?.[1] || '').trim();
    const parsedDate = publishedRaw ? new Date(publishedRaw) : new Date();

    out.push({
      videoId,
      title: title || 'سند ريلز',
      caption,
      thumbnailUrl,
      publishedAt: Number.isNaN(parsedDate.getTime()) ? new Date() : parsedDate,
      syncSource: 'youtube_atom_xml',
    });
  }

  return out;
}

function decodeJsHexString(raw) {
  return raw
    .replace(/\\x([0-9A-Fa-f]{2})/g, (_, hex) => String.fromCharCode(parseInt(hex, 16)))
    .replace(/\\\\/g, '\\');
}

function extractYtInitialDataJson(html) {
  const markers = ['var ytInitialData = ', 'window["ytInitialData"] = '];
  for (const marker of markers) {
    const startIdx = html.indexOf(marker);
    if (startIdx === -1) continue;
    const afterMarker = startIdx + marker.length;
    const endIdx = html.indexOf(';</script>', afterMarker);
    if (endIdx === -1) continue;
    const rawValue = html.substring(afterMarker, endIdx).trim();
    if (rawValue.startsWith('{')) {
      return rawValue;
    }
    if (rawValue.startsWith("'") && rawValue.endsWith("'")) {
      return decodeJsHexString(rawValue.slice(1, -1));
    }
  }
  return null;
}

function parseChannelShortsHtml(html, referenceTime = new Date()) {
  if (!html || typeof html !== 'string') return [];
  const jsonText = extractYtInitialDataJson(html);
  if (!jsonText) return [];

  let decoded;
  try {
    decoded = JSON.parse(jsonText);
  } catch {
    return [];
  }

  const found = [];
  const seen = new Set();

  function walk(node) {
    if (!node || typeof node !== 'object') return;
    if (Array.isArray(node)) {
      for (const item of node) walk(item);
      return;
    }

    const lockup = node.shortsLockupViewModel;
    if (lockup && typeof lockup === 'object') {
      const videoId = String(
        lockup.onTap?.innertubeCommand?.reelWatchEndpoint?.videoId || ''
      ).trim();
      if (videoId.length === 11 && !seen.has(videoId)) {
        seen.add(videoId);
        const title = String(lockup.overlayMetadata?.primaryText?.content || '').trim();
        const thumb = String(lockup.thumbnail?.sources?.[0]?.url || '').trim();
        found.push({ videoId, title, thumb });
      }
    }

    const reelRenderer = node.reelItemRenderer;
    if (reelRenderer && typeof reelRenderer === 'object') {
      const videoId = String(reelRenderer.videoId || '').trim();
      if (videoId.length === 11 && !seen.has(videoId)) {
        seen.add(videoId);
        const title = String(reelRenderer.headline?.simpleText || '').trim();
        found.push({ videoId, title, thumb: '' });
      }
    }

    for (const val of Object.values(node)) {
      walk(val);
    }
  }

  walk(decoded);

  const baseMs = referenceTime.getTime();
  return found.map((entry, idx) => ({
    videoId: entry.videoId,
    title: entry.title || 'سند ريلز',
    caption: '',
    thumbnailUrl: entry.thumb || defaultThumbnail(entry.videoId),
    publishedAt: new Date(baseMs - idx * 60_000),
    syncSource: 'youtube_shorts_html',
  }));
}

function isManagedYouTubeShortDoc(docId, data) {
  const sourceType = String((data && data.source_type) || '').trim().toLowerCase();
  if (sourceType && sourceType !== 'youtube_short') {
    return false;
  }
  const isPrefixedId = typeof docId === 'string' && docId.startsWith('youtube_');
  const hasSyncSource = Boolean(
    data && typeof data.sync_source === 'string' && data.sync_source.trim().length > 0
  );
  return isPrefixedId || (sourceType === 'youtube_short' && hasSyncSource);
}

async function fetchChannelShortsWithMeta({
  channelId = DEFAULT_CHANNEL_ID,
  apiKey = '',
  fetchImpl = global.fetch,
  referenceTime = new Date(),
  maxPages = MAX_DATA_API_PAGES,
} = {}) {
  const playlistId = shortsPlaylistIdForChannel(channelId);
  const trimmedKey = String(apiKey || '').trim();
  const pageLimit = Math.max(1, Number(maxPages) || MAX_DATA_API_PAGES);

  if (trimmedKey) {
    const collected = [];
    const seenIds = new Set();
    const seenTokens = new Set();
    let pageToken = '';
    let pagesFetched = 0;
    let completedAllPages = false;

    try {
      while (pagesFetched < pageLimit) {
        const url = new URL('https://www.googleapis.com/youtube/v3/playlistItems');
        url.searchParams.set('part', 'snippet');
        url.searchParams.set('playlistId', playlistId);
        url.searchParams.set('maxResults', '50');
        url.searchParams.set('key', trimmedKey);
        if (pageToken) {
          url.searchParams.set('pageToken', pageToken);
        }
        const res = await fetchImpl(url.toString(), {
          headers: { Accept: 'application/json' },
        });
        if (!res.ok) {
          completedAllPages = false;
          break;
        }
        const json = await res.json();
        pagesFetched += 1;
        for (const item of parseYouTubeDataApiJson(json)) {
          if (!seenIds.has(item.videoId)) {
            seenIds.add(item.videoId);
            collected.push(item);
          }
        }
        const nextToken =
          typeof json.nextPageToken === 'string' ? json.nextPageToken.trim() : '';
        if (!nextToken) {
          completedAllPages = true;
          break;
        }
        if (seenTokens.has(nextToken)) {
          completedAllPages = false;
          break;
        }
        seenTokens.add(nextToken);
        pageToken = nextToken;
      }
    } catch {
      completedAllPages = false;
    }

    if (collected.length > 0) {
      return {
        shorts: collected,
        isComplete: completedAllPages,
        source: 'youtube_data_api_v3',
        pagesFetched,
      };
    }
  }

  try {
    const atomUrl = `https://www.youtube.com/feeds/videos.xml?playlist_id=${encodeURIComponent(playlistId)}`;
    const res = await fetchImpl(atomUrl, {
      headers: { Accept: 'application/atom+xml, application/xml, text/xml' },
    });
    if (res.ok) {
      const items = parseAtomXml(await res.text());
      if (items.length > 0) {
        return {
          shorts: items,
          isComplete: false,
          source: 'youtube_atom_xml',
          pagesFetched: 1,
        };
      }
    }
  } catch {
    // Fall through to public channel Shorts HTML.
  }

  try {
    const htmlUrl = `https://www.youtube.com/channel/${encodeURIComponent(channelId)}/shorts`;
    const res = await fetchImpl(htmlUrl, {
      headers: {
        Accept: 'text/html,application/xhtml+xml',
        'Accept-Language': 'ar,en;q=0.9',
        'User-Agent':
          'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36',
      },
    });
    if (res.ok) {
      const items = parseChannelShortsHtml(await res.text(), referenceTime);
      if (items.length > 0) {
        return {
          shorts: items,
          isComplete: false,
          source: 'youtube_shorts_html',
          pagesFetched: 1,
        };
      }
    }
  } catch {
    // All tiers failed.
  }

  return { shorts: [], isComplete: false, source: 'none', pagesFetched: 0 };
}

async function fetchChannelShorts(options = {}) {
  const { shorts } = await fetchChannelShortsWithMeta(options);
  return shorts;
}

async function syncShortsToFirestore({
  db,
  admin,
  shorts,
  prune = false,
  isCompleteFetch = false,
}) {
  if (!Array.isArray(shorts) || shorts.length === 0) {
    return { fetched: 0, created: 0, skipped: 0, pruned: 0 };
  }

  const liveVideoIds = new Set(shorts.map((s) => s && s.videoId).filter(Boolean));
  const canPrune = Boolean(prune && isCompleteFetch && liveVideoIds.size > 0);

  const existingSnap = await db.collection('reels').get();
  const existingVideoIds = new Set();
  const toPrune = [];

  for (const doc of existingSnap.docs) {
    const data = doc.data() || {};
    const vid = extractVideoId(data.video_url);
    if (vid) existingVideoIds.add(vid);

    if (canPrune && isManagedYouTubeShortDoc(doc.id, data)) {
      const managedVid =
        vid || (doc.id.startsWith('youtube_') ? extractVideoId(doc.id.slice('youtube_'.length)) : null);
      if (!managedVid || !liveVideoIds.has(managedVid)) {
        toPrune.push(doc);
      }
    }
  }

  const toCreate = shorts.filter((s) => s.videoId && !existingVideoIds.has(s.videoId));
  if (toCreate.length === 0 && toPrune.length === 0) {
    return { fetched: shorts.length, created: 0, skipped: shorts.length, pruned: 0 };
  }

  const ops = [];
  for (const s of toCreate) {
    const ref = db.collection('reels').doc(`youtube_${s.videoId}`);
    ops.push({
      type: 'set',
      ref,
      data: {
        title: s.title,
        title_en: s.title,
        caption: s.caption || '',
        caption_en: s.caption || '',
        video_url: `https://www.youtube.com/shorts/${s.videoId}`,
        source_type: 'youtube_short',
        thumbnail_url: s.thumbnailUrl || defaultThumbnail(s.videoId),
        duration_seconds: 45,
        category: 'سند ريلز',
        category_en: 'Sanad Reels',
        is_published: true,
        order: AUTO_SYNC_ORDER,
        views_count: 0,
        likes_count: 0,
        created_at: admin.firestore.Timestamp.fromDate(s.publishedAt),
        updated_at: admin.firestore.FieldValue.serverTimestamp(),
        sync_source: s.syncSource || 'youtube_sync',
      },
    });
  }
  for (const doc of toPrune) {
    const ref = doc.ref || db.collection('reels').doc(doc.id);
    ops.push({ type: 'delete', ref });
  }

  for (let i = 0; i < ops.length; i += FIRESTORE_BATCH_LIMIT) {
    const batch = db.batch();
    const chunk = ops.slice(i, i + FIRESTORE_BATCH_LIMIT);
    for (const op of chunk) {
      if (op.type === 'set') {
        batch.set(op.ref, op.data);
      } else {
        batch.delete(op.ref);
      }
    }
    await batch.commit();
  }

  return {
    fetched: shorts.length,
    created: toCreate.length,
    skipped: shorts.length - toCreate.length,
    pruned: toPrune.length,
  };
}

function createYouTubeShortsSyncHandlers({ db, admin, functions, fetchImpl } = {}) {
  const syncYouTubeShortsToReels = functions.pubsub
    .schedule('every 6 hours')
    .timeZone('UTC')
    .onRun(async () => {
      const apiKey = process.env.YOUTUBE_API_KEY || '';
      const { shorts, isComplete, source, pagesFetched } =
        await fetchChannelShortsWithMeta({ apiKey, fetchImpl });
      if (!isComplete) {
        console.warn(
          `syncYouTubeShortsToReels: partial fetch (source=${source}, pages=${pagesFetched}, count=${shorts.length}); auto-prune skipped.`
        );
      }
      const result = await syncShortsToFirestore({
        db,
        admin,
        shorts,
        prune: true,
        isCompleteFetch: isComplete,
      });
      console.log('syncYouTubeShortsToReels completed:', {
        ...result,
        source,
        pagesFetched,
        isComplete,
      });
      return result;
    });

  return { syncYouTubeShortsToReels };
}

module.exports = {
  DEFAULT_CHANNEL_ID,
  AUTO_SYNC_ORDER,
  MAX_DATA_API_PAGES,
  shortsPlaylistIdForChannel,
  extractVideoId,
  isManagedYouTubeShortDoc,
  parseYouTubeDataApiJson,
  parseAtomXml,
  parseChannelShortsHtml,
  fetchChannelShortsWithMeta,
  fetchChannelShorts,
  syncShortsToFirestore,
  createYouTubeShortsSyncHandlers,
};
