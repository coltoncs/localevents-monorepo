// Write-side calls a signed-in user makes on their own account. Each app wraps
// these in useMutation and decides what to invalidate afterwards.

import { apiClient } from "./api";
import type {
	NotificationPreferences,
	SavedEvent,
	UpdateNotificationInput,
	UpdateUserInput,
	User,
} from "./types";

export function saveEvent(eventId: string) {
	return apiClient<SavedEvent>(`/api/me/saved/${eventId}`, { method: "POST" });
}

export function unsaveEvent(eventId: string) {
	return apiClient<void>(`/api/me/saved/${eventId}`, { method: "DELETE" });
}

export function updateMe(data: UpdateUserInput) {
	return apiClient<User>("/api/me", {
		method: "PUT",
		body: JSON.stringify(data),
	});
}

export function updateNotificationPreferences(data: UpdateNotificationInput) {
	return apiClient<NotificationPreferences>("/api/me/notifications", {
		method: "PUT",
		body: JSON.stringify(data),
	});
}

/** Records that the user looked at an event; feeds recommendations. */
export function recordEventView(eventId: string) {
	return apiClient<void>(`/api/me/event-views/${eventId}`, { method: "POST" });
}
