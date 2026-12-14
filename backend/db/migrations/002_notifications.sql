CREATE TABLE devices (
  id          uuid PRIMARY KEY,
  platform    text NOT NULL CHECK (platform IN ('android','ios')),
  token       text NOT NULL UNIQUE,
  app_version text NOT NULL DEFAULT '',
  locale      text NOT NULL DEFAULT '',
  created_at  timestamptz NOT NULL,
  updated_at  timestamptz NOT NULL
);

CREATE TABLE notifications (
  id          uuid PRIMARY KEY,
  title       text NOT NULL,
  body        text NOT NULL DEFAULT '',
  link_url    text NOT NULL DEFAULT '',
  platforms   text[] NOT NULL DEFAULT '{}',
  status      text NOT NULL CHECK (status IN ('draft','sent')),
  sent        integer NOT NULL DEFAULT 0,
  failed      integer NOT NULL DEFAULT 0,
  provider    text NOT NULL DEFAULT '',
  created_by  uuid,
  created_at  timestamptz NOT NULL,
  sent_at     timestamptz
);
