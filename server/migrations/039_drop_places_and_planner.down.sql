-- Restores the schema only. Data deleted by the up migration is not recovered.

ALTER TABLE edit_suggestions DROP CONSTRAINT edit_suggestions_target_action_ck;
ALTER TABLE edit_suggestions ADD CONSTRAINT edit_suggestions_target_action_ck CHECK (
    (action = 'create' AND target_id IS NULL) OR
    (action IN ('edit', 'delete') AND target_id IS NOT NULL)
);

ALTER TABLE edit_suggestions ADD CONSTRAINT edit_suggestions_delete_reason_ck CHECK (
    action <> 'delete' OR (reason IS NOT NULL AND length(reason) > 0)
);

ALTER TABLE edit_suggestions DROP CONSTRAINT edit_suggestions_action_check;
ALTER TABLE edit_suggestions ADD CONSTRAINT edit_suggestions_action_check
    CHECK (action IN ('edit', 'create', 'delete'));

ALTER TABLE edit_suggestions DROP CONSTRAINT edit_suggestions_target_type_check;
ALTER TABLE edit_suggestions ADD CONSTRAINT edit_suggestions_target_type_check
    CHECK (target_type IN ('event', 'venue', 'place'));

CREATE TABLE shared_plans (
    token      UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    plan       JSONB NOT NULL,
    created_by UUID REFERENCES users(id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX idx_shared_plans_created_at ON shared_plans (created_at);

CREATE TABLE daily_plans (
    user_id      UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    week_of      DATE NOT NULL,
    plan         JSONB NOT NULL,
    generated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (user_id, week_of)
);
CREATE INDEX idx_daily_plans_user_latest ON daily_plans (user_id, week_of DESC);

CREATE TABLE places (
    id           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name         TEXT NOT NULL,
    is_food      BOOLEAN NOT NULL DEFAULT FALSE,
    is_drink     BOOLEAN NOT NULL DEFAULT FALSE,
    cuisine      TEXT,
    bar_type     TEXT CHECK (bar_type IS NULL OR bar_type IN ('brewery', 'bar')),
    address      TEXT,
    city         TEXT,
    state        TEXT,
    zip          TEXT,
    latitude     DOUBLE PRECISION NOT NULL,
    longitude    DOUBLE PRECISION NOT NULL,
    phone        TEXT,
    website      TEXT,
    hours        TEXT,
    description  TEXT,
    review       TEXT,
    image_url    TEXT,
    tags         TEXT[],
    price_level  INTEGER CHECK (price_level BETWEEN 1 AND 4),
    created_at   TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at   TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT places_at_least_one_kind CHECK (is_food OR is_drink),
    CONSTRAINT places_food_has_cuisine CHECK (NOT is_food OR cuisine IS NOT NULL),
    CONSTRAINT places_drink_has_type CHECK (NOT is_drink OR bar_type IS NOT NULL)
);
CREATE INDEX idx_places_location ON places USING gist (
    ST_SetSRID(ST_MakePoint(longitude, latitude), 4326)
);
CREATE INDEX idx_places_is_food ON places (is_food) WHERE is_food;
CREATE INDEX idx_places_is_drink ON places (is_drink) WHERE is_drink;

CREATE TABLE place_checkins (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id         UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    place_id        UUID NOT NULL REFERENCES places(id) ON DELETE CASCADE,
    checkin_date    DATE NOT NULL DEFAULT CURRENT_DATE,
    user_latitude   DOUBLE PRECISION NOT NULL,
    user_longitude  DOUBLE PRECISION NOT NULL,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (user_id, place_id, checkin_date)
);
CREATE INDEX idx_place_checkins_place ON place_checkins (place_id);
CREATE INDEX idx_place_checkins_user ON place_checkins (user_id);
