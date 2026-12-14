import crypto from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import cors from 'cors';
import express from 'express';
import { createTursoClient, ensureSchema, loadLocalEnvFile } from './db.js';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const WEB_PUBLIC_DIR = path.resolve(__dirname, '..', 'public');

const PBKDF2_ITERATIONS = 10000;

function constantTimeEquals(a, b) {
  const bufA = Buffer.from(String(a));
  const bufB = Buffer.from(String(b));
  if (bufA.length !== bufB.length) return false;
  return crypto.timingSafeEqual(bufA, bufB);
}

export function hashPasscodePbkdf2(secret, salt, iterations = PBKDF2_ITERATIONS) {
  const derived = crypto
    .pbkdf2Sync(
      Buffer.from(String(secret).trim(), 'utf8'),
      Buffer.from(String(salt), 'utf8'),
      iterations,
      32,
      'sha256',
    )
    .toString('hex');
  return `pbkdf2_sha256$${iterations}$${derived}`;
}

export function verifyPasscodeHash(secret, salt, expectedHash) {
  const expected = String(expectedHash ?? '');
  if (!expected || !salt) return false;

  if (expected.startsWith('pbkdf2_sha256$')) {
    const parts = expected.split('$');
    const iterations =
      parts.length === 3 ? Number.parseInt(parts[1], 10) || PBKDF2_ITERATIONS : PBKDF2_ITERATIONS;
    const actual = hashPasscodePbkdf2(secret, salt, iterations);
    return constantTimeEquals(actual, expected);
  }

  // Legacy single-round salted SHA-256 verification
  const legacyActual = crypto
    .createHash('sha256')
    .update(`${String(salt)}:${String(secret).trim()}`)
    .digest('hex');
  return constantTimeEquals(legacyActual, expected);
}

function sanitizeStoredProfilePayload(rawProfile) {
  const sanitized = { ...rawProfile };
  // Never store plaintext secrets inside Turso JSON or relational columns
  delete sanitized.password;
  delete sanitized.rawPassword;
  delete sanitized.pin;
  delete sanitized.rawPin;

  if (!sanitized.passwordHash && rawProfile.rawPassword) {
    const salt = crypto.randomBytes(16).toString('base64url');
    sanitized.passwordSalt = salt;
    sanitized.passwordHash = hashPasscodePbkdf2(rawProfile.rawPassword, salt);
  }
  if (!sanitized.pinHash && rawProfile.rawPin) {
    const salt = crypto.randomBytes(16).toString('base64url');
    sanitized.pinSalt = salt;
    sanitized.pinHash = hashPasscodePbkdf2(rawProfile.rawPin, salt);
  }
  return sanitized;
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

function createRateLimiter({ windowMs, maxRequests, message }) {
  const hits = new Map();
  return (req, res, next) => {
    const now = Date.now();
    const clientIp = String(
      req.headers['x-forwarded-for']?.split(',')[0]?.trim() ||
        req.socket?.remoteAddress ||
        'unknown',
    );
    const entry = hits.get(clientIp);
    if (!entry || now >= entry.resetAt) {
      hits.set(clientIp, { count: 1, resetAt: now + windowMs });
      return next();
    }
    entry.count += 1;
    const remaining = Math.max(0, maxRequests - entry.count);
    res.setHeader('X-RateLimit-Limit', String(maxRequests));
    res.setHeader('X-RateLimit-Remaining', String(remaining));
    if (entry.count > maxRequests) {
      const retryAfterSecs = Math.max(1, Math.ceil((entry.resetAt - now) / 1000));
      res.setHeader('Retry-After', String(retryAfterSecs));
      return res.status(429).json({
        ok: false,
        error: message,
        retryAfterSeconds: retryAfterSecs,
      });
    }
    return next();
  };
}

async function logSecurityEvent(db, { workspaceId, eventType, actor, detail }) {
  try {
    await db.execute({
      sql: `INSERT INTO meridian_security_logs (workspace_id, event_type, actor, detail, created_at)
            VALUES (?, ?, ?, ?, ?)`,
      args: [
        cleanWorkspaceId(workspaceId),
        String(eventType),
        String(actor || 'System').slice(0, 80),
        String(detail || '').slice(0, 300),
        new Date().toISOString(),
      ],
    });
  } catch {
    // Do not break requests if audit logging fails
  }
}

export function createApp({
  db = createTursoClient(),
  apiKey = process.env.MERIDIAN_API_KEY ?? '',
  allowedOrigins = process.env.ALLOWED_ORIGINS ?? '*',
  apiRateLimitMax = Number(process.env.API_RATE_LIMIT_MAX ?? 120),
  authRateLimitMax = Number(process.env.AUTH_RATE_LIMIT_MAX ?? 15),
} = {}) {
  const app = express();
  const configuredApiKey = String(apiKey).trim();

  app.disable('x-powered-by');
  app.use((_req, res, next) => {
    res.setHeader('X-Content-Type-Options', 'nosniff');
    res.setHeader('X-Frame-Options', 'DENY');
    res.setHeader('Referrer-Policy', 'no-referrer');
    res.setHeader('X-XSS-Protection', '0');
    res.setHeader('Strict-Transport-Security', 'max-age=31536000; includeSubDomains');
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

  const generalApiLimiter = createRateLimiter({
    windowMs: 60_000,
    maxRequests: apiRateLimitMax,
    message: 'API rate limit exceeded. Please wait before retrying.',
  });
  const strictAuthLimiter = createRateLimiter({
    windowMs: 60_000,
    maxRequests: authRateLimitMax,
    message: 'Too many login requests from this IP. Please slow down.',
  });

  app.use('/api', generalApiLimiter);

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

  const hasWebBundle = fs.existsSync(path.join(WEB_PUBLIC_DIR, 'index.html'));
  if (hasWebBundle) {
    app.use(express.static(WEB_PUBLIC_DIR));
  }

  // Root info / health probe
  app.get('/', async (_req, res) => {
    if (hasWebBundle) {
      return res.sendFile(path.join(WEB_PUBLIC_DIR, 'index.html'));
    }
    return res.json({
      ok: true,
      service: 'Meridian Constructions Reminder Backend',
      database: 'Turso (libSQL)',
      security: 'PBKDF2-HMAC-SHA256 + Rate Limiting',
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

  // Public non-secret health & setup status probe
  app.get('/api/config/public', async (_req, res) => {
    try {
      await db.execute('SELECT 1 AS alive');
      res.json({
        ok: true,
        tursoConfigured: Boolean((process.env.TURSO_DATABASE_URL ?? '').trim()),
        requiresApiKey: configuredApiKey.length > 0,
        database: 'turso-libsql',
      });
    } catch (err) {
      res.status(503).json({ ok: false, error: String(err?.message ?? err) });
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
        hashAlgorithm: 'pbkdf2_sha256',
        activeReminders: Number(remindersCountRes.rows[0]?.cnt ?? 0),
        profiles: Number(profilesCountRes.rows[0]?.cnt ?? 0),
        timestamp: new Date().toISOString(),
      });
    } catch (err) {
      res.status(500).json({ ok: false, error: String(err?.message ?? err) });
    }
  });

  // Server-side login endpoint with persistent Turso brute-force rate limiting
  app.post('/api/auth/login', requireApiKey, strictAuthLimiter, async (req, res) => {
    try {
      const workspaceId = cleanWorkspaceId(req.body?.workspaceId);
      const identifier = String(req.body?.identifier ?? '').trim().toLowerCase();
      const secret = String(req.body?.secret ?? '');
      const usePin = req.body?.usePin !== false;

      if (!identifier || !secret) {
        return res.status(400).json({
          ok: false,
          error: 'Enter valid Login ID and Password/PIN.',
        });
      }

      const limitKey = `${workspaceId}:${identifier}`;
      const now = Date.now();

      const limitRes = await db.execute({
        sql: 'SELECT failed_attempts, lockout_count, lockout_until FROM meridian_login_limits WHERE identifier_key = ?',
        args: [limitKey],
      });
      const limitRow = limitRes.rows[0];
      let failedAttempts = Number(limitRow?.failed_attempts ?? 0);
      let lockoutCount = Number(limitRow?.lockout_count ?? 0);
      const lockoutUntilMs = limitRow?.lockout_until ? Date.parse(String(limitRow.lockout_until)) : 0;

      if (lockoutUntilMs > now) {
        const retrySecs = Math.max(1, Math.ceil((lockoutUntilMs - now) / 1000));
        res.setHeader('Retry-After', String(retrySecs));
        await logSecurityEvent(db, {
          workspaceId,
          eventType: 'RATE_LIMIT_BLOCK',
          actor: identifier,
          detail: `Blocked login during active Turso lockout (${retrySecs}s remaining).`,
        });
        return res.status(429).json({
          ok: false,
          lockedOut: true,
          retryAfterSeconds: retrySecs,
          error: `Too many failed attempts. Wait ${retrySecs}s before trying again.`,
        });
      }

      const profileRes = await db.execute({
        sql: `SELECT id, username, contact, role, is_active, password_hash, password_salt, pin_hash, pin_salt, payload
              FROM meridian_profiles
              WHERE workspace_id = ? AND deleted_at IS NULL AND is_active = 1
                AND (LOWER(username) = ? OR LOWER(contact) = ?)
              LIMIT 1`,
        args: [workspaceId, identifier, identifier],
      });

      const row = profileRes.rows[0];
      const payload = row ? safeJsonParse(row.payload) : null;
      const hashToCheck = usePin
        ? String(row?.pin_hash || payload?.pinHash || '')
        : String(row?.password_hash || payload?.passwordHash || '');
      const saltToUse = usePin
        ? String(row?.pin_salt || payload?.pinSalt || '')
        : String(row?.password_salt || payload?.passwordSalt || '');

      const verified = Boolean(
        row && verifyPasscodeHash(secret, saltToUse, hashToCheck),
      );

      if (!verified) {
        failedAttempts += 1;
        let nextLockoutUntil = null;
        if (failedAttempts >= 5) {
          lockoutCount += 1;
          const lockSecs = lockoutCount >= 3 ? 600 : lockoutCount === 2 ? 120 : 30;
          nextLockoutUntil = new Date(now + lockSecs * 1000).toISOString();
          failedAttempts = 0;

          await db.execute({
            sql: `INSERT INTO meridian_login_limits (identifier_key, failed_attempts, lockout_count, lockout_until, last_attempt_at)
                  VALUES (?, ?, ?, ?, ?)
                  ON CONFLICT (identifier_key) DO UPDATE SET
                    failed_attempts = excluded.failed_attempts,
                    lockout_count = excluded.lockout_count,
                    lockout_until = excluded.lockout_until,
                    last_attempt_at = excluded.last_attempt_at`,
            args: [limitKey, failedAttempts, lockoutCount, nextLockoutUntil, new Date(now).toISOString()],
          });

          await logSecurityEvent(db, {
            workspaceId,
            eventType: 'LOGIN_LOCKOUT',
            actor: identifier,
            detail: `5 failed attempts — locked in Turso for ${lockSecs}s (escalation #${lockoutCount}).`,
          });

          res.setHeader('Retry-After', String(lockSecs));
          return res.status(429).json({
            ok: false,
            lockedOut: true,
            retryAfterSeconds: lockSecs,
            error: `Security Lockout: 5 invalid attempts. Wait ${lockSecs} seconds.`,
          });
        }

        await db.execute({
          sql: `INSERT INTO meridian_login_limits (identifier_key, failed_attempts, lockout_count, lockout_until, last_attempt_at)
                VALUES (?, ?, ?, NULL, ?)
                ON CONFLICT (identifier_key) DO UPDATE SET
                  failed_attempts = excluded.failed_attempts,
                  last_attempt_at = excluded.last_attempt_at`,
          args: [limitKey, failedAttempts, lockoutCount, new Date(now).toISOString()],
        });

        await logSecurityEvent(db, {
          workspaceId,
          eventType: 'LOGIN_FAILED',
          actor: identifier,
          detail: `Invalid ${usePin ? 'PIN' : 'Password'} attempt (${failedAttempts}/5).`,
        });

        return res.status(401).json({
          ok: false,
          attemptsRemaining: 5 - failedAttempts,
          error: `Invalid ID or ${usePin ? 'PIN Lock' : 'Password'} (${5 - failedAttempts} attempt(s) left).`,
        });
      }

      // Reset rate-limit counter on success
      await db.execute({
        sql: 'DELETE FROM meridian_login_limits WHERE identifier_key = ?',
        args: [limitKey],
      });

      // Automatically upgrade legacy single-round SHA-256 hash to PBKDF2-HMAC-SHA256
      if (!hashToCheck.startsWith('pbkdf2_sha256$') && payload) {
        const newSalt = crypto.randomBytes(16).toString('base64url');
        const newHash = hashPasscodePbkdf2(secret, newSalt);
        if (usePin) {
          payload.pinSalt = newSalt;
          payload.pinHash = newHash;
        } else {
          payload.passwordSalt = newSalt;
          payload.passwordHash = newHash;
        }
        await db.execute({
          sql: `UPDATE meridian_profiles
                SET ${usePin ? 'pin_hash = ?, pin_salt = ?' : 'password_hash = ?, password_salt = ?'},
                    hash_algorithm = 'pbkdf2_sha256',
                    payload = ?,
                    updated_at = ?
                WHERE workspace_id = ? AND id = ?`,
          args: [newHash, newSalt, JSON.stringify(payload), new Date().toISOString(), workspaceId, row.id],
        });
      }

      await logSecurityEvent(db, {
        workspaceId,
        eventType: 'LOGIN_SUCCESS',
        actor: payload?.name ?? identifier,
        detail: `Verified via server PBKDF2-SHA256 (${usePin ? 'PIN' : 'Password'}).`,
      });

      return res.json({
        ok: true,
        profile: payload,
      });
    } catch (err) {
      return res.status(500).json({ ok: false, error: String(err?.message ?? err) });
    }
  });

  // Read security audit logs stored in Turso
  app.get('/api/security/logs', requireApiKey, async (req, res) => {
    try {
      const workspaceId = cleanWorkspaceId(req.query.workspaceId ?? req.query.workspace_id);
      const result = await db.execute({
        sql: `SELECT event_type, actor, detail, created_at
              FROM meridian_security_logs
              WHERE workspace_id = ?
              ORDER BY id DESC
              LIMIT 50`,
        args: [workspaceId],
      });
      res.json({ ok: true, workspaceId, logs: result.rows });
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

  // Pull & sync employee & admin profiles into Turso (hashed credentials only)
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
        await logSecurityEvent(db, {
          workspaceId,
          eventType: 'PROFILE_DELETED',
          actor: delId,
          detail: 'Employee profile deactivated/deleted in Turso.',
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

        const sanitized = sanitizeStoredProfilePayload(rawProfile);
        const username = String(sanitized.username ?? '').trim();
        const contact = String(sanitized.contact ?? '').trim();
        const role = String(sanitized.role ?? 'normalUser').trim();
        const isActive = sanitized.isActive === false ? 0 : 1;
        const passwordHash = String(sanitized.passwordHash ?? '');
        const passwordSalt = String(sanitized.passwordSalt ?? '');
        const pinHash = String(sanitized.pinHash ?? '');
        const pinSalt = String(sanitized.pinSalt ?? '');
        const hashAlgorithm = passwordHash.startsWith('pbkdf2_sha256$')
          ? 'pbkdf2_sha256'
          : 'sha256_legacy';

        await db.execute({
          sql: `INSERT INTO meridian_profiles
                  (id, workspace_id, username, contact, role, is_active,
                   password_hash, password_salt, pin_hash, pin_salt, hash_algorithm,
                   payload, updated_at, deleted_at)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, NULL)
                ON CONFLICT (workspace_id, id) DO UPDATE SET
                  username = excluded.username,
                  contact = excluded.contact,
                  role = excluded.role,
                  is_active = excluded.is_active,
                  password_hash = excluded.password_hash,
                  password_salt = excluded.password_salt,
                  pin_hash = excluded.pin_hash,
                  pin_salt = excluded.pin_salt,
                  hash_algorithm = excluded.hash_algorithm,
                  payload = excluded.payload,
                  updated_at = excluded.updated_at`,
          args: [
            id,
            workspaceId,
            username,
            contact,
            role,
            isActive,
            passwordHash,
            passwordSalt,
            pinHash,
            pinSalt,
            hashAlgorithm,
            JSON.stringify(sanitized),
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

  // Public Legal & Privacy Policy endpoint for Google Play, Windows Store & Regulatory Verification
  app.get(['/privacy-policy', '/privacy'], (_req, res) => {
    res.setHeader('Content-Type', 'text/html; charset=utf-8');
    res.send(`<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title>Privacy Policy — Meridian Constructions Reminder App</title>
  <style>
    :root {
      --canvas: #F6F5F0;
      --card: #FFFFFF;
      --navy: #172542;
      --navy-mid: #253B66;
      --brass: #C28E3B;
      --ink: #14213B;
      --muted: #4F607A;
      --border: #DCE3EE;
      --ok: #159C6F;
    }
    * { box-sizing: border-box; }
    body {
      margin: 0;
      font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif;
      background: var(--canvas);
      color: var(--ink);
      line-height: 1.6;
      padding: 28px 16px 48px;
    }
    .wrap {
      max-width: 820px;
      margin: 0 auto;
      background: var(--card);
      border: 1px solid var(--border);
      border-radius: 22px;
      overflow: hidden;
      box-shadow: 0 18px 40px rgba(23, 37, 66, 0.1);
    }
    header {
      background: linear-gradient(135deg, var(--navy), var(--navy-mid));
      color: #FFFFFF;
      padding: 28px 28px 24px;
    }
    .eyebrow {
      font-size: 11px;
      font-weight: 800;
      letter-spacing: 1.2px;
      color: #DDA852;
      text-transform: uppercase;
      margin: 0 0 6px;
    }
    h1 {
      margin: 0;
      font-size: 24px;
      font-weight: 800;
    }
    .meta {
      display: flex;
      flex-wrap: wrap;
      gap: 10px;
      padding: 16px 28px;
      background: #F1F4F9;
      border-bottom: 1px solid var(--border);
      font-size: 12.5px;
      font-weight: 700;
      color: var(--navy);
    }
    .pill {
      background: #FFFFFF;
      border: 1px solid var(--border);
      padding: 4px 12px;
      border-radius: 999px;
    }
    main { padding: 24px 28px 30px; }
    section {
      margin-bottom: 20px;
      padding: 18px;
      border-radius: 14px;
      background: #FAF9F6;
      border: 1px solid var(--border);
    }
    h2 {
      margin: 0 0 10px;
      font-size: 16px;
      color: var(--navy);
    }
    ul {
      margin: 0;
      padding-left: 20px;
      color: var(--muted);
      font-size: 14px;
    }
    li { margin-bottom: 8px; }
    footer {
      padding: 16px 28px;
      border-top: 1px solid var(--border);
      background: #F1F4F9;
      font-size: 12.5px;
      color: var(--muted);
    }
  </style>
</head>
<body>
  <div class="wrap">
    <header>
      <p class="eyebrow">Meridian Constructions · Official Legal &amp; Data Protection Policy</p>
      <h1>Privacy Policy — Meridian Constructions Reminder App</h1>
    </header>
    <div class="meta">
      <span class="pill">Effective Date: December 14, 2026</span>
      <span class="pill">Platforms: Android APK, Windows EXE &amp; Web</span>
      <span class="pill">Security: PBKDF2-HMAC-SHA256 &amp; HTTPS</span>
    </div>
    <main>
      <section>
        <h2>1. Information &amp; Data We Collect</h2>
        <ul>
          <li><strong>User Identity &amp; Profile Data:</strong> Full Name, Username, Mail ID or Mobile Number, and Role Permission Level (Admin, Manager Profile, or Normal User) strictly for authenticated workspace access.</li>
          <li><strong>Task &amp; Reminder Records:</strong> Reminder Title, Optional Tender ID and Client Name (for Tender reminders), Location/Site, Category or Custom Category label, Due Dates, Multi-slot Notification Rules, and Selected Alert Tune.</li>
          <li><strong>Security &amp; Audit Logs:</strong> Login failure counters, rate-limit lockout timestamps, idle auto-lock records, and authentication audit events for security verification.</li>
        </ul>
      </section>
      <section>
        <h2>2. Cryptographic Credential Protection</h2>
        <ul>
          <li><strong>Zero Plaintext Storage:</strong> Passwords and 4 to 8 digit PIN locks are never stored or displayed in plaintext on devices, in Employee lists, or in the cloud database.</li>
          <li><strong>PBKDF2-HMAC-SHA256 Hashing:</strong> Every Password and PIN is salted with a unique 16-byte random salt and hashed using 10,000 PBKDF2-HMAC-SHA256 iterations.</li>
          <li><strong>Brute-Force Rate Limiting &amp; Auto-Lock:</strong> Escalating login lockouts after 5 invalid attempts and automatic idle session logout (default 5 minutes) protect unauthorized access.</li>
        </ul>
      </section>
      <section>
        <h2>3. Data Storage, Encrypted Sync &amp; Zero Tracking</h2>
        <ul>
          <li><strong>Local Offline Storage:</strong> Reminder schedules and encrypted profile records are stored on-device so offline notifications and alarms work reliably without internet.</li>
          <li><strong>Encrypted HTTPS Sync:</strong> Workspace data synchronizes exclusively over HTTPS to Meridian Constructions' Render + Turso (libSQL) backend with strict SSRF/URL security checks.</li>
          <li><strong>No Ad Tech or Data Selling:</strong> We do not collect advertising IDs, tracking cookies, or background GPS location, and we never sell or rent user data to third parties.</li>
        </ul>
      </section>
      <section>
        <h2>4. Device Permissions (Android APK &amp; Windows EXE)</h2>
        <ul>
          <li><strong>Notifications, Exact Alarms &amp; Boot Receiver:</strong> Used strictly to trigger scheduled pop-up reminders and offline alarms on time, even after reboot or while closed.</li>
          <li><strong>Internet Access:</strong> Used strictly for encrypted HTTPS workspace synchronization across Android, Windows, and Web.</li>
          <li><strong>Optional File Selection:</strong> Used only when you manually select a custom notification sound file.</li>
        </ul>
      </section>
      <section>
        <h2>5. Data Retention, Deletion &amp; Legal Compliance</h2>
        <ul>
          <li><strong>Automated Retention:</strong> Completed standard reminders are automatically removed after their due date; annual statutory categories (Income Tax &amp; Software License Renewal) roll forward annually.</li>
          <li><strong>User &amp; Admin Controls:</strong> Authorized users and Admins may update or delete reminders and remove employee profiles at any time.</li>
          <li><strong>Statutory Alignment:</strong> Maintained in accordance with India's Digital Personal Data Protection Act, 2023 (DPDP Act), Information Technology Act security practices, and corporate audit compliance.</li>
        </ul>
      </section>
    </main>
    <footer>
      Data Fiduciary: <strong>Meridian Constructions</strong> &middot; Public Verification URL: <code>https://reminder-app-m9rt.onrender.com/privacy-policy</code>
    </footer>
  </div>
</body>
</html>`);
  });

  if (hasWebBundle) {
    app.get('*', (req, res, next) => {
      if (
        req.path.startsWith('/api/') ||
        req.path.startsWith('/rest/') ||
        req.path === '/health'
      ) {
        return next();
      }
      return res.sendFile(path.join(WEB_PUBLIC_DIR, 'index.html'));
    });
  }

  return app;
}

const isDirectEntry =
  process.argv[1] &&
  import.meta.url.endsWith(process.argv[1].replaceAll('\\', '/'));

if (isDirectEntry) {
  loadLocalEnvFile();
  const port = Number(process.env.PORT ?? 10000);
  const db = createTursoClient();
  ensureSchema(db)
    .then(() => {
      const app = createApp({ db });
      app.listen(port, () => {
        console.log(
          `Meridian Constructions Reminder Backend listening on port ${port} (Turso/libSQL + PBKDF2 + Rate Limiting)`,
        );
      });
    })
    .catch((err) => {
      console.error('Failed to initialize Turso database schema:', err);
      process.exit(1);
    });
}
