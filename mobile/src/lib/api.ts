// Configures the shared API client for the app and re-exports what screens
// need. Import request functions and query definitions from "@/lib/api" (not
// straight from @localevents/shared) so this configuration always runs first.
// Types and pure helpers can come from the package directly.

import { configureApi } from "@localevents/shared";
import Constants from "expo-constants";
import { Platform } from "react-native";

const PRODUCTION_API_URL = "https://localevents-production.up.railway.app";

export const API_URL = process.env.EXPO_PUBLIC_API_URL || PRODUCTION_API_URL;

const appVersion = Constants.expoConfig?.version ?? "0.0.0";

configureApi({
	baseUrl: API_URL,
	// Lets the server tell app traffic (and its version) apart from web traffic.
	headers: { "X-Client": `${Platform.OS}/${appVersion}` },
});

export {
	ApiError,
	eventQueries,
	notificationQueries,
	recordEventView,
	savedEventQueries,
	saveEvent,
	setTokenGetter,
	unsaveEvent,
	userQueries,
} from "@localevents/shared";
