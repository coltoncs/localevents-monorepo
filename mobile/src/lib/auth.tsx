import { useAuth, useClerk } from "@clerk/expo";
import { queryKeys } from "@localevents/shared";
import { useQueryClient } from "@tanstack/react-query";
import { useEffect, useRef } from "react";
import { setTokenGetter } from "@/lib/api";

/**
 * Hands Clerk's session token to the shared API client and clears per-user
 * cached data when the signed-in user changes. Render once, inside both
 * ClerkProvider and QueryClientProvider.
 */
export function ClerkTokenBridge() {
	const { getToken, isLoaded, userId } = useAuth();
	const clerk = useClerk();
	const queryClient = useQueryClient();
	const previousUserId = useRef<string | null | undefined>(undefined);

	useEffect(() => {
		// getToken waits for Clerk to load and never settles once loading has
		// failed (e.g. the Keychain is unavailable), so skip it then. The shared
		// API client also caps how long it waits for a token.
		setTokenGetter(() =>
			clerk.status === "error" ? Promise.resolve(null) : getToken(),
		);
		return () => setTokenGetter(null);
	}, [clerk, getToken]);

	useEffect(() => {
		if (!isLoaded) return;
		if (
			previousUserId.current !== undefined &&
			previousUserId.current !== userId
		) {
			// Signed in, out or switched accounts: drop everything that was
			// fetched as the previous user (saved events, profile, etc.).
			for (const queryKey of [
				queryKeys.user.me,
				queryKeys.savedEvents.all,
				queryKeys.notifications.preferences,
				queryKeys.recommendations.all,
			]) {
				queryClient.removeQueries({ queryKey });
			}
			queryClient.invalidateQueries();
		}
		previousUserId.current = userId ?? null;
	}, [isLoaded, userId, queryClient]);

	return null;
}
