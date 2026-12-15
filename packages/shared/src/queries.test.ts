import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { configureApi } from "./api";
import { recordEventView, saveEvent, unsaveEvent } from "./mutations";
import {
	eventQueries,
	recommendationQueries,
	savedEventQueries,
} from "./queries";
import { queryKeys } from "./query-keys";

const fetchMock = vi.fn();

beforeEach(() => {
	fetchMock.mockReset();
	fetchMock.mockImplementation(async () => Response.json({}));
	vi.stubGlobal("fetch", fetchMock);
	configureApi({
		baseUrl: "https://api.test",
		getToken: null,
		headers: {},
	});
});

afterEach(() => {
	vi.unstubAllGlobals();
});

function lastCall() {
	const [url, init] = fetchMock.mock.calls.at(-1) as [string, RequestInit];
	return { url, method: init.method ?? "GET" };
}

describe("eventQueries", () => {
	it("list uses the shared key and the events endpoint", async () => {
		const filters = { lat: 35.78, lng: -78.64, page: 2 };
		const q = eventQueries.list(filters);
		expect(q.queryKey).toEqual(queryKeys.events.list(filters));
		await q.queryFn();
		expect(lastCall().url).toBe(
			"https://api.test/api/events?lat=35.78&lng=-78.64&page=2",
		);
	});

	it("map hits /api/events/map", async () => {
		await eventQueries.map({ lat: 1, lng: 2 }).queryFn();
		expect(lastCall().url).toBe("https://api.test/api/events/map?lat=1&lng=2");
	});

	it("detail and series are disabled without an id", () => {
		expect(eventQueries.detail("").enabled).toBe(false);
		expect(eventQueries.detail("e1").enabled).toBe(true);
		expect(eventQueries.series(undefined).enabled).toBe(false);
		expect(eventQueries.series(undefined).queryKey).toEqual(
			queryKeys.events.series(""),
		);
	});
});

describe("recommendationQueries", () => {
	it("waits for a location before running", () => {
		expect(recommendationQueries.list({}).enabled).toBe(false);
		expect(recommendationQueries.list({ lat: 1, lng: 2 }).enabled).toBe(true);
	});

	it("keys on lat/lng/radius only", () => {
		const q = recommendationQueries.list({ lat: 1, lng: 2, limit: 5 });
		expect(q.queryKey).toEqual(queryKeys.recommendations.list(1, 2, undefined));
	});
});

describe("saved events", () => {
	it("lists and toggles saves on the user's own endpoints", async () => {
		await savedEventQueries.list().queryFn();
		expect(lastCall()).toEqual({
			url: "https://api.test/api/me/saved",
			method: "GET",
		});

		await saveEvent("e1");
		expect(lastCall()).toEqual({
			url: "https://api.test/api/me/saved/e1",
			method: "POST",
		});

		fetchMock.mockResolvedValueOnce(new Response(null, { status: 204 }));
		await unsaveEvent("e1");
		expect(lastCall()).toEqual({
			url: "https://api.test/api/me/saved/e1",
			method: "DELETE",
		});
	});

	it("records event views", async () => {
		await recordEventView("e9");
		expect(lastCall()).toEqual({
			url: "https://api.test/api/me/event-views/e9",
			method: "POST",
		});
	});
});
