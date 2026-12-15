-- The Places feature was removed, so pending place suggestions can no longer
-- be approved. Close them out instead of leaving them in the admin queue.
-- reviewed_by marks the rows this migration touched so the down can find them.
UPDATE edit_suggestions
SET status = 'rejected',
    review_notes = 'Places feature removed',
    reviewed_by = 'system:places-removed',
    reviewed_at = NOW()
WHERE target_type = 'place'
  AND status = 'pending';
