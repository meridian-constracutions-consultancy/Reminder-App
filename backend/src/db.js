import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { createClient } from '@libsql/client';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);

/**
 * Loads key=value pairs from local `.env` files (`backend/.env` and repo `.env`)
 * into `process.env` without overriding environment variables set by Render.
 */
export function loadLocalEnvFile(customEnvPath) {
  const candidates = customEnvPath
    ? [customEnvPath]
    : [
        path.resolve(__dirname, '..', '.env'),
        path.resolve(__dirname, '..', '..', '.env'),
      ];

  for (const filePath of candidates) {
    if (!fs.existsSync(filePath)) continue;
    const raw = fs.readFileSync(filePath, 'utf8');
    for (const line of raw.split(/\r?\n/)) {
      const trimmed = line.trim();
      if (!trimmed || trimmed.startsWith('#')) continue;
      const eqIdx = trimmed.indexOf('=');
      if (eqIdx <= 0) continue;
      const key = trimmed.slice(0, eqIdx).trim();
      let value = trimmed.slice(eqIdx + 1).trim();
      if (
        (value.startsWith('"') && value.endsWith('"')) ||
        (value.startsWith("'") && value.endsWith("'"))
      ) {
        value = value.slice(1, -1);
      }
      if (!(key in process.env) || process.env[key] === '') {
        process.env[key] = value;
      }
    }
  }
}

/**
 * Creates a Turso / libSQL database client from environment variables.
 * Falls back to a local SQLite file when TURSO_DATABASE_URL is not set
 * so local development and automated tests run cleanly offline.
 */
export function createTursoClient(options = {}) {
  loadLocalEnvFile();
  const rawUrl = (options.url ?? process.env.TURSO_DATABASE_URL ?? '').trim();
  const authToken = (options.authToken ?? process.env.TURSO_AUTH_TOKEN ?? '').trim();

  const url = rawUrl.length > 0 ? rawUrl : 'file:./meridian-local.db';
  const config = { url };

  if (authToken.length > 0 && !url.startsWith('file:') && url !== ':memory:') {
    config.authToken = authToken;
  }

  return createClient(config);
}

/**
 * Ensures required Meridian Constructions tables and security columns exist in Turso.
 */
export async function ensureSchema(db) {
  await db.executeMultiple(`
    CREATE TABLE IF NOT EXISTS meridian_reminders (
      id TEXT NOT NULL,
      workspace_id TEXT NOT NULL,
      payload TEXT NOT NULL,
      updated_at TEXT NOT NULL,
      deleted_at TEXT,
      PRIMARY KEY (workspace_id, id)
    );

    CREATE INDEX IF NOT EXISTS idx_meridian_reminders_workspace_updated
      ON meridian_reminders (workspace_id, updated_at DESC);

    CREATE TABLE IF NOT EXISTS meridian_profiles (
      id TEXT NOT NULL,
      workspace_id TEXT NOT NULL,
      username TEXT NOT NULL,
      contact TEXT NOT NULL,
      role TEXT NOT NULL,
      is_active INTEGER NOT NULL DEFAULT 1,
      password_hash TEXT NOT NULL DEFAULT '',
      password_salt TEXT NOT NULL DEFAULT '',
      pin_hash TEXT NOT NULL DEFAULT '',
      pin_salt TEXT NOT NULL DEFAULT '',
      hash_algorithm TEXT NOT NULL DEFAULT 'pbkdf2_sha256',
      payload TEXT NOT NULL,
      updated_at TEXT NOT NULL,
      deleted_at TEXT,
      PRIMARY KEY (workspace_id, id)
    );

    CREATE INDEX IF NOT EXISTS idx_meridian_profiles_workspace
      ON meridian_profiles (workspace_id, role, is_active);

    CREATE TABLE IF NOT EXISTS meridian_login_limits (
      identifier_key TEXT PRIMARY KEY,
      failed_attempts INTEGER NOT NULL DEFAULT 0,
      lockout_count INTEGER NOT NULL DEFAULT 0,
      lockout_until TEXT,
      last_attempt_at TEXT NOT NULL
    );

    CREATE TABLE IF NOT EXISTS meridian_security_logs (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      workspace_id TEXT NOT NULL,
      event_type TEXT NOT NULL,
      actor TEXT NOT NULL,
      detail TEXT NOT NULL,
      created_at TEXT NOT NULL
    );

    CREATE INDEX IF NOT EXISTS idx_meridian_security_logs_workspace
      ON meridian_security_logs (workspace_id, id DESC);

    CREATE TABLE IF NOT EXISTS meridian_workspace_meta (
      workspace_id TEXT PRIMARY KEY,
      epoch_id TEXT NOT NULL,
      terminated_at TEXT,
      updated_at TEXT NOT NULL
    );

    CREATE TABLE IF NOT EXISTS meridian_sent_emails (
      workspace_id TEXT NOT NULL,
      reminder_id TEXT NOT NULL,
      slot_key TEXT NOT NULL,
      recipient_email TEXT NOT NULL,
      sent_at TEXT NOT NULL,
      PRIMARY KEY (workspace_id, reminder_id, slot_key, recipient_email)
    );
  `);

  // Safe idempotent migration for pre-existing meridian_profiles tables
  const profileMigrations = [
    "ALTER TABLE meridian_profiles ADD COLUMN password_hash TEXT NOT NULL DEFAULT ''",
    "ALTER TABLE meridian_profiles ADD COLUMN password_salt TEXT NOT NULL DEFAULT ''",
    "ALTER TABLE meridian_profiles ADD COLUMN pin_hash TEXT NOT NULL DEFAULT ''",
    "ALTER TABLE meridian_profiles ADD COLUMN pin_salt TEXT NOT NULL DEFAULT ''",
    "ALTER TABLE meridian_profiles ADD COLUMN hash_algorithm TEXT NOT NULL DEFAULT 'pbkdf2_sha256'",
  ];
  for (const sql of profileMigrations) {
    try {
      await db.execute(sql);
    } catch {
      // Column already exists
    }
  }
}
