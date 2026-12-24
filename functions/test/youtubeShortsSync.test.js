'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const {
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

  assert.deepEqual(res, { fetched: 2, created: 1, skipped: 1, pruned: 0 });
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

test('fetchChannelShortsWithMeta paginates Data API v3 via nextPageToken and deduplicates', async () => {
  const seenUrls = [];
  const fakeFetch = async (url) => {
    seenUrls.push(url);
    const parsed = new URL(url);
    const token = parsed.searchParams.get('pageToken');
    if (!token) {
      return {
        ok: true,
        status: 200,
        json: async () => ({
          nextPageToken: 'PAGE_2_TOKEN', // secret-scan:allow
          items: [
            {
              snippet: {
                resourceId: { videoId: 'dKxNk3GPG2U' },
                title: 'Short 1',
                publishedAt: '2026-12-20T10:00:00Z',
              },
            },
          ],
        }),
      };
    }
    assert.equal(token, 'PAGE_2_TOKEN');
    return {
      ok: true,
      status: 200,
      json: async () => ({
        items: [
          {
            snippet: {
              resourceId: { videoId: 'dKxNk3GPG2U' },
              title: 'Short 1 duplicate across page boundary',
              publishedAt: '2026-12-20T10:00:00Z',
            },
          },
          {
            snippet: {
              resourceId: { videoId: 'HWYsmPm2Ne4' },
              title: 'Short 2',
              publishedAt: '2026-12-21T10:00:00Z',
            },
          },
        ],
      }),
    };
  };

  const result = await fetchChannelShortsWithMeta({
    apiKey: 'TEST_KEY', // secret-scan:allow
    fetchImpl: fakeFetch,
  });

  assert.equal(seenUrls.length, 2);
  assert.equal(result.isComplete, true);
  assert.equal(result.source, 'youtube_data_api_v3');
  assert.equal(result.pagesFetched, 2);
  assert.deepEqual(
    result.shorts.map((s) => s.videoId),
    ['dKxNk3GPG2U', 'HWYsmPm2Ne4']
  );
});

test('fetchChannelShortsWithMeta marks isComplete=false when a later page fails or repeats token', async () => {
  const failingSecondPageFetch = async (url) => {
    const token = new URL(url).searchParams.get('pageToken');
    if (!token) {
      return {
        ok: true,
        status: 200,
        json: async () => ({
          nextPageToken: 'PAGE_2',
          items: [
            {
              snippet: {
                resourceId: { videoId: 'dKxNk3GPG2U' },
                title: 'Short 1',
                publishedAt: '2026-12-20T10:00:00Z',
              },
            },
          ],
        }),
      };
    }
    return { ok: false, status: 500, json: async () => ({}) };
  };

  const partial = await fetchChannelShortsWithMeta({
    apiKey: 'TEST_KEY', // secret-scan:allow
    fetchImpl: failingSecondPageFetch,
  });
  assert.equal(partial.isComplete, false);
  assert.equal(partial.shorts.length, 1);

  const repeatingTokenFetch = async () => ({
    ok: true,
    status: 200,
    json: async () => ({
      nextPageToken: 'LOOP_TOKEN', // secret-scan:allow
      items: [
        {
          snippet: {
            resourceId: { videoId: 'dKxNk3GPG2U' },
            title: 'Short 1',
            publishedAt: '2026-12-20T10:00:00Z',
          },
        },
      ],
    }),
  });

  const looped = await fetchChannelShortsWithMeta({
    apiKey: 'TEST_KEY', // secret-scan:allow
    fetchImpl: repeatingTokenFetch,
  });
  assert.equal(looped.isComplete, false);
  assert.equal(looped.pagesFetched, 2);
});

test('fetchChannelShortsWithMeta marks fallback Atom XML and HTML sources as incomplete', async () => {
  const atomXml = `<feed><entry><yt:videoId>oZMTlD5Cmtc</yt:videoId><title>Atom</title></entry></feed>`;
  const res = await fetchChannelShortsWithMeta({
    apiKey: '',
    fetchImpl: async () => ({ ok: true, status: 200, text: async () => atomXml }),
  });
  assert.equal(res.source, 'youtube_atom_xml');
  assert.equal(res.isComplete, false);
  assert.equal(res.shorts.length, 1);
});

test('isManagedYouTubeShortDoc distinguishes auto-synced Shorts from manual MP4 and manual CMS reels', () => {
  assert.equal(
    isManagedYouTubeShortDoc('youtube_HNzGuoQndFU', {
      source_type: 'youtube_short',
      sync_source: 'youtube_atom_xml',
    }),
    true
  );
  assert.equal(
    isManagedYouTubeShortDoc('youtube_HNzGuoQndFU', {
      source_type: 'youtube_short',
    }),
    true
  );
  assert.equal(
    isManagedYouTubeShortDoc('custom_synced_id', {
      source_type: 'youtube_short',
      sync_source: 'youtube_data_api_v3',
    }),
    true
  );
  assert.equal(
    isManagedYouTubeShortDoc('manual_mp4_doc', {
      source_type: 'storage_mp4',
      video_url: 'https://r2.example.com/reel.mp4',
    }),
    false
  );
  assert.equal(
    isManagedYouTubeShortDoc('manual_cms_yt_doc', {
      source_type: 'youtube_short',
      video_url: 'https://www.youtube.com/shorts/other123456',
    }),
    false
  );
  assert.equal(
    isManagedYouTubeShortDoc('youtube_converted_to_mp4', {
      source_type: 'storage_mp4',
      video_url: 'https://r2.example.com/reel.mp4',
    }),
    false
  );
});

test('syncShortsToFirestore prunes deleted auto-synced Shorts on complete fetch while preserving manual reels', async () => {
  const written = [];
  const deleted = [];
  const docs = [
    {
      id: 'youtube_dKxNk3GPG2U',
      ref: { id: 'youtube_dKxNk3GPG2U' },
      data: () => ({
        video_url: 'https://www.youtube.com/shorts/dKxNk3GPG2U',
        source_type: 'youtube_short',
        sync_source: 'youtube_data_api_v3',
      }),
    },
    {
      id: 'youtube_HNzGuoQndFU',
      ref: { id: 'youtube_HNzGuoQndFU' },
      data: () => ({
        video_url: 'https://www.youtube.com/shorts/HNzGuoQndFU',
        source_type: 'youtube_short',
        sync_source: 'youtube_atom_xml',
      }),
    },
    {
      id: 'manual_mp4_1',
      ref: { id: 'manual_mp4_1' },
      data: () => ({
        video_url: 'https://media.sanad.app/manual.mp4',
        source_type: 'storage_mp4',
      }),
    },
    {
      id: 'manual_cms_yt_1',
      ref: { id: 'manual_cms_yt_1' },
      data: () => ({
        video_url: 'https://www.youtube.com/shorts/ExtGuest123',
        source_type: 'youtube_short',
      }),
    },
  ];

  const fakeDb = {
    collection: () => ({
      get: async () => ({ docs }),
      doc: (id) => ({ id }),
    }),
    batch: () => ({
      set: (ref, data) => written.push({ id: ref.id, data }),
      delete: (ref) => deleted.push(ref.id),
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
    prune: true,
    isCompleteFetch: true,
    shorts: [
      {
        videoId: 'dKxNk3GPG2U',
        title: 'Still Live',
        caption: '',
        thumbnailUrl: 'https://img.youtube.com/vi/dKxNk3GPG2U/hqdefault.jpg',
        publishedAt: new Date('2026-12-14T21:58:55Z'),
        syncSource: 'youtube_data_api_v3',
      },
      {
        videoId: 'HWYsmPm2Ne4',
        title: 'Brand New Sudanese Short',
        caption: '',
        thumbnailUrl: 'https://img.youtube.com/vi/HWYsmPm2Ne4/hqdefault.jpg',
        publishedAt: new Date('2026-12-24T10:00:00Z'),
        syncSource: 'youtube_data_api_v3',
      },
    ],
  });

  assert.deepEqual(res, { fetched: 2, created: 1, skipped: 1, pruned: 1 });
  assert.deepEqual(
    written.map((w) => w.id),
    ['youtube_HWYsmPm2Ne4']
  );
  assert.deepEqual(deleted, ['youtube_HNzGuoQndFU']);
});

test('syncShortsToFirestore never prunes on incomplete fetch or empty shorts list', async () => {
  const deleted = [];
  const docs = [
    {
      id: 'youtube_HNzGuoQndFU',
      ref: { id: 'youtube_HNzGuoQndFU' },
      data: () => ({
        video_url: 'https://www.youtube.com/shorts/HNzGuoQndFU',
        source_type: 'youtube_short',
        sync_source: 'youtube_atom_xml',
      }),
    },
  ];
  const fakeDb = {
    collection: () => ({
      get: async () => ({ docs }),
      doc: (id) => ({ id }),
    }),
    batch: () => ({
      set: () => {},
      delete: (ref) => deleted.push(ref.id),
      commit: async () => {},
    }),
  };
  const fakeAdmin = {
    firestore: {
      Timestamp: { fromDate: (d) => ({ _date: d }) },
      FieldValue: { serverTimestamp: () => 'SERVER_TS' },
    },
  };

  const incompleteRes = await syncShortsToFirestore({
    db: fakeDb,
    admin: fakeAdmin,
    prune: true,
    isCompleteFetch: false,
    shorts: [
      {
        videoId: 'dKxNk3GPG2U',
        title: 'Partial',
        caption: '',
        thumbnailUrl: '',
        publishedAt: new Date('2026-12-20T00:00:00Z'),
        syncSource: 'youtube_atom_xml',
      },
    ],
  });
  assert.equal(incompleteRes.pruned, 0);
  assert.equal(deleted.length, 0);

  const emptyRes = await syncShortsToFirestore({
    db: fakeDb,
    admin: fakeAdmin,
    prune: true,
    isCompleteFetch: true,
    shorts: [],
  });
  assert.deepEqual(emptyRes, { fetched: 0, created: 0, skipped: 0, pruned: 0 });
  assert.equal(deleted.length, 0);
});

test('createYouTubeShortsSyncHandlers runs scheduled sync with complete-fetch auto-pruning', async () => {
  const deleted = [];
  let registeredRunFn = null;
  const fakeFunctions = {
    pubsub: {
      schedule: () => ({
        timeZone: () => ({
          onRun: (fn) => {
            registeredRunFn = fn;
            return fn;
          },
        }),
      }),
    },
  };
  const fakeDb = {
    collection: () => ({
      get: async () => ({
        docs: [
          {
            id: 'youtube_dKxNk3GPG2U',
            ref: { id: 'youtube_dKxNk3GPG2U' },
            data: () => ({
              video_url: 'https://www.youtube.com/shorts/dKxNk3GPG2U',
              source_type: 'youtube_short',
              sync_source: 'youtube_data_api_v3',
            }),
          },
          {
            id: 'youtube_HNzGuoQndFU',
            ref: { id: 'youtube_HNzGuoQndFU' },
            data: () => ({
              video_url: 'https://www.youtube.com/shorts/HNzGuoQndFU',
              source_type: 'youtube_short',
              sync_source: 'youtube_atom_xml',
            }),
          },
        ],
      }),
      doc: (id) => ({ id }),
    }),
    batch: () => ({
      set: () => {},
      delete: (ref) => deleted.push(ref.id),
      commit: async () => {},
    }),
  };
  const fakeAdmin = {
    firestore: {
      Timestamp: { fromDate: (d) => ({ _date: d }) },
      FieldValue: { serverTimestamp: () => 'SERVER_TS' },
    },
  };

  const prevKey = process.env.YOUTUBE_API_KEY;
  process.env.YOUTUBE_API_KEY = 'TEST_KEY'; // secret-scan:allow
  try {
    createYouTubeShortsSyncHandlers({
      db: fakeDb,
      admin: fakeAdmin,
      functions: fakeFunctions,
      fetchImpl: async () => ({
        ok: true,
        status: 200,
        json: async () => ({
          items: [
            {
              snippet: {
                resourceId: { videoId: 'dKxNk3GPG2U' },
                title: 'Live Short',
                publishedAt: '2026-12-20T00:00:00Z',
              },
            },
          ],
        }),
      }),
    });

    const result = await registeredRunFn();
    assert.deepEqual(result, { fetched: 1, created: 0, skipped: 1, pruned: 1 });
    assert.deepEqual(deleted, ['youtube_HNzGuoQndFU']);
  } finally {
    if (prevKey === undefined) {
      delete process.env.YOUTUBE_API_KEY;
    } else {
      process.env.YOUTUBE_API_KEY = prevKey;
    }
  }
});
