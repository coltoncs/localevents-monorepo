-- name: SaveDeviceToken :exec
INSERT INTO device_tokens (token, user_id, sandbox, platform)
VALUES ($1, $2, $3, $4)
ON CONFLICT (token) DO UPDATE SET
    user_id = EXCLUDED.user_id,
    sandbox = EXCLUDED.sandbox,
    platform = EXCLUDED.platform,
    updated_at = NOW();

-- name: DeleteUserDeviceToken :exec
DELETE FROM device_tokens WHERE token = $1 AND user_id = $2;

-- name: DeleteDeviceToken :exec
DELETE FROM device_tokens WHERE token = $1;

-- name: ListDeviceTokens :many
SELECT * FROM device_tokens WHERE user_id = $1;

-- name: ListPushSubscribers :many
SELECT u.id, u.default_latitude, u.default_longitude, u.default_radius_miles, np.preferred_categories
FROM users u
JOIN notification_preferences np ON np.user_id = u.id
WHERE np.push_enabled = TRUE
  AND u.default_latitude IS NOT NULL
  AND u.default_longitude IS NOT NULL
  AND EXISTS (SELECT 1 FROM device_tokens dt WHERE dt.user_id = u.id);
