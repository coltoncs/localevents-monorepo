-- Android phones get their pushes from Google instead of Apple. Installed
-- iPhone apps don't say which they are, so iOS is the default.
ALTER TABLE device_tokens ADD COLUMN platform TEXT NOT NULL DEFAULT 'ios'
    CHECK (platform IN ('ios', 'android'));
