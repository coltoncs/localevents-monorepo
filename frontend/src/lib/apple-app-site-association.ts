/**
 * Tells iPhones which links open in the 919events app instead of Safari.
 * Apple's servers fetch it from /.well-known/apple-app-site-association and
 * can take a day to notice a change.
 */
// Each "?" is one character, so only IDs match: not /events/in/raleigh, and
// not /events/<id>/edit, which the app has no screen for.
const id = "????????-????-????-????-????????????";

export const APPLE_APP_SITE_ASSOCIATION = {
	applinks: {
		details: [
			{
				appIDs: ["6UF8FK6292.com.919events.app"],
				components: [{ "/": `/events/${id}` }, { "/": `/venues/${id}` }],
			},
		],
	},
};
