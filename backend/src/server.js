import crypto from 'node:crypto';
import cors from 'cors';
import express from 'express';
import { createTursoClient, ensureSchema } from './db.js';

function constantTimeEquals(a, b) {
  const bufA = Buffer.from(String(a));
  const bufB = Buffer.from(String(b));
  if (bufA.length !== bufB.length) return false;
  return crypto.timingSafeEqual(bufA, bufB);
}

function cleanWorkspaceId(raw) {
  const trimmed = String(raw ?? '').trim();
  return trimmed.length > 0 ? trimmed.slice(0, 80) : 'meridian-constructions';
}

function parseIsoTimestampMs(raw) {
  if (!raw) return 0;
  const ms = Date.parse(String(raw));
  return Number.isNaN(ms) ? 0 : ms;
}

function safeJsonParse(raw) {
  try {
    return typeof raw === 'string' ? JSON.parse(raw) : raw;
  } catch {
    return null;
  }
}

export function createApp({
  db = createTursoClient(),
  apiKey = process.env.MERIDIAN_API_KEY ?? '',
  allowedOrigins = process.env.ALLOWED_ORIGINS ?? '*',
} = {}) {
  const app = express();
  const configuredApiKey = String(apiKey).trim();

  app.disable('x-powered-by');
  app.use((req, res, next) => {
    res.setHeader('X-Content-Type-Options', 'nosniff');
    res.setHeader('X-Frame-Options', 'DENY');
    res.setHeader('Referrer-Policy', 'no-referrer');
    next();
  });

  const originSetting =
    String(allowedOrigins).trim() === '*' || String(allowedOrigins).trim() === ''
      ? '*'
      : String(allowedOrigins)
          .split(',')
          .map((o) => o.trim())
          .filter(Boolean);

  app.use(
    cors({
      origin: originSetting,
      methods: ['GET', 'POST', 'PUT', 'DELETE', 'OPTIONS'],
      allowedHeaders: ['Content-Type', 'Authorization', 'x-api-key', 'apikey', 'Prefer'],
    }),
  );
  app.use(express.json({ limit: '2mb' }));

  const requireApiKey = (req, res, next) => {
    if (!configuredApiKey) return next();
    const headerKey = req.get('x-api-key') || req.get('apikey') || '';
    const authHeader = req.get('authorization') || '';
    const bearer = authHeader.toLowerCase().startsWith('bearer ')
      ? authHeader.slice(7).trim()
      : '';
    const candidate = String(headerKey || bearer).trim();

    if (!candidate || !constantTimeEquals(candidate, configuredApiKey)) {
      return res.status(401).json({
        ok: false,
        error: 'Unauthorized: invalid or missing API key.',
      });
    }
    return next();
  };

  // Root & Render health probe
  app.get('/', async (_req, res) => {
    res.json({
      ok: true,
      service: 'Meridian Constructions Reminder Backend',
      database: 'Turso (libSQL)',
      health: '/health',
    });
  });

  app.get('/health', async (_req, res) => {
    try {
      await db.execute('SELECT 1 AS alive');
      res.json({
        ok: true,
        service: 'meridian-reminder-backend',
        database: 'turso-libsql',
        connected: true,
        timestamp: new Date().toISOString(),
      });
    } catch (err) {
      res.status(503).json({
        ok: false,
        service: 'meridian-reminder-backend',
        database: 'turso-libsql',
        connected: false,
        error: String(err?.message ?? err),
      });
    }
  });

  // Sync status summary (verifies API key + Turso counts)
  app.get('/api/sync/status', requireApiKey, async (req, res) => {
    try {
      const workspaceId = cleanWorkspaceId(req.query.workspaceId ?? req.query.workspace_id);
      const remindersCountRes = await db.execute({
        sql: 'SELECT COUNT(*) AS cnt FROM meridian_reminders WHERE workspace_id = ? AND deleted_at IS NULL',
        args: [workspaceId],
      });
      const profilesCountRes = await db.execute({
        sql: 'SELECT COUNT(*) AS cnt FROM meridian_profiles WHERE workspace_id = ? AND deleted_at IS NULL',
        args: [workspaceId],
      });
      res.json({
        ok: true,
        workspaceId,
        database: 'turso-libsql',
        activeReminders: Number(remindersCountRes.rows[0]?.cnt ?? 0),
        profiles: Number(profilesCountRes.rows[0]?.cnt ?? 0),
        timestamp: new Date().toISOString(),
      });
    } catch (err) {
      res.status(500).json({ ok: false, error: String(err?.message ?? err) });
    }
  });

  // Pull reminders for a workspace
  app.get('/api/reminders', requireApiKey, async (req, res) => {
    try {
      const workspaceId = cleanWorkspaceId(req.query.workspaceId ?? req.query.workspace_id);
      const result = await db.execute({
        sql: `SELECT id, workspace_id, payload, updated_at, deleted_at
              FROM meridian_reminders
              WHERE workspace_id = ?
              ORDER BY updated_at DESC`,
        args: [workspaceId],
      });
      const items = result.rows
        .map((row) => safeJsonParse(row.payload))
        .filter(Boolean);
      res.json({ ok: true, workspaceId, items });
    } catch (err) {
      res.status(500).json({ ok: false, error: String(err?.message ?? err) });
    }
  });

  // Last-write-wins bidirectional reminder sync
  app.post('/api/reminders/sync', requireApiKey, async (req, res) => {
    try {
      const workspaceId = cleanWorkspaceId(req.body?.workspaceId);
      const incoming = Array.isArray(req.body?.items) ? req.body.items : [];

      const existingRes = await db.execute({
        sql: 'SELECT id, payload, updated_at FROM meridian_reminders WHERE workspace_id = ?',
        args: [workspaceId],
      });

      const existingUpdatedMs = new Map();
      for (const row of existingRes.rows) {
        existingUpdatedMs.set(String(row.id), parseIsoTimestampMs(row.updated_at));
      }

      let pushedCount = 0;
      for (const rawItem of incoming) {
        if (!rawItem || typeof rawItem !== 'object' || !rawItem.id) continue;
        const id = String(rawItem.id).trim();
        if (!id) continue;

        const updatedAt = String(rawItem.updatedAt ?? new Date().toISOString());
        const deletedAt = rawItem.deletedAt ? String(rawItem.deletedAt) : null;
        const incomingMs = parseIsoTimestampMs(updatedAt);
        const currentMs = existingUpdatedMs.get(id) ?? -1;

        if (incomingMs >= currentMs) {
          await db.execute({
            sql: `INSERT INTO meridian_reminders (id, workspace_id, payload, updated_at, deleted_at)
                  VALUES (?, ?, ?, ?, ?)
                  ON CONFLICT (workspace_id, id) DO UPDATE SET
                    payload = excluded.payload,
                    updated_at = excluded.updated_at,
                    deleted_at = excluded.deleted_at`,
            args: [id, workspaceId, JSON.stringify(rawItem), updatedAt, deletedAt],
          });
          pushedCount++;
        }
      }

      const mergedRes = await db.execute({
        sql: 'SELECT payload FROM meridian_reminders WHERE workspace_id = ?',
        args: [workspaceId],
      });
      const items = mergedRes.rows
        .map((row) => safeJsonParse(row.payload))
        .filter(Boolean);

      res.json({
        ok: true,
        workspaceId,
        pushedCount,
        totalCount: items.length,
        items,
      });
    } catch (err) {
      res.status(500).json({ ok: false, error: String(err?.message ?? err) });
    }
  });

  // Sync employee & admin profiles into Turso (hashed credentials only)
  app.get('/api/profiles', requireApiKey, async (req, res) => {
    try {
      const workspaceId = cleanWorkspaceId(req.query.workspaceId ?? req.query.workspace_id);
      const result = await db.execute({
        sql: `SELECT payload FROM meridian_profiles
              WHERE workspace_id = ? AND deleted_at IS NULL`,
        args: [workspaceId],
      });
      const profiles = result.rows
        .map((row) => safeJsonParse(row.payload))
        .filter(Boolean);
      res.json({ ok: true, workspaceId, profiles });
    } catch (err) {
      res.status(500).json({ ok: false, error: String(err?.message ?? err) });
    }
  });

  app.post('/api/profiles/sync', requireApiKey, async (req, res) => {
    try {
      const workspaceId = cleanWorkspaceId(req.body?.workspaceId);
      const incoming = Array.isArray(req.body?.profiles) ? req.body.profiles : [];
      const deletedIds = Array.isArray(req.body?.deletedIds)
        ? req.body.deletedIds.map((id) => String(id).trim()).filter(Boolean)
        : [];
      const nowIso = new Date().toISOString();

      for (const delId of deletedIds) {
        await db.execute({
          sql: `UPDATE meridian_profiles
                SET deleted_at = ?, updated_at = ?, is_active = 0
                WHERE workspace_id = ? AND id = ?`,
          args: [nowIso, nowIso, workspaceId, delId],
        });
      }

      for (const rawProfile of incoming) {
        if (!rawProfile || typeof rawProfile !== 'object' || !rawProfile.id) continue;
        const id = String(rawProfile.id).trim();
        if (!id) continue;

        const existingTombstone = await db.execute({
          sql: 'SELECT deleted_at FROM meridian_profiles WHERE workspace_id = ? AND id = ?',
          args: [workspaceId, id],
        });
        if (existingTombstone.rows.length > 0 && existingTombstone.rows[0].deleted_at) {
          continue;
        }

        const username = String(rawProfile.username ?? '').trim();
        const contact = String(rawProfile.contact ?? '').trim();
        const role = String(rawProfile.role ?? 'normalUser').trim();
        const isActive = rawProfile.isActive === false ? 0 : 1;

        await db.execute({
          sql: `INSERT INTO meridian_profiles
                  (id, workspace_id, username, contact, role, is_active, payload, updated_at, deleted_at)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, NULL)
                ON CONFLICT (workspace_id, id) DO UPDATE SET
                  username = excluded.username,
                  contact = excluded.contact,
                  role = excluded.role,
                  is_active = excluded.is_active,
                  payload = excluded.payload,
                  updated_at = excluded.updated_at`,
          args: [
            id,
            workspaceId,
            username,
            contact,
            role,
            isActive,
            JSON.stringify(rawProfile),
            nowIso,
          ],
        });
      }

      const activeRes = await db.execute({
        sql: `SELECT payload FROM meridian_profiles
              WHERE workspace_id = ? AND deleted_at IS NULL`,
        args: [workspaceId],
      });
      const profiles = activeRes.rows
        .map((row) => safeJsonParse(row.payload))
        .filter(Boolean);

      res.json({ ok: true, workspaceId, profiles });
    } catch (err) {
      res.status(500).json({ ok: false, error: String(err?.message ?? err) });
    }
  });

  // Compatibility routes for /rest/v1/meridian_reminders style callers
  app.get('/rest/v1/meridian_reminders', requireApiKey, async (req, res) => {
    try {
      const rawWs = String(req.query.workspace_id ?? '').replace(/^eq\./, '');
      if (!rawWs) {
        const probe = await db.execute('SELECT id FROM meridian_reminders LIMIT 1');
        return res.json(probe.rows);
      }
      const workspaceId = cleanWorkspaceId(rawWs);
      const rows = await db.execute({
        sql: 'SELECT id, payload, updated_at, deleted_at FROM meridian_reminders WHERE workspace_id = ?',
        args: [workspaceId],
      });
      return res.json(
        rows.rows.map((r) => ({
          id: r.id,
          payload: safeJsonParse(r.payload),
          updated_at: r.updated_at,
          deleted_at: r.deleted_at,
        })),
      );
    } catch (err) {
      return res.status(500).json({ error: String(err?.message ?? err) });
    }
  });

  app.post('/rest/v1/meridian_reminders', requireApiKey, async (req, res) => {
    try {
      const records = Array.isArray(req.body) ? req.body : [req.body];
      for (const rec of records) {
        if (!rec || !rec.id || !rec.payload) continue;
        const workspaceId = cleanWorkspaceId(rec.workspace_id);
        const updatedAt = String(rec.updated_at ?? new Date().toISOString());
        const deletedAt = rec.deleted_at ? String(rec.deleted_at) : null;
        await db.execute({
          sql: `INSERT INTO meridian_reminders (id, workspace_id, payload, updated_at, deleted_at)
                VALUES (?, ?, ?, ?, ?)
                ON CONFLICT (workspace_id, id) DO UPDATE SET
                  payload = excluded.payload,
                  updated_at = excluded.updated_at,
                  deleted_at = excluded.deleted_at`,
          args: [
            String(rec.id),
            workspaceId,
            JSON.stringify(rec.payload),
            updatedAt,
            deletedAt,
          ],
        });
      }
      return res.status(201).json({ ok: true });
    } catch (err) {
      return res.status(500).json({ error: String(err?.message ?? err) });
    }
  });

  return app;
}

const isDirectEntry =
  process.argv[1] &&
  import.meta.url.endsWith(process.argv[1].replaceAll('\\', '/'));

if (isDirectEntry) {
  const port = Number(process.env.PORT ?? 10000);
  const db = createTursoClient();
  ensureSchema(db)
    .then(() => {
      const app = createApp({ db });
      app.listen(port, () => {
        console.log(
          `Meridian Constructions Reminder Backend listening on port ${port} (Turso/libSQL ready)`,
        );
      });
    })
    .catch((err) => {
      console.error('Failed to initialize Turso database schema:', err);
      process.exit(1);
    });
}
