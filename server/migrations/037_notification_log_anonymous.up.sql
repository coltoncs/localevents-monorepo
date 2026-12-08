-- Let notification_log record digests sent to anonymous subscribers
-- (email_digest_subscribers), not just account holders, so admin digest stats
-- count every send and failed anonymous sends are visible.
--
-- A row now belongs to a user OR an anonymous subscriber. The subscriber link
-- is SET NULL on unsubscribe (the row is deleted then), so past sends still
-- count in the stats.
ALTER TABLE notification_log ALTER COLUMN user_id DROP NOT NULL;

ALTER TABLE notification_log
    ADD COLUMN IF NOT EXISTS anonymous_subscriber_id UUID
        REFERENCES email_digest_subscribers(id) ON DELETE SET NULL;

ALTER TABLE notification_log
    ADD CONSTRAINT notification_log_single_recipient
        CHECK (user_id IS NULL OR anonymous_subscriber_id IS NULL);
