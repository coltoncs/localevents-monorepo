ALTER TABLE events DROP CONSTRAINT events_submitted_by_fkey;
ALTER TABLE events ADD CONSTRAINT events_submitted_by_fkey
    FOREIGN KEY (submitted_by) REFERENCES users(id);

ALTER TABLE events DROP CONSTRAINT events_featured_by_fkey;
ALTER TABLE events ADD CONSTRAINT events_featured_by_fkey
    FOREIGN KEY (featured_by) REFERENCES users(id);

ALTER TABLE edit_suggestions DROP CONSTRAINT edit_suggestions_submitted_by_fkey;
ALTER TABLE edit_suggestions ADD CONSTRAINT edit_suggestions_submitted_by_fkey
    FOREIGN KEY (submitted_by) REFERENCES users(id);
