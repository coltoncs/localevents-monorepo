-- Without a platform these would be sent to Apple.
DELETE FROM device_tokens WHERE platform = 'android';
ALTER TABLE device_tokens DROP COLUMN platform;
