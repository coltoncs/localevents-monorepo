// The Triangle region the 919events app covers. The API is radius-based, so the
// app stays Triangle-focused by choosing its own center and radius: the device
// location when it is inside the region, otherwise TRIANGLE_CENTER.

import { distanceMiles } from "./geo";

export interface RegionCity {
	slug: string;
	name: string;
	lat: number;
	lng: number;
	/** Search radius around this city, in miles. */
	radius: number;
}

export const TRIANGLE_CITIES: readonly RegionCity[] = [
	{ slug: "raleigh", name: "Raleigh", lat: 35.7796, lng: -78.6382, radius: 20 },
	{ slug: "durham", name: "Durham", lat: 35.994, lng: -78.8986, radius: 20 },
	{ slug: "cary", name: "Cary", lat: 35.7915, lng: -78.7811, radius: 15 },
	{
		slug: "chapel-hill",
		name: "Chapel Hill",
		lat: 35.9132,
		lng: -79.0558,
		radius: 15,
	},
];

/** Roughly the middle of Raleigh, Durham, Cary and Chapel Hill (near RTP). */
export const TRIANGLE_CENTER = { lat: 35.87, lng: -78.84 } as const;

/** Radius from TRIANGLE_CENTER that reaches every Triangle city's own radius. */
export const TRIANGLE_RADIUS_MILES = 30;

/** Whether a point is close enough to the Triangle to use it as the search center. */
export function isInTriangle(lat: number, lng: number): boolean {
	return (
		distanceMiles(lat, lng, TRIANGLE_CENTER.lat, TRIANGLE_CENTER.lng) <=
		TRIANGLE_RADIUS_MILES
	);
}

/**
 * The center to search from: the given location when it is inside the
 * Triangle, otherwise the Triangle center. `fallback` tells the UI to say
 * "showing events in the Triangle".
 */
export function triangleSearchCenter(
	location?: { lat: number; lng: number } | null,
): { lat: number; lng: number; fallback: boolean } {
	if (location && isInTriangle(location.lat, location.lng)) {
		return { lat: location.lat, lng: location.lng, fallback: false };
	}
	return { ...TRIANGLE_CENTER, fallback: true };
}
