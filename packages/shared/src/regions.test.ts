import { describe, expect, it } from "vitest";
import { distanceMiles } from "./geo";
import {
	isInTriangle,
	TRIANGLE_CENTER,
	TRIANGLE_CITIES,
	TRIANGLE_RADIUS_MILES,
	triangleSearchCenter,
} from "./regions";

describe("Triangle region", () => {
	it("contains every Triangle city", () => {
		for (const city of TRIANGLE_CITIES) {
			expect(isInTriangle(city.lat, city.lng), city.name).toBe(true);
		}
	});

	it("keeps each city's center well inside the region radius", () => {
		for (const city of TRIANGLE_CITIES) {
			const d = distanceMiles(
				TRIANGLE_CENTER.lat,
				TRIANGLE_CENTER.lng,
				city.lat,
				city.lng,
			);
			expect(d, city.name).toBeLessThan(TRIANGLE_RADIUS_MILES / 2);
		}
	});

	it("excludes Richmond and Charlotte", () => {
		expect(isInTriangle(37.5407, -77.436)).toBe(false);
		expect(isInTriangle(35.2271, -80.8431)).toBe(false);
	});

	it("uses a location inside the Triangle as the search center", () => {
		expect(triangleSearchCenter({ lat: 35.994, lng: -78.8986 })).toEqual({
			lat: 35.994,
			lng: -78.8986,
			fallback: false,
		});
	});

	it("falls back to the Triangle center when outside or unknown", () => {
		const fallback = { ...TRIANGLE_CENTER, fallback: true };
		expect(triangleSearchCenter({ lat: 37.5407, lng: -77.436 })).toEqual(
			fallback,
		);
		expect(triangleSearchCenter(null)).toEqual(fallback);
		expect(triangleSearchCenter()).toEqual(fallback);
	});
});
