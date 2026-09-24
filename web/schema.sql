CREATE TABLE IF NOT EXISTS shared_trips (
  id uuid PRIMARY KEY,
  slug text UNIQUE NOT NULL,
  secret_hash text NOT NULL,
  status text NOT NULL CHECK (status IN ('draft', 'published', 'revoked')),
  payload jsonb NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS shared_photos (
  trip_id uuid NOT NULL REFERENCES shared_trips(id) ON DELETE CASCADE,
  id uuid NOT NULL,
  storage_url text NOT NULL,
  PRIMARY KEY (trip_id, id)
);
