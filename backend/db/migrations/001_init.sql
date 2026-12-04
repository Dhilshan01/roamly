-- Roamly initial schema
-- Every syncable table carries the same sync columns:
--   id          UUID generated on the PHONE, so records created offline already have their final id
--   updated_at  used by GET /sync/changes to find what changed since the last sync
--   deleted_at  soft delete, so deletions can be synced to other devices
--   version     optimistic locking: an update must send the version it last saw, otherwise 409 Conflict
-- user_id is stored on every table (not just trips) so ownership checks and sync queries stay simple.

CREATE EXTENSION IF NOT EXISTS pgcrypto;

CREATE TABLE users (
  id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name          TEXT NOT NULL,
  email         TEXT NOT NULL UNIQUE,
  password_hash TEXT NOT NULL,
  created_at    TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE trips (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id     UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  title       TEXT NOT NULL,
  destination TEXT NOT NULL,
  start_date  DATE NOT NULL,
  end_date    DATE NOT NULL,
  budget      NUMERIC(12,2) NOT NULL DEFAULT 0 CHECK (budget >= 0),
  currency    CHAR(3) NOT NULL DEFAULT 'LKR',
  cover_image TEXT,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
  deleted_at  TIMESTAMPTZ,
  version     INTEGER NOT NULL DEFAULT 1,
  CONSTRAINT trips_dates_valid CHECK (end_date >= start_date)
);

CREATE TABLE stops (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id     UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  trip_id     UUID NOT NULL REFERENCES trips(id) ON DELETE CASCADE,
  day_no      INTEGER NOT NULL CHECK (day_no >= 1),
  title       TEXT NOT NULL,
  location    TEXT,
  lat         DOUBLE PRECISION,
  lng         DOUBLE PRECISION,
  start_time  TEXT,                         -- "HH:mm", kept as text to avoid timezone conversion
  notes       TEXT,
  order_index INTEGER NOT NULL DEFAULT 0,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
  deleted_at  TIMESTAMPTZ,
  version     INTEGER NOT NULL DEFAULT 1
);

CREATE TABLE expenses (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id     UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  trip_id     UUID NOT NULL REFERENCES trips(id) ON DELETE CASCADE,
  stop_id     UUID REFERENCES stops(id) ON DELETE SET NULL,
  amount      NUMERIC(12,2) NOT NULL CHECK (amount > 0),
  currency    CHAR(3) NOT NULL DEFAULT 'LKR',
  category    TEXT NOT NULL,
  paid_on     DATE NOT NULL,
  note        TEXT,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
  deleted_at  TIMESTAMPTZ,
  version     INTEGER NOT NULL DEFAULT 1
);

CREATE TABLE journal_entries (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id     UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  trip_id     UUID NOT NULL REFERENCES trips(id) ON DELETE CASCADE,
  stop_id     UUID REFERENCES stops(id) ON DELETE SET NULL,
  text        TEXT NOT NULL,
  mood        TEXT,
  photo_url   TEXT,
  lat         DOUBLE PRECISION,
  lng         DOUBLE PRECISION,
  entry_date  TIMESTAMPTZ NOT NULL DEFAULT now(),
  created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
  deleted_at  TIMESTAMPTZ,
  version     INTEGER NOT NULL DEFAULT 1
);

CREATE TABLE packing_items (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id     UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  trip_id     UUID NOT NULL REFERENCES trips(id) ON DELETE CASCADE,
  name        TEXT NOT NULL,
  category    TEXT NOT NULL DEFAULT 'other',
  is_packed   BOOLEAN NOT NULL DEFAULT false,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
  deleted_at  TIMESTAMPTZ,
  version     INTEGER NOT NULL DEFAULT 1
);

-- Indexes for the two hot paths: "list children of a trip" and "what changed since X"
CREATE INDEX trips_user_updated_idx    ON trips (user_id, updated_at);
CREATE INDEX stops_trip_idx            ON stops (trip_id) WHERE deleted_at IS NULL;
CREATE INDEX stops_user_updated_idx    ON stops (user_id, updated_at);
CREATE INDEX expenses_trip_idx         ON expenses (trip_id) WHERE deleted_at IS NULL;
CREATE INDEX expenses_user_updated_idx ON expenses (user_id, updated_at);
CREATE INDEX journal_trip_idx          ON journal_entries (trip_id) WHERE deleted_at IS NULL;
CREATE INDEX journal_user_updated_idx  ON journal_entries (user_id, updated_at);
CREATE INDEX packing_trip_idx          ON packing_items (trip_id) WHERE deleted_at IS NULL;
CREATE INDEX packing_user_updated_idx  ON packing_items (user_id, updated_at);
