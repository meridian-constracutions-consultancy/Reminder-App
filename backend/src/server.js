import crypto from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import cors from 'cors';
import express from 'express';
import { createTursoClient, ensureSchema, loadLocalEnvFile } from './db.js';
import {
  buildReminderEmailContent,
  isEmailConfigured,
  isValidEmailAddress,
  sendMailViaEnv,
} from './mailer.js';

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
  delete sanitized.masterKey;
  delete sanitized.rawMasterKey;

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

async function getWorkspaceMeta(db, workspaceId) {
  try {
    const res = await db.execute({
      sql: 'SELECT epoch_id, terminated_at FROM meridian_workspace_meta WHERE workspace_id = ? LIMIT 1',
      args: [workspaceId],
    });
    const row = res.rows[0];
    if (!row) return null;
    return {
      epochId: String(row.epoch_id ?? ''),
      terminatedAt: row.terminated_at ? String(row.terminated_at) : null,
    };
  } catch {
    return null;
  }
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

export function resolveEmailRecipients(reminder, profiles) {
  const creatorId = String(reminder?.createdByUserId ?? '').trim();
  const creator = profiles.find((p) => p.id === creatorId);
  const creatorRole = creator ? String(creator.role ?? 'normalUser') : null;
  const sharedIds = Array.isArray(reminder?.visibleToUserIds)
    ? new Set(reminder.visibleToUserIds.map((v) => String(v)))
    : new Set();

  const seenEmails = new Set();
  const recipients = [];
  for (const profile of profiles) {
    if (profile.isActive === false) continue;
    const email = String(profile.contact ?? '').trim();
    if (!isValidEmailAddress(email)) continue;
    const role = String(profile.role ?? 'normalUser');
    const allowed =
      role === 'admin' ||
      (creatorId && profile.id === creatorId) ||
      sharedIds.has(profile.id) ||
      (role === 'manager' && creatorRole === 'normalUser');
    if (!allowed) continue;
    const lowerEmail = email.toLowerCase();
    if (seenEmails.has(lowerEmail)) continue;
    seenEmails.add(lowerEmail);
    recipients.push({
      email,
      name: String(profile.name ?? profile.username ?? 'Team Member'),
    });
  }
  return recipients;
}

export async function runDueEmailReminders(
  db,
  { nowMs = Date.now(), sendEmailFn = null, env = process.env } = {},
) {
  if (!sendEmailFn && !isEmailConfigured(env)) {
    return { ok: true, skipped: true, sentCount: 0 };
  }

  const sender = sendEmailFn ?? ((msg) => sendMailViaEnv(msg, env));
  const lookbackMs = 12 * 60 * 60 * 1000;
  const lookaheadMs = 60 * 1000;

  const [remRes, profRes] = await Promise.all([
    db.execute(
      'SELECT workspace_id, id, payload FROM meridian_reminders WHERE deleted_at IS NULL',
    ),
    db.execute(
      'SELECT workspace_id, payload FROM meridian_profiles WHERE deleted_at IS NULL AND is_active = 1',
    ),
  ]);

  const profilesByWs = new Map();
  for (const row of profRes.rows) {
    const ws = String(row.workspace_id ?? '');
    const p = safeJsonParse(row.payload);
    if (!p) continue;
    if (!profilesByWs.has(ws)) profilesByWs.set(ws, []);
    profilesByWs.get(ws).push(p);
  }

  let sentCount = 0;
  for (const row of remRes.rows) {
    const ws = String(row.workspace_id ?? '');
    const reminder = safeJsonParse(row.payload);
    if (!reminder || reminder.deletedAt || reminder.status === 'completed') {
      continue;
    }

    const profiles = profilesByWs.get(ws) ?? [];
    const recipients = resolveEmailRecipients(reminder, profiles);
    if (recipients.length === 0) continue;

    const slots = Array.isArray(reminder.reminders) ? reminder.reminders : [];
    for (const slot of slots) {
      if (!slot || !slot.fireAt) continue;
      const fireMs = Date.parse(String(slot.fireAt));
      if (Number.isNaN(fireMs)) continue;
      if (fireMs > nowMs + lookaheadMs || fireMs < nowMs - lookbackMs) {
        continue;
      }

      const slotKey = `${String(slot.id ?? '')}@${String(slot.fireAt)}`;
      for (const recipient of recipients) {
        const already = await db.execute({
          sql: `SELECT 1 FROM meridian_sent_emails
                WHERE workspace_id = ? AND reminder_id = ? AND slot_key = ? AND recipient_email = ?
                LIMIT 1`,
          args: [ws, String(row.id), slotKey, recipient.email.toLowerCase()],
        });
        if (already.rows.length > 0) continue;

        const mail = buildReminderEmailContent({
          recipientName: recipient.name,
          reminder,
          slot,
        });
        try {
          const delivery = await sender({
            to: recipient.email,
            ...mail,
          });
          if (delivery?.ok) {
            await db.execute({
              sql: `INSERT OR IGNORE INTO meridian_sent_emails
                      (workspace_id, reminder_id, slot_key, recipient_email, sent_at)
                    VALUES (?, ?, ?, ?, ?)`,
              args: [
                ws,
                String(row.id),
                slotKey,
                recipient.email.toLowerCase(),
                new Date(nowMs).toISOString(),
              ],
            });
            sentCount++;
          }
        } catch {
          // Skip transient mail failure so other recipients/slots continue
        }
      }
    }
  }

  return { ok: true, skipped: false, sentCount };
}

export function createApp({
  db = createTursoClient(),
  apiKey = process.env.MERIDIAN_API_KEY ?? '',
  allowedOrigins = process.env.ALLOWED_ORIGINS ?? '*',
  apiRateLimitMax = Number(process.env.API_RATE_LIMIT_MAX ?? 120),
  authRateLimitMax = Number(process.env.AUTH_RATE_LIMIT_MAX ?? 15),
  sendEmailFn = null,
  emailEnv = process.env,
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

  let lastEmailSweepAt = 0;

  app.get('/health', async (_req, res) => {
    try {
      await db.execute('SELECT 1 AS alive');
      const nowMs = Date.now();
      if (nowMs - lastEmailSweepAt >= 30_000) {
        lastEmailSweepAt = nowMs;
        runDueEmailReminders(db, { nowMs, sendEmailFn, env: emailEnv }).catch(
          () => {},
        );
      }
      res.json({
        ok: true,
        service: 'meridian-reminder-backend',
        database: 'turso-libsql',
        connected: true,
        emailConfigured: Boolean(sendEmailFn) || isEmailConfigured(emailEnv),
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
        emailConfigured: Boolean(sendEmailFn) || isEmailConfigured(emailEnv),
        database: 'turso-libsql',
      });
    } catch (err) {
      res.status(503).json({ ok: false, error: String(err?.message ?? err) });
    }
  });

  // Scheduled cron trigger for dispatching due reminder emails
  app.all('/api/cron/check-reminders', async (_req, res) => {
    try {
      const summary = await runDueEmailReminders(db, {
        sendEmailFn,
        env: emailEnv,
      });
      res.json({
        ...summary,
        checkedAt: new Date().toISOString(),
      });
    } catch (err) {
      res.status(500).json({ ok: false, error: String(err?.message ?? err) });
    }
  });

  // Admin/testing endpoint to verify email delivery configuration
  app.post('/api/email/test', requireApiKey, async (req, res) => {
    try {
      const to = String(req.body?.to ?? '').trim();
      if (!isValidEmailAddress(to)) {
        return res.status(400).json({ ok: false, error: 'Enter a valid email address.' });
      }
      const mail = buildReminderEmailContent({
        recipientName: String(req.body?.name ?? 'Admin'),
        reminder: {
          title: 'Test Email Reminder — Meridian Constructions',
          category: 'Site Reminder',
          dueDateTime: new Date().toISOString(),
          location: 'Meridian Workspace',
        },
        slot: {
          label: 'Email Verification Alert',
          fireAt: new Date().toISOString(),
        },
      });
      const sender = sendEmailFn ?? ((msg) => sendMailViaEnv(msg, emailEnv));
      const delivery = await sender({ to, ...mail });
      if (!delivery?.ok) {
        return res.status(400).json({ ok: false, error: delivery?.error ?? 'Email send failed.' });
      }
      return res.json({ ok: true, messageId: delivery.messageId });
    } catch (err) {
      return res.status(500).json({ ok: false, error: String(err?.message ?? err) });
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
      const meta = await getWorkspaceMeta(db, workspaceId);
      res.json({
        ok: true,
        workspaceId,
        database: 'turso-libsql',
        hashAlgorithm: 'pbkdf2_sha256',
        activeReminders: Number(remindersCountRes.rows[0]?.cnt ?? 0),
        profiles: Number(profilesCountRes.rows[0]?.cnt ?? 0),
        epochId: meta?.epochId ?? '',
        terminatedAt: meta?.terminatedAt ?? null,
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
      const identifier = String(req.body?.identifier ?? '').trim();
      const identifierLower = identifier.toLowerCase();
      const secret = String(req.body?.secret ?? '');
      const usePin = req.body?.usePin !== false;

      if (!identifier || !secret) {
        return res.status(400).json({
          ok: false,
          error: 'Enter valid Login ID and Password/PIN.',
        });
      }

      const limitKey = `${workspaceId}:${identifierLower}`;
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
                AND (LOWER(username) = ? OR LOWER(contact) = ?)`,
        args: [workspaceId, identifierLower, identifierLower],
      });

      const row = profileRes.rows.find((candidate) => {
        const p = safeJsonParse(candidate?.payload);
        return (
          String(candidate?.username ?? '').trim() === identifier ||
          String(candidate?.contact ?? '').trim() === identifier ||
          (p?.phone && String(p.phone).trim() === identifier)
        );
      }) ?? null;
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
      const clientEpochId = String(req.body?.epochId ?? '').trim();
      const incoming = Array.isArray(req.body?.items) ? req.body.items : [];
      const meta = await getWorkspaceMeta(db, workspaceId);

      // Reject pushing stale cached items from a device that hasn't acknowledged workspace termination
      if (meta && meta.terminatedAt && clientEpochId !== meta.epochId) {
        const freshRes = await db.execute({
          sql: 'SELECT payload FROM meridian_reminders WHERE workspace_id = ?',
          args: [workspaceId],
        });
        const items = freshRes.rows
          .map((row) => safeJsonParse(row.payload))
          .filter(Boolean);
        return res.json({
          ok: true,
          workspaceId,
          workspaceTerminated: true,
          epochId: meta.epochId,
          terminatedAt: meta.terminatedAt,
          pushedCount: 0,
          totalCount: items.length,
          items,
        });
      }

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
        workspaceTerminated: false,
        epochId: meta?.epochId ?? '',
        terminatedAt: meta?.terminatedAt ?? null,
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
      const meta = await getWorkspaceMeta(db, workspaceId);
      res.json({
        ok: true,
        workspaceId,
        workspaceTerminated: false,
        epochId: meta?.epochId ?? '',
        terminatedAt: meta?.terminatedAt ?? null,
        profiles,
      });
    } catch (err) {
      res.status(500).json({ ok: false, error: String(err?.message ?? err) });
    }
  });

  app.post('/api/profiles/sync', requireApiKey, async (req, res) => {
    try {
      const workspaceId = cleanWorkspaceId(req.body?.workspaceId);
      const clientEpochId = String(req.body?.epochId ?? '').trim();
      const incoming = Array.isArray(req.body?.profiles) ? req.body.profiles : [];
      const deletedIds = Array.isArray(req.body?.deletedIds)
        ? req.body.deletedIds.map((id) => String(id).trim()).filter(Boolean)
        : [];
      const nowIso = new Date().toISOString();
      const meta = await getWorkspaceMeta(db, workspaceId);

      // Reject pushing stale cached profiles from a device that hasn't acknowledged workspace termination
      if (meta && meta.terminatedAt && clientEpochId !== meta.epochId) {
        const freshRes = await db.execute({
          sql: `SELECT payload FROM meridian_profiles
                WHERE workspace_id = ? AND deleted_at IS NULL`,
          args: [workspaceId],
        });
        const profiles = freshRes.rows
          .map((row) => safeJsonParse(row.payload))
          .filter(Boolean);
        return res.json({
          ok: true,
          workspaceId,
          workspaceTerminated: true,
          epochId: meta.epochId,
          terminatedAt: meta.terminatedAt,
          profiles,
        });
      }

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

        const existingRes = await db.execute({
          sql: 'SELECT updated_at, deleted_at FROM meridian_profiles WHERE workspace_id = ? AND id = ?',
          args: [workspaceId, id],
        });
        if (existingRes.rows.length > 0 && existingRes.rows[0].deleted_at) {
          continue;
        }
        const incomingUpdatedAt = String(rawProfile.updatedAt ?? rawProfile.createdAt ?? '');
        const incomingMs = parseIsoTimestampMs(incomingUpdatedAt);
        const currentMs = existingRes.rows.length > 0
          ? parseIsoTimestampMs(existingRes.rows[0].updated_at)
          : 0;
        if (existingRes.rows.length > 0 && currentMs > 0 && incomingMs > 0 && incomingMs < currentMs) {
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
        const effectiveUpdatedAt = incomingMs > 0 ? incomingUpdatedAt : nowIso;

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
            effectiveUpdatedAt,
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

      res.json({
        ok: true,
        workspaceId,
        workspaceTerminated: false,
        epochId: meta?.epochId ?? '',
        terminatedAt: meta?.terminatedAt ?? null,
        profiles,
      });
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

  // Admin-only full workspace termination (requires Admin password, not PIN)
  app.post('/api/workspace/terminate', requireApiKey, strictAuthLimiter, async (req, res) => {
    try {
      const workspaceId = cleanWorkspaceId(req.body?.workspaceId);
      const adminPassword = String(req.body?.adminPassword ?? '');

      if (!adminPassword) {
        return res.status(400).json({
          ok: false,
          error: 'Admin password is required to terminate the database.',
        });
      }

      const adminRes = await db.execute({
        sql: `SELECT id, password_hash, password_salt, payload
              FROM meridian_profiles
              WHERE workspace_id = ? AND deleted_at IS NULL AND role = 'admin'`,
        args: [workspaceId],
      });

      if (adminRes.rows.length > 0) {
        let verifiedAdmin = false;
        for (const row of adminRes.rows) {
          const payload = safeJsonParse(row.payload);
          const hashToCheck = String(row.password_hash || payload?.passwordHash || '');
          const saltToUse = String(row.password_salt || payload?.passwordSalt || '');
          if (verifyPasscodeHash(adminPassword, saltToUse, hashToCheck)) {
            verifiedAdmin = true;
            break;
          }
        }
        if (!verifiedAdmin) {
          return res.status(403).json({
            ok: false,
            error: 'Invalid Admin password. Database termination denied.',
          });
        }
      }

      await db.execute({
        sql: 'DELETE FROM meridian_reminders WHERE workspace_id = ?',
        args: [workspaceId],
      });
      await db.execute({
        sql: 'DELETE FROM meridian_profiles WHERE workspace_id = ?',
        args: [workspaceId],
      });
      await db.execute({
        sql: 'DELETE FROM meridian_login_limits WHERE identifier_key LIKE ?',
        args: [`${workspaceId}:%`],
      });
      await db.execute({
        sql: 'DELETE FROM meridian_security_logs WHERE workspace_id = ?',
        args: [workspaceId],
      });
      await db.execute({
        sql: 'DELETE FROM meridian_sent_emails WHERE workspace_id = ?',
        args: [workspaceId],
      });

      const epochId = crypto.randomUUID();
      const terminatedAt = new Date().toISOString();
      await db.execute({
        sql: `INSERT INTO meridian_workspace_meta (workspace_id, epoch_id, terminated_at, updated_at)
              VALUES (?, ?, ?, ?)
              ON CONFLICT (workspace_id) DO UPDATE SET
                epoch_id = excluded.epoch_id,
                terminated_at = excluded.terminated_at,
                updated_at = excluded.updated_at`,
        args: [workspaceId, epochId, terminatedAt, terminatedAt],
      });

      return res.json({
        ok: true,
        workspaceId,
        terminated: true,
        epochId,
        terminatedAt,
      });
    } catch (err) {
      return res.status(500).json({ ok: false, error: String(err?.message ?? err) });
    }
  });

  // Public Legal, Privacy Policy & Terms and Conditions endpoint
  app.get(['/privacy-policy', '/terms', '/privacy'], (_req, res) => {
    res.setHeader('Content-Type', 'text/html; charset=utf-8');
    res.send(`<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title>Privacy Policy &amp; Terms — Meridian Constructions Reminder App</title>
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
      <p class="eyebrow">Meridian Constructions · Privacy Policy &amp; Terms and Conditions</p>
      <h1>Privacy Policy &amp; Terms — Meridian Constructions Reminder App</h1>
    </header>
    <div class="meta">
      <span class="pill">Effective Date: December 14, 2026</span>
      <span class="pill">Platforms: Android, Windows &amp; Web</span>
      <span class="pill">Data Fiduciary: Meridian Constructions</span>
    </div>
    <main>
      <section>
        <h2>1. Data We Collect</h2>
        <ul>
          <li><strong>Account Profile Data:</strong> Full Name, Username, Email Address or Mobile Number, and Assigned Role (Admin, Manager, or Normal User) used solely for authorized workspace sign-in and permissions.</li>
          <li><strong>Reminder &amp; Task Records:</strong> Reminder Title, Optional Tender ID and Client Name, Location/Site, Category, Scheduled Dates/Times, Alert Intervals, and Custom Sound selection.</li>
          <li><strong>Access Activity Records:</strong> Sign-in timestamps and session lock records kept strictly for account safety and workspace governance.</li>
        </ul>
      </section>
      <section>
        <h2>2. Privacy Protection &amp; Confidential Credentials</h2>
        <ul>
          <li><strong>Confidential Passwords, PINs &amp; Recovery Keys:</strong> User passwords, PIN locks, and recovery keys are kept strictly confidential and are never displayed in plaintext to other users or in public listings.</li>
          <li><strong>Encrypted Storage &amp; Transfer:</strong> All workspace records are stored securely and transferred over encrypted connections.</li>
          <li><strong>Zero Advertising or Third-Party Tracking:</strong> We do not collect advertising IDs, tracking cookies, or background GPS location, and we never sell or rent your data to third parties.</li>
        </ul>
      </section>
      <section>
        <h2>3. Device Permissions &amp; Purpose</h2>
        <ul>
          <li><strong>Notifications &amp; Alarms:</strong> Used strictly to deliver your scheduled deadline reminders and offline pop-up alerts on time.</li>
          <li><strong>Network Access:</strong> Used strictly to synchronize your workspace reminders and team profiles across devices.</li>
          <li><strong>Optional File Access:</strong> Used only when you choose a custom audio tune file from your device.</li>
        </ul>
      </section>
      <section>
        <h2>4. Data Retention &amp; User Rights</h2>
        <ul>
          <li><strong>Lifecycle &amp; Erasure:</strong> Completed standard reminders clear automatically after their due date, while recurring tax and license reminders roll forward annually. Admins and authorized users may delete individual reminders, remove employee profiles, or terminate the complete workspace database anytime.</li>
          <li><strong>Regulatory Alignment:</strong> Operated in compliance with applicable data protection regulations including India's Digital Personal Data Protection Act, 2023 (DPDP Act).</li>
        </ul>
      </section>
      <section>
        <h2>5. Terms &amp; Conditions of Use</h2>
        <ul>
          <li><strong>Authorized Use:</strong> This software is provided for corporate, civil consultancy, and reminder management by Meridian Constructions and its authorized personnel.</li>
          <li><strong>Account Security Responsibility:</strong> Users are responsible for keeping their password, PIN, and recovery credentials confidential and enabling device notification permissions for timely alerts.</li>
          <li><strong>Administrator Governance &amp; Termination:</strong> Workspace Admins hold authority to manage team access, issue temporary credential resets, and perform complete database termination upon password confirmation.</li>
        </ul>
      </section>
    </main>
    <footer>
      Data Fiduciary: <strong>Meridian Constructions</strong> &middot; Legal &amp; Compliance Portal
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
          `Meridian Constructions Reminder Backend listening on port ${port} (Turso/libSQL + PBKDF2 + Rate Limiting + Email Scheduler)`,
        );
      });
      runDueEmailReminders(db).catch(() => {});
      setInterval(() => {
        runDueEmailReminders(db).catch(() => {});
      }, 60_000).unref();
    })
    .catch((err) => {
      console.error('Failed to initialize Turso database schema:', err);
      process.exit(1);
    });
}
