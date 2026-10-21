CREATE TABLE sync_device_state (
 user_id uuid NOT NULL, device_id uuid NOT NULL, last_seq bigint NOT NULL DEFAULT 0 CHECK(last_seq>=0),
 PRIMARY KEY(user_id,device_id), FOREIGN KEY(user_id,device_id) REFERENCES device(user_id,id)
);
CREATE TABLE library_entry (
 user_id uuid NOT NULL REFERENCES app_user(id), id uuid NOT NULL,
 projection jsonb NOT NULL, clocks jsonb NOT NULL, revision bigint NOT NULL,
 PRIMARY KEY(user_id,id)
);
CREATE TABLE sync_receipt (
 user_id uuid NOT NULL REFERENCES app_user(id), operation_id uuid NOT NULL,
 device_id uuid NOT NULL, device_seq bigint NOT NULL, payload_hash char(64) NOT NULL,
 result jsonb NOT NULL, PRIMARY KEY(user_id,operation_id),
 UNIQUE(user_id,device_id,device_seq), FOREIGN KEY(user_id,device_id) REFERENCES device(user_id,id)
);
CREATE TABLE user_change (
 user_id uuid NOT NULL REFERENCES app_user(id), revision bigint NOT NULL,
 entity_id uuid NOT NULL, projection jsonb NOT NULL,
 PRIMARY KEY(user_id,revision)
);
CREATE TABLE library_history (
 user_id uuid NOT NULL REFERENCES app_user(id), revision bigint NOT NULL,
 entity_id uuid NOT NULL, operation_id uuid NOT NULL, device_id uuid NOT NULL,
 modified_at timestamptz NOT NULL, status varchar(30) NOT NULL,
 candidate jsonb NOT NULL, before_projection jsonb, after_projection jsonb NOT NULL,
 PRIMARY KEY(user_id,revision)
);
CREATE INDEX history_entry ON library_history(user_id,entity_id,revision DESC);
CREATE TABLE sync_snapshot (
 id uuid PRIMARY KEY, user_id uuid NOT NULL REFERENCES app_user(id),
 revision bigint NOT NULL, expires_at timestamptz NOT NULL DEFAULT now()+interval '1 hour'
);
CREATE INDEX snapshot_expiry ON sync_snapshot(expires_at);
CREATE TABLE sync_snapshot_item (
 snapshot_id uuid NOT NULL REFERENCES sync_snapshot(id) ON DELETE CASCADE,
 entity_id uuid NOT NULL, projection jsonb NOT NULL, PRIMARY KEY(snapshot_id,entity_id)
);
