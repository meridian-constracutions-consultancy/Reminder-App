import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import test from 'node:test';
import { createTursoClient, ensureSchema, loadLocalEnvFile } from '../src/db.js';
import { createApp, hashPasscodePbkdf2 } from '../src/server.js';

async function startTestServer(apiKey = 'test-meridian-secret', extraOptions = {}) {
  const db = createTursoClient({ url: ':memory:' });
  await ensureSchema(db);
  const app = createApp({ db, apiKey, ...extraOptions });
  const server = await new Promise((resolve) => {
    const s = app.listen(0, () => resolve(s));
  });
  const addr = server.address();
  const baseUrl = `http://127.0.0.1:${addr.port}`;
  return {
    baseUrl,
    db,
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

test('stores PBKDF2 password/PIN hashes in DB columns and enforces login rate limits', async () => {
  const apiKey = 'auth-security-key-456';
  const { baseUrl, db, cleanup } = await startTestServer(apiKey);
  try {
    const headers = {
      'Content-Type': 'application/json',
      'x-api-key': apiKey,
    };

    const pwdSalt = 'salt-pwd-1';
    const pinSalt = 'salt-pin-1';
    const pwdHash = hashPasscodePbkdf2('Abc@1234', pwdSalt);
    const pinHash = hashPasscodePbkdf2('5839', pinSalt);

    // Push profile (including accidental plaintext rawPassword to verify stripping)
    const syncRes = await fetch(`${baseUrl}/api/profiles/sync`, {
      method: 'POST',
      headers,
      body: JSON.stringify({
        workspaceId: 'meridian-constructions',
        profiles: [
          {
            id: 'emp-sec-1',
            name: 'Secure Manager',
            username: 'secmanager',
            contact: 'sec@meridian.in',
            role: 'manager',
            isActive: true,
            passwordSalt: pwdSalt,
            passwordHash: pwdHash,
            pinSalt: pinSalt,
            pinHash: pinHash,
            rawPassword: 'MUST_BE_STRIPPED',
          },
        ],
      }),
    });
    assert.equal(syncRes.status, 200);

    // Inspect Turso/libSQL table directly to prove hashed storage & plaintext stripping
    const rowRes = await db.execute({
      sql: 'SELECT password_hash, password_salt, pin_hash, pin_salt, hash_algorithm, payload FROM meridian_profiles WHERE id = ?',
      args: ['emp-sec-1'],
    });
    assert.equal(rowRes.rows.length, 1);
    assert.equal(rowRes.rows[0].password_hash, pwdHash);
    assert.equal(rowRes.rows[0].pin_hash, pinHash);
    assert.equal(rowRes.rows[0].hash_algorithm, 'pbkdf2_sha256');
    assert.equal(String(rowRes.rows[0].payload).includes('MUST_BE_STRIPPED'), false);

    // Valid login via /api/auth/login (password & PIN)
    const okLogin = await fetch(`${baseUrl}/api/auth/login`, {
      method: 'POST',
      headers,
      body: JSON.stringify({
        workspaceId: 'meridian-constructions',
        identifier: 'secmanager',
        secret: 'Abc@1234',
        usePin: false,
      }),
    });
    assert.equal(okLogin.status, 200);

    // Wrong casing on identifier or password must be rejected (counts as failure #1)
    const wrongCaseLogin = await fetch(`${baseUrl}/api/auth/login`, {
      method: 'POST',
      headers,
      body: JSON.stringify({
        workspaceId: 'meridian-constructions',
        identifier: 'SecManager',
        secret: 'Abc@1234',
        usePin: false,
      }),
    });
    assert.equal(wrongCaseLogin.status, 401);

    // Trigger 3 more failed attempts (#2..#4 -> 401), then 5th returns 429 Too Many Requests with Retry-After
    for (let i = 0; i < 3; i++) {
      const failRes = await fetch(`${baseUrl}/api/auth/login`, {
        method: 'POST',
        headers,
        body: JSON.stringify({
          workspaceId: 'meridian-constructions',
          identifier: 'secmanager',
          secret: '9999',
          usePin: true,
        }),
      });
      assert.equal(failRes.status, 401);
    }

    const lockoutRes = await fetch(`${baseUrl}/api/auth/login`, {
      method: 'POST',
      headers,
      body: JSON.stringify({
        workspaceId: 'meridian-constructions',
        identifier: 'secmanager',
        secret: '9999',
        usePin: true,
      }),
    });
    assert.equal(lockoutRes.status, 429);
    const lockJson = await lockoutRes.json();
    assert.equal(lockJson.lockedOut, true);
    assert.ok(Number(lockoutRes.headers.get('retry-after')) >= 25);

    // Audit log recorded login + failures + lockout
    const logsRes = await fetch(`${baseUrl}/api/security/logs?workspaceId=meridian-constructions`, {
      headers,
    });
    assert.equal(logsRes.status, 200);
    const logsJson = await logsRes.json();
    assert.ok(logsJson.logs.some((l) => l.event_type === 'LOGIN_LOCKOUT'));
  } finally {
    await cleanup();
  }
});

test('root serves bundled Flutter Web UI when backend/public/index.html is present', async () => {
  const { baseUrl, cleanup } = await startTestServer();
  try {
    const res = await fetch(`${baseUrl}/`);
    assert.equal(res.status, 200);
    const html = await res.text();
    assert.ok(html.includes('flutter_bootstrap.js') || html.includes('Meridian'));

    const cfgRes = await fetch(`${baseUrl}/api/config/public`);
    assert.equal(cfgRes.status, 200);
    const cfgJson = await cfgRes.json();
    assert.equal(cfgJson.ok, true);
    assert.equal(cfgJson.requiresApiKey, true);
  } finally {
    await cleanup();
  }
});

test('privacy-policy and terms endpoints serve compliant policy HTML without leaking internals', async () => {
  const { baseUrl, cleanup } = await startTestServer();
  try {
    const res = await fetch(`${baseUrl}/privacy-policy`);
    assert.equal(res.status, 200);
    assert.match(res.headers.get('content-type') ?? '', /text\/html/i);
    const html = await res.text();
    assert.ok(html.includes('Meridian Constructions'));
    assert.ok(html.includes('Terms &amp; Conditions'));
    assert.ok(html.includes('Digital Personal Data Protection Act'));
    assert.equal(html.includes('PBKDF2'), false);
    assert.equal(html.includes('Turso'), false);

    const termsRes = await fetch(`${baseUrl}/terms`);
    assert.equal(termsRes.status, 200);
  } finally {
    await cleanup();
  }
});

test('workspace/terminate verifies Admin password and erases all workspace records', async () => {
  const apiKey = 'terminate-secret-789';
  const { baseUrl, cleanup } = await startTestServer(apiKey);
  try {
    const headers = {
      'Content-Type': 'application/json',
      'x-api-key': apiKey,
    };
    const pwdSalt = 'admin-salt';
    const pwdHash = hashPasscodePbkdf2('Admin@999', pwdSalt);
    await fetch(`${baseUrl}/api/profiles/sync`, {
      method: 'POST',
      headers,
      body: JSON.stringify({
        workspaceId: 'meridian-constructions',
        profiles: [
          {
            id: 'profile_admin',
            name: 'Admin',
            username: 'admin',
            contact: 'admin@meridian.in',
            role: 'admin',
            isActive: true,
            passwordSalt: pwdSalt,
            passwordHash: pwdHash,
            pinSalt: 'pin-salt',
            pinHash: hashPasscodePbkdf2('4829', 'pin-salt'),
          },
        ],
      }),
    });

    const badRes = await fetch(`${baseUrl}/api/workspace/terminate`, {
      method: 'POST',
      headers,
      body: JSON.stringify({
        workspaceId: 'meridian-constructions',
        adminPassword: 'WrongPassword@1',
      }),
    });
    assert.equal(badRes.status, 403);

    const okRes = await fetch(`${baseUrl}/api/workspace/terminate`, {
      method: 'POST',
      headers,
      body: JSON.stringify({
        workspaceId: 'meridian-constructions',
        adminPassword: 'Admin@999',
      }),
    });
    assert.equal(okRes.status, 200);
    const termJson = await okRes.json();
    assert.ok(termJson.epochId);

    // Stale device syncing old profile/reminder without new epochId must NOT resurrect Turso data
    const staleProfileSync = await fetch(`${baseUrl}/api/profiles/sync`, {
      method: 'POST',
      headers,
      body: JSON.stringify({
        workspaceId: 'meridian-constructions',
        epochId: '',
        profiles: [
          {
            id: 'stale-admin',
            name: 'Stale Admin',
            username: 'staleadmin',
            contact: '9876543210',
            role: 'admin',
            isActive: true,
          },
        ],
      }),
    });
    const staleProfJson = await staleProfileSync.json();
    assert.equal(staleProfJson.workspaceTerminated, true);
    assert.equal(staleProfJson.profiles.length, 0);
    assert.equal(staleProfJson.epochId, termJson.epochId);

    const staleReminderSync = await fetch(`${baseUrl}/api/reminders/sync`, {
      method: 'POST',
      headers,
      body: JSON.stringify({
        workspaceId: 'meridian-constructions',
        epochId: 'old-epoch',
        items: [
          {
            id: 'stale-rem-1',
            title: 'Stale Reminder',
            updatedAt: '2026-12-14T10:00:00.000Z',
          },
        ],
      }),
    });
    const staleRemJson = await staleReminderSync.json();
    assert.equal(staleRemJson.workspaceTerminated, true);
    assert.equal(staleRemJson.items.length, 0);

    const profilesAfter = await fetch(
      `${baseUrl}/api/profiles?workspaceId=meridian-constructions`,
      { headers },
    );
    const profilesJson = await profilesAfter.json();
    assert.equal(profilesJson.profiles.length, 0);
  } finally {
    await cleanup();
  }
});

test('loadLocalEnvFile populates missing env keys without overwriting set values', () => {
  const tmpFile = path.join(os.tmpdir(), `meridian-env-${Date.now()}.env`);
  fs.writeFileSync(
    tmpFile,
    '# comment\nMERIDIAN_TEST_URL="libsql://sample-db.turso.io"\nMERIDIAN_TEST_EXISTING=from_file\n',
  );
  process.env.MERIDIAN_TEST_EXISTING = 'from_render';
  delete process.env.MERIDIAN_TEST_URL;
  try {
    loadLocalEnvFile(tmpFile);
    assert.equal(process.env.MERIDIAN_TEST_URL, 'libsql://sample-db.turso.io');
    assert.equal(process.env.MERIDIAN_TEST_EXISTING, 'from_render');
  } finally {
    delete process.env.MERIDIAN_TEST_URL;
    delete process.env.MERIDIAN_TEST_EXISTING;
    fs.rmSync(tmpFile, { force: true });
  }
});

test('cron/check-reminders dispatches due reminder emails respecting role visibility without duplicates', async () => {
  const sent = [];
  const { baseUrl, cleanup } = await startTestServer('', {
    sendEmailFn: async (msg) => {
      sent.push(msg);
      return { ok: true, messageId: `mock-${sent.length}` };
    },
  });
  try {
    await fetch(`${baseUrl}/api/profiles/sync`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        workspaceId: 'meridian-constructions',
        profiles: [
          {
            id: 'admin-1',
            name: 'Boss Admin',
            username: 'Boss',
            contact: 'boss@meridian.in',
            role: 'admin',
            isActive: true,
          },
          {
            id: 'mgr-1',
            name: 'Maya Manager',
            username: 'Maya',
            contact: 'maya@meridian.in',
            role: 'manager',
            isActive: true,
          },
          {
            id: 'usr-1',
            name: 'Kiran User',
            username: 'Kiran',
            contact: 'kiran@meridian.in',
            role: 'normalUser',
            isActive: true,
          },
          {
            id: 'usr-no-mail',
            name: 'No Mail User',
            username: 'NoMail',
            contact: '9876543210',
            role: 'normalUser',
            isActive: true,
          },
        ],
      }),
    });

    const dueNowIso = new Date().toISOString();
    await fetch(`${baseUrl}/api/reminders/sync`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        workspaceId: 'meridian-constructions',
        items: [
          {
            id: 'rem-admin-shared-kiran',
            title: 'Site Tender Submission',
            category: 'tenderReminder',
            status: 'active',
            dueDateTime: dueNowIso,
            createdByUserId: 'admin-1',
            visibleToUserIds: ['usr-1'],
            reminders: [
              {
                id: 'slot-1',
                fireAt: dueNowIso,
                label: 'Due Now',
              },
            ],
            updatedAt: dueNowIso,
          },
          {
            id: 'rem-completed-skip',
            title: 'Already Completed',
            category: 'siteReminder',
            status: 'completed',
            dueDateTime: dueNowIso,
            createdByUserId: 'admin-1',
            reminders: [
              {
                id: 'slot-2',
                fireAt: dueNowIso,
                label: 'Due Now',
              },
            ],
            updatedAt: dueNowIso,
          },
        ],
      }),
    });

    const res1 = await fetch(`${baseUrl}/api/cron/check-reminders`);
    assert.equal(res1.status, 200);
    const json1 = await res1.json();
    assert.equal(json1.sentCount, 2);
    const recipientEmails = sent.map((m) => m.to).sort();
    assert.deepEqual(recipientEmails, ['boss@meridian.in', 'kiran@meridian.in']);
    assert.ok(sent[0].subject.includes('Site Tender Submission'));

    // Second run must NOT send duplicate emails for the same slot
    const res2 = await fetch(`${baseUrl}/api/cron/check-reminders`);
    const json2 = await res2.json();
    assert.equal(json2.sentCount, 0);
  } finally {
    await cleanup();
  }
});
