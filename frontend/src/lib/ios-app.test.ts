import { describe, expect, it } from "vitest";
import {
	appStoreUrl,
	detectDevice,
	numericId,
	smartBannerContent,
} from "./ios-app";

const IPHONE = "Mozilla/5.0 (iPhone; CPU iPhone OS 18_5 like Mac OS X)";
const WEBKIT = "AppleWebKit/605.1.15 (KHTML, like Gecko)";

describe("numericId", () => {
	it("keeps the app hidden unless the ID is a number", () => {
		expect(numericId(undefined)).toBeNull();
		expect(numericId("")).toBeNull();
		expect(numericId("id123")).toBeNull();
		expect(numericId(" 1234567890 ")).toBe("1234567890");
	});
});

describe("appStoreUrl", () => {
	it("names the placement only when there is a provider token", () => {
		expect(appStoreUrl("123", "footer", null)).toBe(
			"https://apps.apple.com/us/app/id123",
		);
		expect(appStoreUrl("123", "footer", "456")).toBe(
			"https://apps.apple.com/us/app/id123?pt=456&ct=footer&mt=8",
		);
	});
});

describe("smartBannerContent", () => {
	const id = "0b193f1d-2fa9-4311-bdf4-99a86af19f65";

	it("passes on pages the app can open", () => {
		for (const path of [`/events/${id}`, `/venues/${id}`]) {
			expect(smartBannerContent("123", `${path}/`)).toBe(
				smartBannerContent("123", path),
			);
			expect(smartBannerContent("123", path)).toBe(
				`app-id=123, app-argument=https://919events.com${path}`,
			);
		}
	});

	it("passes nothing on other pages", () => {
		for (const path of ["/", "/events/in/raleigh", `/events/${id}/edit`]) {
			expect(smartBannerContent("123", path)).toBe("app-id=123");
		}
	});
});

describe("detectDevice", () => {
	it.each([
		[
			"iphone-safari",
			`${IPHONE} ${WEBKIT} Version/18.5 Mobile/15E148 Safari/604.1`,
		],
		[
			"iphone-other",
			`${IPHONE} ${WEBKIT} CriOS/137.0.0.0 Mobile/15E148 Safari/604.1`,
		],
		[
			"iphone-other",
			`${IPHONE} ${WEBKIT} Mobile/15E148 [FBAN/FBIOS;FBAV/510.0]`,
		],
		["iphone-other", `${IPHONE} ${WEBKIT} Mobile/15E148 Instagram 380.0.0`],
		[
			"android",
			"Mozilla/5.0 (Linux; Android 15; Pixel 9) Chrome/137.0.0.0 Mobile Safari/537.36",
		],
		[
			"desktop",
			`Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) ${WEBKIT} Version/18.5 Safari/605.1.15`,
		],
	])("%s: %s", (device, userAgent) => {
		expect(detectDevice(userAgent)).toBe(device);
	});
});
