-- Mishkat backend schema, migration 001.
-- Timestamps are timestamptz; the app exchanges ISO-8601 strings.

CREATE TABLE admins (
  id              uuid PRIMARY KEY,
  username        text NOT NULL,
  password_hash   text NOT NULL,
  permissions     text[] NOT NULL DEFAULT '{}',
  disabled        boolean NOT NULL DEFAULT false,
  failed_attempts integer NOT NULL DEFAULT 0,
  locked_until    timestamptz,
  created_at      timestamptz NOT NULL
);
CREATE UNIQUE INDEX admins_username_key ON admins (username);

CREATE TABLE sessions (
  id                 uuid PRIMARY KEY,
  admin_id           uuid NOT NULL REFERENCES admins(id) ON DELETE CASCADE,
  access_hash        text NOT NULL,
  access_expires_at  timestamptz NOT NULL,
  refresh_hash       text NOT NULL,
  prev_refresh_hash  text,
  refresh_expires_at timestamptz NOT NULL,
  created_at         timestamptz NOT NULL,
  revoked_at         timestamptz,
  user_agent         text NOT NULL DEFAULT ''
);
CREATE UNIQUE INDEX sessions_access_hash_key ON sessions (access_hash);
CREATE INDEX sessions_refresh_hash_idx ON sessions (refresh_hash);
CREATE INDEX sessions_prev_refresh_hash_idx ON sessions (prev_refresh_hash) WHERE prev_refresh_hash IS NOT NULL;
CREATE INDEX sessions_admin_idx ON sessions (admin_id);

-- Append-only: rows are never updated or deleted by the application.
CREATE TABLE config_versions (
  version              integer PRIMARY KEY,
  document             jsonb NOT NULL,
  created_by           uuid,
  created_by_username  text,
  note                 text NOT NULL DEFAULT '',
  rolled_back_from     integer,
  created_at           timestamptz NOT NULL
);

CREATE TABLE announcements (
  id              uuid PRIMARY KEY,
  kind            text NOT NULL CHECK (kind IN ('message','ad')),
  type            text NOT NULL CHECK (type IN ('info','success','warning','urgent')),
  title           text NOT NULL,
  body            text NOT NULL DEFAULT '',
  image_url       text NOT NULL DEFAULT '',
  link_url        text NOT NULL DEFAULT '',
  platforms       text[] NOT NULL DEFAULT '{}',
  min_app_version text NOT NULL DEFAULT '',
  max_app_version text NOT NULL DEFAULT '',
  publish_at      timestamptz NOT NULL,
  expires_at      timestamptz,
  active          boolean NOT NULL DEFAULT true,
  created_by      uuid,
  created_at      timestamptz NOT NULL,
  updated_at      timestamptz NOT NULL
);

CREATE TABLE audit_log (
  id              uuid PRIMARY KEY,
  admin_id        uuid,
  admin_username  text,
  action          text NOT NULL,
  entity          text NOT NULL,
  entity_id       text NOT NULL,
  details         jsonb NOT NULL DEFAULT '{}',
  at              timestamptz NOT NULL
);
CREATE INDEX audit_log_at_idx ON audit_log (at DESC);
