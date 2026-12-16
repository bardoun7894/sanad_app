'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const {
  shortsPlaylistIdForChannel,
  extractVideoId,
  parseYouTubeDataApiJson,
  parseAtomXml,
  parseChannelShortsHtml,
  fetchChannelShorts,
  syncShortsToFirestore,
} = require('../lib/youtubeShortsSync');

test('shortsPlaylistIdForChannel converts UC channel to UUSH playlist', () => {
  assert.equal(
    shortsPlaylistIdForChannel('UCWS5K6VFx3YrGBqhoVmMRSQ'),
    'UUSHWS5K6VFx3YrGBqhoVmMRSQ'
  );
});

test('extractVideoId handles shorts, watch, youtu.be, and raw IDs', () => {
  assert.equal(extractVideoId('https://www.youtube.com/shorts/dKxNk3GPG2U'), 'dKxNk3GPG2U');
  assert.equal(extractVideoId('https://youtu.be/HWYsmPm2Ne4'), 'HWYsmPm2Ne4');
  assert.equal(extractVideoId('https://www.youtube.com/watch?v=oZMTlD5Cmtc&t=5'), 'oZMTlD5Cmtc');
  assert.equal(extractVideoId('a2nMuD6oETo'), 'a2nMuD6oETo');
  assert.equal(extractVideoId('not-a-url'), null);
});

test('parseYouTubeDataApiJson filters private/deleted videos and deduplicates', () => {
  const items = parseYouTubeDataApiJson({
    items: [
      {
        snippet: {
          resourceId: { videoId: 'dKxNk3GPG2U' },
          title: 'مراحل الزواج الخمسة',
          description: 'وصف قصير',
          publishedAt: '2026-12-14T21:58:55Z',
          thumbnails: { high: { url: 'https://i.ytimg.com/vi/dKxNk3GPG2U/hqdefault.jpg' } },
        },
      },
      {
        snippet: {
          resourceId: { videoId: 'priv1234567' },
          title: 'Private video',
        },
      },
      {
        snippet: {
          resourceId: { videoId: 'dKxNk3GPG2U' },
          title: 'Duplicate',
        },
      },
    ],
  });

  assert.equal(items.length, 1);
  assert.equal(items[0].videoId, 'dKxNk3GPG2U');
  assert.equal(items[0].title, 'مراحل الزواج الخمسة');
  assert.equal(items[0].syncSource, 'youtube_data_api_v3');
});

test('parseChannelShortsHtml extracts shortsLockupViewModel entries from ytInitialData', () => {
  const html = `<html><script>var ytInitialData = ${JSON.stringify({
    contents: [
      {
        shortsLockupViewModel: {
          onTap: { innertubeCommand: { reelWatchEndpoint: { videoId: 'dKxNk3GPG2U' } } },
          overlayMetadata: { primaryText: { content: 'مراحل الزواج الخمسة' } },
          thumbnail: { sources: [{ url: 'https://i.ytimg.com/vi/dKxNk3GPG2U/oardefault.jpg' }] },
        },
      },
    ],
  })};</script></html>`;

  const items = parseChannelShortsHtml(html, new Date('2026-12-15T06:00:00Z'));
  assert.equal(items.length, 1);
  assert.equal(items[0].videoId, 'dKxNk3GPG2U');
  assert.equal(items[0].title, 'مراحل الزواج الخمسة');
  assert.equal(items[0].syncSource, 'youtube_shorts_html');
});

test('fetchChannelShorts falls back to HTML when Atom RSS returns 503', async () => {
  const html = `<html><script>var ytInitialData = ${JSON.stringify({
    contents: [
      {
        shortsLockupViewModel: {
          onTap: { innertubeCommand: { reelWatchEndpoint: { videoId: 'HWYsmPm2Ne4' } } },
          overlayMetadata: { primaryText: { content: 'علامات تحذيرية' } },
        },
      },
    ],
  })};</script></html>`;

  const calls = [];
  const fakeFetch = async (url) => {
    calls.push(url);
    if (url.includes('videos.xml')) {
      return { ok: false, status: 503, text: async () => '503' };
    }
    return { ok: true, status: 200, text: async () => html };
  };

  const items = await fetchChannelShorts({ apiKey: '', fetchImpl: fakeFetch });
  assert.equal(calls.length, 2);
  assert.equal(items.length, 1);
  assert.equal(items[0].videoId, 'HWYsmPm2Ne4');
});

test('syncShortsToFirestore inserts only missing Shorts and never overwrites existing docs', async () => {
  const written = [];
  const fakeDb = {
    collection: (name) => {
      assert.equal(name, 'reels');
      return {
        get: async () => ({
          docs: [
            {
              id: 'youtube_dKxNk3GPG2U',
              data: () => ({ video_url: 'https://www.youtube.com/shorts/dKxNk3GPG2U' }),
            },
          ],
        }),
        doc: (id) => ({ id }),
      };
    },
    batch: () => ({
      set: (ref, data) => written.push({ id: ref.id, data }),
      commit: async () => {},
    }),
  };

  const fakeAdmin = {
    firestore: {
      Timestamp: { fromDate: (d) => ({ _date: d }) },
      FieldValue: { serverTimestamp: () => 'SERVER_TS' },
    },
  };

  const res = await syncShortsToFirestore({
    db: fakeDb,
    admin: fakeAdmin,
    shorts: [
      {
        videoId: 'dKxNk3GPG2U',
        title: 'Existing',
        caption: '',
        thumbnailUrl: 'https://img.youtube.com/vi/dKxNk3GPG2U/hqdefault.jpg',
        publishedAt: new Date('2026-12-14T21:58:55Z'),
        syncSource: 'youtube_shorts_html',
      },
      {
        videoId: 'HWYsmPm2Ne4',
        title: 'New Short',
        caption: 'Caption',
        thumbnailUrl: 'https://img.youtube.com/vi/HWYsmPm2Ne4/hqdefault.jpg',
        publishedAt: new Date('2026-12-15T05:00:00Z'),
        syncSource: 'youtube_shorts_html',
      },
    ],
  });

  assert.deepEqual(res, { fetched: 2, created: 1, skipped: 1 });
  assert.equal(written.length, 1);
  assert.equal(written[0].id, 'youtube_HWYsmPm2Ne4');
  assert.equal(written[0].data.is_published, true);
  assert.equal(written[0].data.source_type, 'youtube_short');
  assert.equal(written[0].data.order, 100);
});

test('parseAtomXml parses valid YouTube Atom feed entries', () => {
  const xml = `<?xml version="1.0" encoding="UTF-8"?>
  <feed>
    <entry>
      <yt:videoId>oZMTlD5Cmtc</yt:videoId>
      <title>سلام &amp; محبة</title>
      <published>2026-12-14T21:22:31+00:00</published>
      <media:description>وصف</media:description>
      <media:thumbnail url="https://i1.ytimg.com/vi/oZMTlD5Cmtc/hqdefault.jpg" />
    </entry>
  </feed>`;
  const items = parseAtomXml(xml);
  assert.equal(items.length, 1);
  assert.equal(items[0].videoId, 'oZMTlD5Cmtc');
  assert.equal(items[0].title, 'سلام & محبة');
});
