-- Create "sessions" table
CREATE TABLE "sessions" (
  "token_hash" character(64) NOT NULL,
  "user_id" integer NOT NULL,
  "wca_access_token" text NOT NULL,
  "wca_refresh_token" text NOT NULL,
  "wca_expires_at" timestamptz NOT NULL,
  "expires_at" timestamptz NOT NULL,
  "created_at" timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY ("token_hash"),
  CONSTRAINT "sessions_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users" ("user_id") ON UPDATE NO ACTION ON DELETE CASCADE
);
-- Create index "idx_sessions_user_id" to table: "sessions"
CREATE INDEX "idx_sessions_user_id" ON "sessions" ("user_id");
