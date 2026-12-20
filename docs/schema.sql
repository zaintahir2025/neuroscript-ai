-- ============================================================================
-- NeuroScript AI: Future persistence planning sketch
--
-- This file is NOT the live M1-M3 database schema and must not be run as a
-- migration. The live mobile schema is defined in
-- lib/data/database/tables.dart and documented in DATA_MODEL.md.
--
-- The statements below retain two ideas from the original project planning:
-- a future retry queue for generation jobs and an optional metadata-only proxy
-- request log. Neither table exists in the current app or proxy. Review the
-- requirements, privacy impact, migration plan, and retention policy before
-- implementing either table. In particular, never store note or transcript
-- content in a request log.
-- ============================================================================

-- Future mobile-app table; not present in the current Drift database.
CREATE TABLE IF NOT EXISTS pending_jobs (
  job_id TEXT NOT NULL PRIMARY KEY,
  note_hash TEXT NOT NULL,
  status TEXT NOT NULL DEFAULT 'pending'
    CHECK(status IN ('pending', 'in_flight', 'completed', 'failed')),
  attempts INTEGER NOT NULL DEFAULT 0,
  next_attempt_at INTEGER NOT NULL,
  created_at INTEGER NOT NULL DEFAULT (strftime('%s', 'now'))
);

CREATE INDEX IF NOT EXISTS idx_pending_jobs_status_attempt
  ON pending_jobs (status, next_attempt_at);

-- Optional future proxy metadata sketch; the current proxy keeps rate-limit
-- timestamps in memory and does not create a persistent request log.
-- Privacy review and an explicit retention policy are required before use.
CREATE TABLE IF NOT EXISTS request_log (
  id TEXT NOT NULL PRIMARY KEY,
  install_hash TEXT NOT NULL,
  endpoint TEXT NOT NULL,
  status_code INTEGER NOT NULL,
  latency_ms INTEGER NOT NULL,
  provider TEXT NOT NULL CHECK(provider IN ('mock', 'gemini', 'fallback')),
  created_at INTEGER NOT NULL DEFAULT (strftime('%s', 'now'))
);

CREATE INDEX IF NOT EXISTS idx_request_log_install_created
  ON request_log (install_hash, created_at);
