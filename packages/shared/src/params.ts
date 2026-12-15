// Query-string builders for the list endpoints. Optional filters are only sent
// when set, so the server applies its own defaults for the rest.

import type {
	EventFilters,
	FeaturedEventsFilters,
	MapEventFilters,
	RecommendationsArgs,
} from "./types";

function latLng(filters: { lat: number; lng: number }): URLSearchParams {
	return new URLSearchParams({
		lat: String(filters.lat),
		lng: String(filters.lng),
	});
}

function setSharedEventFilters(
	params: URLSearchParams,
	filters: MapEventFilters,
): void {
	if (filters.radius) params.set("radius", String(filters.radius));
	if (filters.date) params.set("date", filters.date);
	if (filters.endDate) params.set("end_date", filters.endDate);
	if (filters.category) params.set("category", filters.category);
	if (filters.venueName) params.set("venue", filters.venueName);
	if (filters.venueId) params.set("venue_id", filters.venueId);
	if (filters.search) params.set("search", filters.search);
}

export function eventListParams(filters: EventFilters): URLSearchParams {
	const params = latLng(filters);
	setSharedEventFilters(params, filters);
	if (filters.sort) params.set("sort", filters.sort);
	if (filters.limit) params.set("limit", String(filters.limit));
	if (filters.page) params.set("page", String(filters.page));
	return params;
}

export function mapEventParams(filters: MapEventFilters): URLSearchParams {
	const params = latLng(filters);
	setSharedEventFilters(params, filters);
	return params;
}

export function featuredEventParams(
	filters: FeaturedEventsFilters,
): URLSearchParams {
	const params = latLng(filters);
	if (filters.radius) params.set("radius", String(filters.radius));
	if (filters.limit) params.set("limit", String(filters.limit));
	return params;
}

export function recommendationParams(
	args: RecommendationsArgs,
): URLSearchParams {
	const params = new URLSearchParams();
	if (args.lat != null) params.set("lat", String(args.lat));
	if (args.lng != null) params.set("lng", String(args.lng));
	if (args.radius != null) params.set("radius", String(args.radius));
	if (args.limit != null) params.set("limit", String(args.limit));
	return params;
}
