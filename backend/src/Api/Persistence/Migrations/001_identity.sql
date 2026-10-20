CREATE TABLE app_user (
    id uuid PRIMARY KEY,
    email varchar(254) NOT NULL,
    normalized_email varchar(254) NOT NULL UNIQUE,
    password_hash text,
    email_verified boolean NOT NULL DEFAULT false,
    google_subject varchar(255) UNIQUE,
    failed_attempts integer NOT NULL DEFAULT 0 CHECK (failed_attempts >= 0),
    locked_until timestamptz,
    created_at timestamptz NOT NULL DEFAULT now(),
    CHECK (password_hash IS NOT NULL OR google_subject IS NOT NULL)
);
CREATE TABLE device (
    user_id uuid NOT NULL REFERENCES app_user(id),
    id uuid NOT NULL,
    name varchar(100) NOT NULL,
    platform varchar(10) NOT NULL CHECK (platform IN ('WINDOWS', 'ANDROID')),
    created_at timestamptz NOT NULL DEFAULT now(),
    revoked_at timestamptz,
    PRIMARY KEY (user_id, id)
);
CREATE TABLE auth_session (
    id uuid PRIMARY KEY,
    user_id uuid NOT NULL,
    device_id uuid NOT NULL,
    access_hash char(64) NOT NULL UNIQUE,
    access_expires_at timestamptz NOT NULL,
    refresh_expires_at timestamptz NOT NULL,
    absolute_expires_at timestamptz NOT NULL,
    revoked_at timestamptz,
    FOREIGN KEY (user_id, device_id) REFERENCES device(user_id, id)
);
CREATE INDEX auth_session_device ON auth_session(user_id, device_id);
CREATE TABLE auth_refresh_token (
    token_hash char(64) PRIMARY KEY,
    session_id uuid NOT NULL REFERENCES auth_session(id),
    consumed_at timestamptz
);
CREATE INDEX auth_refresh_session ON auth_refresh_token(session_id);
CREATE TABLE google_challenge (
    id uuid PRIMARY KEY,
    nonce_hash char(64) NOT NULL,
    expires_at timestamptz NOT NULL
);
-- Reserved for the commit-ordered per-user synchronization feed; no sync writes yet.
CREATE TABLE user_sync_state (
    user_id uuid PRIMARY KEY REFERENCES app_user(id),
    next_revision bigint NOT NULL DEFAULT 1 CHECK (next_revision > 0),
    minimum_available_revision bigint NOT NULL DEFAULT 0 CHECK (minimum_available_revision >= 0)
);
