import assert from 'node:assert/strict';
import test from 'node:test';
import { createTursoClient, ensureSchema } from '../src/db.js';
import { createApp } from '../src/server.js';

async function startTestServer(apiKey = 'test-meridian-secret') {
  const db = createTursoClient({ url: ':memory:' });
  await ensureSchema(db);
  const app = createApp({ db, apiKey });
  const server = await new Promise((resolve) => {
    const s = app.listen(0, () => resolve(s));
  });
  const addr = server.address();
  const baseUrl = `http://127.0.0.1:${addr.port}`;
  return {
    baseUrl,
    cleanup: async () => {
      await new Promise((resolve) => server.close(resolve));
      db.close();
    },
  };
}

test('health endpoint confirms Turso/libSQL connection without API key', async () => {
  const { baseUrl, cleanup } = await startTestServer();
  try {
    const res = await fetch(`${baseUrl}/health`);
    assert.equal(res.status, 200);
    const data = await res.json();
    assert.equal(data.ok, true);
    assert.equal(data.connected, true);
    assert.equal(data.database, 'turso-libsql');
  } finally {
    await cleanup();
  }
});

test('enforces API key, syncs reminders with last-write-wins, and syncs/deletes profiles', async () => {
  const apiKey = 'strong-render-turso-key-123';
  const { baseUrl, cleanup } = await startTestServer(apiKey);
  try {
    // Reject missing key
    const unauthRes = await fetch(`${baseUrl}/api/reminders?workspaceId=meridian-constructions`);
    assert.equal(unauthRes.status, 401);

    const headers = {
      'Content-Type': 'application/json',
      'x-api-key': apiKey,
    };

    // Push first reminder
    const itemV1 = {
      id: 'rem-1',
      title: 'Income Tax Return Filing',
      dueDateTime: '2026-12-20T17:00:00.000Z',
      updatedAt: '2026-12-10T10:00:00.000Z',
      deletedAt: null,
    };
    const sync1 = await fetch(`${baseUrl}/api/reminders/sync`, {
      method: 'POST',
      headers,
      body: JSON.stringify({
        workspaceId: 'meridian-constructions',
        items: [itemV1],
      }),
    });
    assert.equal(sync1.status, 200);
    const s1Json = await sync1.json();
    assert.equal(s1Json.pushedCount, 1);
    assert.equal(s1Json.items.length, 1);

    // Older write must NOT overwrite newer write; newer write MUST win
    const itemV2 = {
      ...itemV1,
      title: 'Income Tax Filing — Updated',
      updatedAt: '2026-12-10T12:00:00.000Z',
    };
    await fetch(`${baseUrl}/api/reminders/sync`, {
      method: 'POST',
      headers,
      body: JSON.stringify({
        workspaceId: 'meridian-constructions',
        items: [itemV2],
      }),
    });

    const staleWrite = await fetch(`${baseUrl}/api/reminders/sync`, {
      method: 'POST',
      headers,
      body: JSON.stringify({
        workspaceId: 'meridian-constructions',
        items: [{ ...itemV1, title: 'Stale Copy', updatedAt: '2026-12-10T09:00:00.000Z' }],
      }),
    });
    const staleJson = await staleWrite.json();
    assert.equal(staleJson.pushedCount, 0);
    assert.equal(staleJson.items[0].title, 'Income Tax Filing — Updated');

    // Sync employee profile then delete it
    const pSync1 = await fetch(`${baseUrl}/api/profiles/sync`, {
      method: 'POST',
      headers,
      body: JSON.stringify({
        workspaceId: 'meridian-constructions',
        profiles: [
          {
            id: 'emp-1',
            name: 'Ravi Engineer',
            username: 'ravi',
            contact: 'ravi@meridian.in',
            role: 'manager',
            isActive: true,
          },
        ],
      }),
    });
    const p1Json = await pSync1.json();
    assert.equal(p1Json.profiles.length, 1);

    const pSync2 = await fetch(`${baseUrl}/api/profiles/sync`, {
      method: 'POST',
      headers,
      body: JSON.stringify({
        workspaceId: 'meridian-constructions',
        profiles: [],
        deletedIds: ['emp-1'],
      }),
    });
    const p2Json = await pSync2.json();
    assert.equal(p2Json.profiles.length, 0);
  } finally {
    await cleanup();
  }
});
