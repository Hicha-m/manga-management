ALTER TABLE app_user ADD COLUMN credential_version bigint NOT NULL DEFAULT 0;
CREATE TABLE account_email_token (
    token_hash char(64) PRIMARY KEY,
    user_id uuid NOT NULL REFERENCES app_user(id),
    purpose varchar(20) NOT NULL CHECK(purpose IN ('CONFIRM_EMAIL','RESET_PASSWORD')),
    credential_version bigint NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    expires_at timestamptz NOT NULL,
    consumed_at timestamptz
);
CREATE INDEX account_email_user ON account_email_token(user_id,purpose);
CREATE INDEX account_email_expiry ON account_email_token(expires_at);
CREATE TABLE account_email_request (
    email_hash char(64) NOT NULL,
    purpose varchar(20) NOT NULL CHECK(purpose IN ('CONFIRM_EMAIL','RESET_PASSWORD')),
    window_started_at timestamptz NOT NULL DEFAULT now(),
    last_issued_at timestamptz NOT NULL DEFAULT now(),
    issued_count integer NOT NULL DEFAULT 1,
    PRIMARY KEY(email_hash,purpose)
);
CREATE INDEX account_email_request_expiry ON account_email_request(window_started_at);
-- Development-only mailbox. Codes/recipient/content are protected, never stored as plaintext here.
CREATE TABLE local_account_mail (
    id uuid PRIMARY KEY,
    user_id uuid NOT NULL REFERENCES app_user(id),
    protected_payload text NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX local_account_mail_owner ON local_account_mail(user_id,created_at DESC);
CREATE INDEX local_account_mail_expiry ON local_account_mail(created_at);
