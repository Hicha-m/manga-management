-- Six-digit proofs use a protected verifier; legacy 256-bit proofs are invalidated.
ALTER TABLE account_email_token ADD COLUMN protected_code_hash text;
ALTER TABLE account_email_token ADD COLUMN failed_attempts integer NOT NULL DEFAULT 0 CHECK(failed_attempts BETWEEN 0 AND 5);
UPDATE account_email_token SET consumed_at=COALESCE(consumed_at,now());
CREATE TABLE account_email_outbox (
    id uuid PRIMARY KEY,
    user_id uuid NOT NULL REFERENCES app_user(id),
    delivery_mode varchar(20) NOT NULL CHECK(delivery_mode IN ('Smtp','Resend')),
    protected_payload text NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    expires_at timestamptz NOT NULL,
    next_attempt_at timestamptz NOT NULL DEFAULT now(),
    attempts integer NOT NULL DEFAULT 0 CHECK(attempts BETWEEN 0 AND 10),
    completed_at timestamptz,
    outcome varchar(20) CHECK(outcome IN ('SENT','EXPIRED','INVALIDATED','FAILED'))
);
CREATE INDEX account_email_outbox_pending ON account_email_outbox(next_attempt_at) WHERE completed_at IS NULL;
CREATE INDEX account_email_outbox_retention ON account_email_outbox(created_at);
