-- Remove the storage behind the Places and Planner features, which were taken
-- out of the product. This permanently deletes their data; the down migration
-- only recreates the empty tables.

DROP TABLE place_checkins;
DROP TABLE places;
DROP TABLE daily_plans;
DROP TABLE shared_plans;

-- Suggestions for places, and "delete" suggestions (which only ever targeted
-- places), have nothing left to point at.
DELETE FROM edit_suggestions
WHERE target_type = 'place' OR action = 'delete';

-- Match the constraints to what the API now accepts: edits to events and
-- venues, and proposals for new events.
ALTER TABLE edit_suggestions DROP CONSTRAINT edit_suggestions_target_type_check;
ALTER TABLE edit_suggestions ADD CONSTRAINT edit_suggestions_target_type_check
    CHECK (target_type IN ('event', 'venue'));

ALTER TABLE edit_suggestions DROP CONSTRAINT edit_suggestions_action_check;
ALTER TABLE edit_suggestions ADD CONSTRAINT edit_suggestions_action_check
    CHECK (action IN ('edit', 'create'));

ALTER TABLE edit_suggestions DROP CONSTRAINT edit_suggestions_delete_reason_ck;

ALTER TABLE edit_suggestions DROP CONSTRAINT edit_suggestions_target_action_ck;
ALTER TABLE edit_suggestions ADD CONSTRAINT edit_suggestions_target_action_ck CHECK (
    (action = 'create' AND target_id IS NULL) OR
    (action = 'edit' AND target_id IS NOT NULL)
);
