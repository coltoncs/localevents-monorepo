import "@/lib/api";
import { ClerkProvider } from "@clerk/expo";
import { tokenCache } from "@clerk/expo/token-cache";
import { focusManager } from "@tanstack/react-query";
import { PersistQueryClientProvider } from "@tanstack/react-query-persist-client";
import { DarkTheme, DefaultTheme, Stack, ThemeProvider } from "expo-router";
import { StatusBar } from "expo-status-bar";
import { useEffect } from "react";
import { AppState, useColorScheme } from "react-native";
import { StateView } from "@/components/StateView";
import { ClerkTokenBridge } from "@/lib/auth";
import {
	PERSIST_BUSTER,
	PERSIST_MAX_AGE,
	queryClient,
	queryPersister,
} from "@/lib/query-client";

const CLERK_PUBLISHABLE_KEY = process.env.EXPO_PUBLIC_CLERK_PUBLISHABLE_KEY;

export default function RootLayout() {
	const scheme = useColorScheme();

	// React Query refetches stale data on "window focus"; in the app that is
	// coming back to the foreground.
	useEffect(() => {
		const sub = AppState.addEventListener("change", (state) => {
			focusManager.setFocused(state === "active");
		});
		return () => sub.remove();
	}, []);

	if (!CLERK_PUBLISHABLE_KEY) {
		return (
			<StateView
				title="Missing configuration"
				message="Set EXPO_PUBLIC_CLERK_PUBLISHABLE_KEY in mobile/.env.local (see .env.example)."
			/>
		);
	}

	return (
		<ClerkProvider
			publishableKey={CLERK_PUBLISHABLE_KEY}
			tokenCache={tokenCache}
		>
			<PersistQueryClientProvider
				client={queryClient}
				persistOptions={{
					persister: queryPersister,
					maxAge: PERSIST_MAX_AGE,
					buster: PERSIST_BUSTER,
				}}
			>
				<ClerkTokenBridge />
				<ThemeProvider value={scheme === "dark" ? DarkTheme : DefaultTheme}>
					<Stack>
						<Stack.Screen name="(tabs)" options={{ headerShown: false }} />
						<Stack.Screen
							name="event/[id]"
							options={{ title: "", headerBackTitle: "Back" }}
						/>
					</Stack>
					<StatusBar style="auto" />
				</ThemeProvider>
			</PersistQueryClientProvider>
		</ClerkProvider>
	);
}
