import { createFileRoute, Link } from "@tanstack/react-router";
import { IosAppLink } from "#/components/IosAppPromo";
import { IOS_APP_ID } from "#/lib/ios-app";

export const Route = createFileRoute("/support")({
	head: () => ({
		meta: [
			{ title: "Support | 919Events" },
			{
				name: "description",
				content: "Get help with 919Events or report a problem with an event.",
			},
		],
		links: [{ rel: "canonical", href: "https://919events.com/support" }],
	}),
	component: SupportPage,
});

const linkClass = "text-(--lagoon-deep) hover:text-(--lagoon)";
const headingClass = "mb-2 text-lg font-semibold text-(--sea-ink)";

function SupportPage() {
	return (
		<main className="page-wrap px-4 py-12">
			<section className="island-shell rounded-2xl p-6 sm:p-8">
				<h1 className="display-title mb-6 text-3xl font-bold text-(--sea-ink)">
					Support
				</h1>
				<div className="space-y-6 text-(--sea-ink-soft) leading-7">
					<div>
						<h2 className={headingClass}>Contact us</h2>
						<p>
							For help with the website or the iPhone app, email{" "}
							<a href="mailto:support@919events.com" className={linkClass}>
								support@919events.com
							</a>
							.
						</p>
					</div>
					{IOS_APP_ID && (
						<div>
							<h2 className={headingClass}>Get the iPhone app</h2>
							<p>
								919events is free on the{" "}
								<IosAppLink placement="support" className={linkClass}>
									App Store
								</IosAppLink>
								, for iPhones with iOS 18 or later.
							</p>
						</div>
					)}
					<div>
						<h2 className={headingClass}>Something wrong with an event?</h2>
						<p>
							Open the event and choose to suggest a change, and we&apos;ll
							review it. If an event is misleading or inappropriate, email us
							its link.
						</p>
					</div>
					<div>
						<h2 className={headingClass}>Delete your account</h2>
						<p>
							In the iPhone app, go to Profile and tap Delete account. If you
							can&apos;t use the app, email us from your account&apos;s address.
						</p>
					</div>
					<p>
						See also our{" "}
						<Link to="/privacy" className={linkClass}>
							privacy policy
						</Link>{" "}
						and{" "}
						<Link to="/terms" className={linkClass}>
							terms
						</Link>
						.
					</p>
				</div>
			</section>
		</main>
	);
}
