UPDATE edit_suggestions
SET status = 'pending',
    review_notes = NULL,
    reviewed_by = NULL,
    reviewed_at = NULL
WHERE reviewed_by = 'system:places-removed';
