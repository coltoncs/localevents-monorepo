import { describe, expect, it } from "vitest";
import {
	eventListParams,
	featuredEventParams,
	mapEventParams,
	recommendationParams,
} from "./params";

describe("eventListParams", () => {
	it("sends only lat/lng when no filters are set", () => {
		expect(eventListParams({ lat: 35.78, lng: -78.64 }).toString()).toBe(
			"lat=35.78&lng=-78.64",
		);
	});

	it("maps every filter to its API parameter name", () => {
		const params = eventListParams({
			lat: 35.78,
			lng: -78.64,
			radius: 25,
			date: "2026-12-18",
			endDate: "2026-12-20",
			category: "Music,Comedy",
			venueName: "Cat's Cradle",
			venueId: "v1",
			search: "jazz",
			sort: "distance",
			limit: 20,
			page: 2,
		});
		expect(Object.fromEntries(params)).toEqual({
			lat: "35.78",
			lng: "-78.64",
			radius: "25",
			date: "2026-12-18",
			end_date: "2026-12-20",
			category: "Music,Comedy",
			venue: "Cat's Cradle",
			venue_id: "v1",
			search: "jazz",
			sort: "distance",
			limit: "20",
			page: "2",
		});
	});

	it("skips zero and empty values, matching the server defaults", () => {
		const params = eventListParams({
			lat: 0,
			lng: 0,
			radius: 0,
			search: "",
			page: 0,
		});
		expect(params.toString()).toBe("lat=0&lng=0");
	});
});

describe("mapEventParams", () => {
	it("never sends paging or sort", () => {
		const params = mapEventParams({
			lat: 1,
			lng: 2,
			radius: 10,
			category: "Music",
		});
		expect(params.toString()).toBe("lat=1&lng=2&radius=10&category=Music");
	});
});

describe("featuredEventParams", () => {
	it("sends radius and limit when set", () => {
		expect(
			featuredEventParams({ lat: 1, lng: 2, radius: 5, limit: 8 }).toString(),
		).toBe("lat=1&lng=2&radius=5&limit=8");
	});
});

describe("recommendationParams", () => {
	it("keeps explicit zeros, unlike the event filters", () => {
		expect(recommendationParams({ lat: 0, lng: 0, radius: 0 }).toString()).toBe(
			"lat=0&lng=0&radius=0",
		);
	});

	it("is empty when nothing is given", () => {
		expect(recommendationParams({}).toString()).toBe("");
	});
});
