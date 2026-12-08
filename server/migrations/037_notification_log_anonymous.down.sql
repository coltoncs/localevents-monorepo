ALTER TABLE notification_log DROP CONSTRAINT IF EXISTS notification_log_single_recipient;
ALTER TABLE notification_log DROP COLUMN IF EXISTS anonymous_subscriber_id;
DELETE FROM notification_log WHERE user_id IS NULL;
ALTER TABLE notification_log ALTER COLUMN user_id SET NOT NULL;
