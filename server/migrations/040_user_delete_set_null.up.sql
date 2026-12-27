-- Let a user row be deleted. These references blocked it: the content is
-- public (events) or moderation history (suggestions), so it stays, with the
-- link to the person removed. Everything personal already cascades.
ALTER TABLE events DROP CONSTRAINT events_submitted_by_fkey;
ALTER TABLE events ADD CONSTRAINT events_submitted_by_fkey
    FOREIGN KEY (submitted_by) REFERENCES users(id) ON DELETE SET NULL;

ALTER TABLE events DROP CONSTRAINT events_featured_by_fkey;
ALTER TABLE events ADD CONSTRAINT events_featured_by_fkey
    FOREIGN KEY (featured_by) REFERENCES users(id) ON DELETE SET NULL;

ALTER TABLE edit_suggestions DROP CONSTRAINT edit_suggestions_submitted_by_fkey;
ALTER TABLE edit_suggestions ADD CONSTRAINT edit_suggestions_submitted_by_fkey
    FOREIGN KEY (submitted_by) REFERENCES users(id) ON DELETE SET NULL;
