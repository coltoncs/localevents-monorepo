import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import {
	ApiError,
	apiClient,
	configureApi,
	DEFAULT_TOKEN_TIMEOUT_MS,
	resolveUrl,
} from "./api";

const fetchMock = vi.fn();

beforeEach(() => {
	fetchMock.mockReset();
	vi.stubGlobal("fetch", fetchMock);
	configureApi({
		baseUrl: "",
		getToken: null,
		headers: {},
		tokenTimeoutMs: DEFAULT_TOKEN_TIMEOUT_MS,
	});
});

afterEach(() => {
	vi.useRealTimers();
	vi.unstubAllGlobals();
});

function lastRequest() {
	const [url, init] = fetchMock.mock.calls.at(-1) as [string, RequestInit];
	return { url, headers: init.headers as Record<string, string>, init };
}

describe("resolveUrl", () => {
	it("prefixes relative paths with the base URL", () => {
		configureApi({ baseUrl: "https://api.example.com" });
		expect(resolveUrl("/api/events")).toBe(
			"https://api.example.com/api/events",
		);
	});

	it("evaluates a base URL function on every call", () => {
		let base = "https://a.example.com";
		configureApi({ baseUrl: () => base });
		expect(resolveUrl("/x")).toBe("https://a.example.com/x");
		base = "https://b.example.com";
		expect(resolveUrl("/x")).toBe("https://b.example.com/x");
	});

	it("leaves absolute URLs alone", () => {
		configureApi({ baseUrl: "https://api.example.com" });
		expect(resolveUrl("https://other.example.com/y")).toBe(
			"https://other.example.com/y",
		);
	});
});

describe("apiClient", () => {
	it("returns parsed JSON and sends JSON content type", async () => {
		fetchMock.mockResolvedValue(Response.json({ ok: true }));
		await expect(apiClient("/api/me")).resolves.toEqual({ ok: true });
		expect(lastRequest().headers["Content-Type"]).toBe("application/json");
	});

	it("adds a bearer token only when one is available", async () => {
		fetchMock.mockImplementation(async () => Response.json({}));

		configureApi({ getToken: async () => "tok_123" });
		await apiClient("/api/me");
		expect(lastRequest().headers.Authorization).toBe("Bearer tok_123");

		configureApi({ getToken: async () => null });
		await apiClient("/api/me");
		expect(lastRequest().headers.Authorization).toBeUndefined();
	});

	it("sends the request without a token when getToken never settles", async () => {
		vi.useFakeTimers();
		fetchMock.mockImplementation(async () => Response.json({ ok: true }));
		// Clerk's getToken behaves like this when Clerk fails to load.
		configureApi({ getToken: () => new Promise<string | null>(() => {}) });

		const request = apiClient("/api/events");
		await vi.advanceTimersByTimeAsync(DEFAULT_TOKEN_TIMEOUT_MS - 1);
		expect(fetchMock).not.toHaveBeenCalled();

		await vi.advanceTimersByTimeAsync(1);
		await expect(request).resolves.toEqual({ ok: true });
		expect(lastRequest().headers.Authorization).toBeUndefined();
	});

	it("sends the request without a token when getToken throws", async () => {
		fetchMock.mockImplementation(async () => Response.json({}));
		configureApi({ getToken: async () => Promise.reject(new Error("boom")) });
		await apiClient("/api/events");
		expect(lastRequest().headers.Authorization).toBeUndefined();
	});

	it("waits for a slow token within the timeout", async () => {
		vi.useFakeTimers();
		fetchMock.mockImplementation(async () => Response.json({}));
		configureApi({
			tokenTimeoutMs: 100,
			getToken: () =>
				new Promise((resolve) => setTimeout(() => resolve("tok_slow"), 50)),
		});
		const request = apiClient("/api/me");
		await vi.advanceTimersByTimeAsync(50);
		await request;
		expect(lastRequest().headers.Authorization).toBe("Bearer tok_slow");
	});

	it("merges configured headers, letting per-call headers win", async () => {
		fetchMock.mockImplementation(async () => Response.json({}));
		configureApi({ headers: () => ({ "X-Client": "ios/1.0.0" }) });
		await apiClient("/api/me", { headers: { "Content-Type": "text/plain" } });
		const { headers } = lastRequest();
		expect(headers["X-Client"]).toBe("ios/1.0.0");
		expect(headers["Content-Type"]).toBe("text/plain");
	});

	it("returns undefined for 204 No Content", async () => {
		fetchMock.mockResolvedValue(new Response(null, { status: 204 }));
		await expect(apiClient("/api/me/saved/1")).resolves.toBeUndefined();
	});

	it("throws ApiError with the status and body text on failure", async () => {
		fetchMock.mockResolvedValue(new Response("nope", { status: 403 }));
		const err = await apiClient("/api/admin/stats").catch((e: unknown) => e);
		expect(err).toBeInstanceOf(ApiError);
		expect(err).toMatchObject({ status: 403, message: "nope" });
	});
});
