-- Isolated Telegram database. Never use the production Android database.
CREATE TABLE IF NOT EXISTS players (
  telegram_id TEXT PRIMARY KEY,
  display_name TEXT NOT NULL,
  ranking_opt_in INTEGER NOT NULL DEFAULT 0 CHECK(ranking_opt_in IN (0,1))
);
CREATE TABLE IF NOT EXISTS saves (
  telegram_id TEXT PRIMARY KEY REFERENCES players(telegram_id),
  revision INTEGER NOT NULL CHECK(revision > 0),
  payload TEXT NOT NULL,
  updated_at INTEGER NOT NULL
);
-- Android files are staged, not applied automatically. Never trust them as scores.
CREATE TABLE IF NOT EXISTS imports (
  telegram_id TEXT PRIMARY KEY REFERENCES players(telegram_id),
  payload TEXT NOT NULL,
  received_at INTEGER NOT NULL
);
-- Only a future server-authoritative gameplay service may write this table.
CREATE TABLE IF NOT EXISTS verified_scores (
  telegram_id TEXT PRIMARY KEY REFERENCES players(telegram_id),
  xp INTEGER NOT NULL DEFAULT 0 CHECK(xp >= 0),
  catch_count INTEGER NOT NULL DEFAULT 0 CHECK(catch_count >= 0),
  catch_grams INTEGER NOT NULL DEFAULT 0 CHECK(catch_grams >= 0),
  trophy_grams INTEGER NOT NULL DEFAULT 0 CHECK(trophy_grams >= 0)
);
CREATE INDEX IF NOT EXISTS rank_xp ON verified_scores(xp DESC,telegram_id);
CREATE INDEX IF NOT EXISTS rank_count ON verified_scores(catch_count DESC,telegram_id);
CREATE INDEX IF NOT EXISTS rank_weight ON verified_scores(catch_grams DESC,telegram_id);
CREATE INDEX IF NOT EXISTS rank_trophy ON verified_scores(trophy_grams DESC,telegram_id);
