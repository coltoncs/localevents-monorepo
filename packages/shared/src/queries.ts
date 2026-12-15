// Read-side endpoint definitions, shaped as plain TanStack Query option objects
// ({ queryKey, queryFn, ... }). They deliberately don't import
// @tanstack/react-query: each app passes them to its own queryOptions()/useQuery,
// so the package stays dependency-free and can't pull in a second copy of React
// or React Query. Query keys come from queryKeys, so cache invalidation works
// the same across apps.

import { apiClient } from "./api";
import {
	eventListParams,
	featuredEventParams,
	mapEventParams,
	recommendationParams,
} from "./params";
import { queryKeys } from "./query-keys";
import type {
	Coverage,
	Event,
	EventFilters,
	EventListResponse,
	FeaturedEventsFilters,
	FeaturedEventsResponse,
	MapEventFilters,
	MapEventListResponse,
	NotificationPreferences,
	RecommendationsArgs,
	RecommendationsResponse,
	User,
} from "./types";

export const eventQueries = {
	list: (filters: EventFilters) => ({
		queryKey: queryKeys.events.list(filters),
		queryFn: () =>
			apiClient<EventListResponse>(`/api/events?${eventListParams(filters)}`),
	}),

	map: (filters: MapEventFilters) => ({
		queryKey: queryKeys.events.map(filters),
		queryFn: () =>
			apiClient<MapEventListResponse>(
				`/api/events/map?${mapEventParams(filters)}`,
			),
	}),

	featured: (filters: FeaturedEventsFilters) => ({
		queryKey: queryKeys.events.featured(filters),
		queryFn: () =>
			apiClient<FeaturedEventsResponse>(
				`/api/events/featured?${featuredEventParams(filters)}`,
			),
	}),

	detail: (id: string) => ({
		queryKey: queryKeys.events.detail(id),
		queryFn: () => apiClient<Event>(`/api/events/${id}`),
		enabled: !!id,
	}),

	series: (seriesId: string | undefined) => ({
		queryKey: queryKeys.events.series(seriesId ?? ""),
		queryFn: () => apiClient<Event[]>(`/api/events/series/${seriesId}`),
		enabled: !!seriesId,
	}),

	saveCount: (eventId: string) => ({
		queryKey: queryKeys.saveCounts.detail(eventId),
		queryFn: () =>
			apiClient<{ count: number }>(`/api/events/${eventId}/save-count`),
	}),
};

export const savedEventQueries = {
	list: () => ({
		queryKey: queryKeys.savedEvents.list,
		queryFn: () => apiClient<Event[]>("/api/me/saved"),
	}),
};

export const userQueries = {
	me: () => ({
		queryKey: queryKeys.user.me,
		queryFn: () => apiClient<User>("/api/me"),
	}),
};

export const notificationQueries = {
	preferences: () => ({
		queryKey: queryKeys.notifications.preferences,
		queryFn: () => apiClient<NotificationPreferences>("/api/me/notifications"),
	}),
};

export const recommendationQueries = {
	list: (args: RecommendationsArgs) => ({
		queryKey: queryKeys.recommendations.list(
			args.lat ?? 0,
			args.lng ?? 0,
			args.radius,
		),
		queryFn: () =>
			apiClient<RecommendationsResponse>(
				`/api/me/recommendations?${recommendationParams(args)}`,
			),
		enabled: args.lat != null && args.lng != null,
		staleTime: 5 * 60 * 1000,
	}),
};

export const coverageQueries = {
	// Cities we currently have events in, plus the radius clients apply around
	// them. Coverage shifts slowly (new scraper cities), so cache for an hour.
	cities: () => ({
		queryKey: queryKeys.coverage.cities,
		queryFn: () => apiClient<Coverage>("/api/coverage/cities"),
		staleTime: 60 * 60 * 1000,
	}),
};
