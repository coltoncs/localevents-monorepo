import { useSyncExternalStore } from "react";

// Everything that promotes the iOS app stays hidden until VITE_IOS_APP_ID is
// set, because the App Store link doesn't work before the app is released.
//   VITE_IOS_APP_ID          the numeric Apple ID in App Store Connect
//                            (App Information)
//   VITE_IOS_PROVIDER_TOKEN  optional, the `pt` value of a campaign link made
//                            in App Store Connect. Apple ignores `ct` without
//                            it, so installs can't be split by placement
export function numericId(value: string | undefined): string | null {
	const id = value?.trim() ?? "";
	return /^\d+$/.test(id) ? id : null;
}

export const IOS_APP_ID = numericId(import.meta.env.VITE_IOS_APP_ID);
const PROVIDER_TOKEN = numericId(import.meta.env.VITE_IOS_PROVIDER_TOKEN);

export type AppPlacement =
	| "home_card"
	| "home_qr"
	| "event_page"
	| "footer"
	| "support";

export function appStoreUrl(
	appId: string,
	placement: AppPlacement,
	providerToken: string | null = PROVIDER_TOKEN,
): string {
	const url = `https://apps.apple.com/us/app/id${appId}`;
	return providerToken
		? `${url}?pt=${providerToken}&ct=${placement}&mt=8`
		: url;
}

const UUID = "[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}";
const APP_PATH = new RegExp(`^/(?:events|venues)/${UUID}/?$`, "i");

/**
 * Content of Safari's `apple-itunes-app` tag, which shows Apple's own banner.
 * Pages the app has a screen for (see apple-app-site-association.ts) pass their
 * address, so that "Open" leads to the same event or venue.
 */
export function smartBannerContent(appId: string, pathname: string): string {
	return APP_PATH.test(pathname)
		? `app-id=${appId}, app-argument=https://919events.com${pathname.replace(/\/$/, "")}`
		: `app-id=${appId}`;
}

export type Device = "iphone-safari" | "iphone-other" | "android" | "desktop";

/** iPads count as desktop: the app is made for iPhone. */
export function detectDevice(userAgent: string): Device {
	if (/Android/i.test(userAgent)) return "android";
	if (!/iPhone|iPod/.test(userAgent)) return "desktop";
	// Only real Safari shows Apple's banner. Other browsers add their own name,
	// and in-app browsers (Facebook, Instagram) leave out "Version/".
	const safari =
		/Version\/[\d.]+.*Safari\//.test(userAgent) &&
		!/CriOS|FxiOS|EdgiOS|OPiOS|OPT\/|GSA\/|DuckDuckGo|Ddg\/|YaBrowser|FBAN|FBAV|Instagram/.test(
			userAgent,
		);
	return safari ? "iphone-safari" : "iphone-other";
}

const subscribe = () => () => {};

/** Null while server rendering and hydrating, when the device isn't known. */
export function useDevice(): Device | null {
	return useSyncExternalStore(
		subscribe,
		() => detectDevice(navigator.userAgent),
		() => null,
	);
}
