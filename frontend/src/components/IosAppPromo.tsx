import { QRCodeSVG } from "qrcode.react";
import { type ReactNode, useId } from "react";
import { EVENTS, track } from "#/lib/analytics";
import {
	type AppPlacement,
	appStoreUrl,
	IOS_APP_ID,
	useDevice,
} from "#/lib/ios-app";

/** A link to the app's App Store page. Renders nothing before the launch. */
export function IosAppLink({
	placement,
	className,
	children,
}: {
	placement: AppPlacement;
	className?: string;
	children: ReactNode;
}) {
	if (!IOS_APP_ID) return null;
	return (
		<a
			href={appStoreUrl(IOS_APP_ID, placement)}
			onClick={() => track(EVENTS.iosAppClick, { placement })}
			className={className}
		>
			{children}
		</a>
	);
}

/** Home page card: a button on iPhone, plus a QR code to scan on desktop. */
export function IosAppCard() {
	const device = useDevice();
	const headingId = useId();
	if (!IOS_APP_ID || !device || device === "android") return null;

	return (
		<section
			aria-labelledby={headingId}
			className="mt-12 flex w-full max-w-5xl items-center justify-between gap-8 rounded-2xl border border-(--line) bg-(--surface-strong) p-6 text-left sm:p-8"
		>
			<div>
				<h2 id={headingId} className="text-2xl font-bold text-(--sea-ink)">
					Take 919events with you
				</h2>
				<p className="mt-2 max-w-xl text-(--sea-ink-soft)">
					Save events, get reminders before they start, and see your saved list
					offline. Free on iPhone.
				</p>
				<IosAppLink
					placement="home_card"
					className="mt-5 inline-block rounded-full bg-[linear-gradient(to_bottom_right,var(--pill-from),var(--pill-to))] px-5 py-3 text-sm font-semibold text-(--pill-on)! no-underline shadow-sm hover:brightness-110"
				>
					Get the iPhone app
				</IosAppLink>
			</div>
			{device === "desktop" && (
				<div className="hidden shrink-0 text-center sm:block">
					{/* Always dark on white: many cameras can't read inverted codes. */}
					<div className="rounded-lg bg-white p-3">
						<QRCodeSVG
							value={appStoreUrl(IOS_APP_ID, "home_qr")}
							size={128}
							title="QR code for the 919events iPhone app"
						/>
					</div>
					<p className="mt-2 text-xs text-(--sea-ink-soft)">
						Scan with your iPhone
					</p>
				</div>
			)}
		</section>
	);
}

/** One line for iPhone browsers that don't show Apple's banner. */
export function IosAppEventLine() {
	const device = useDevice();
	if (!IOS_APP_ID || device !== "iphone-other") return null;

	return (
		<p className="text-sm text-(--sea-ink-soft)">
			Get a reminder before this event.{" "}
			<IosAppLink
				placement="event_page"
				className="font-semibold text-(--lagoon-deep) underline hover:text-(--lagoon)"
			>
				Get the iPhone app
			</IosAppLink>
		</p>
	);
}
