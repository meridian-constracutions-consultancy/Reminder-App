import { createClient } from '@libsql/client';

/**
 * Creates a Turso / libSQL database client from environment variables.
 * Falls back to a local SQLite file when TURSO_DATABASE_URL is not set
 * so local development and automated tests run cleanly offline.
 */
export function createTursoClient(options = {}) {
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
 * Ensures required Meridian Constructions tables and indexes exist in Turso.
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
      payload TEXT NOT NULL,
      updated_at TEXT NOT NULL,
      deleted_at TEXT,
      PRIMARY KEY (workspace_id, id)
    );

    CREATE INDEX IF NOT EXISTS idx_meridian_profiles_workspace
      ON meridian_profiles (workspace_id, role, is_active);
  `);
}
