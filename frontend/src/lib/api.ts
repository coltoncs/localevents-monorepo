// The fetch client and endpoint definitions live in @localevents/shared so the
// mobile app uses the same ones. This module wires in the web app's base URL
// and re-exports everything that makes a request, so import those from
// "#/lib/api" (never straight from the package): that guarantees the base URL
// is configured first. Types and pure helpers can come from the package
// directly. The Clerk token getter is set by ClerkTokenProvider.
import { configureApi } from "@localevents/shared";

configureApi({
	// Resolved per request: the browser reads the Vite-inlined value, SSR in
	// the Worker reads it from the environment.
	baseUrl: () =>
		(typeof window !== "undefined"
			? (import.meta as Record<string, any>).env?.VITE_API_URL
			: process.env.VITE_API_URL) || "",
});

export {
	ApiError,
	apiClient,
	coverageQueries,
	eventQueries,
	notificationQueries,
	recommendationQueries,
	recordEventView,
	savedEventQueries,
	saveEvent,
	setTokenGetter,
	unsaveEvent,
	updateMe,
	updateNotificationPreferences,
	userQueries,
} from "@localevents/shared";
