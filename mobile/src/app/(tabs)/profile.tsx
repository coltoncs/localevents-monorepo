import { useAuth, useUser } from "@clerk/expo";
import { useSignInWithApple } from "@clerk/expo/apple";
import { useHostedAuth } from "@clerk/expo/hosted-auth";
import * as AppleAuthentication from "expo-apple-authentication";
import Constants from "expo-constants";
import { useState } from "react";
import {
	Alert,
	Platform,
	ScrollView,
	StyleSheet,
	Text,
	useColorScheme,
	View,
} from "react-native";
import { SafeAreaView } from "react-native-safe-area-context";
import { Button } from "@/components/Button";
import { StateView } from "@/components/StateView";
import { Radius, Spacing } from "@/constants/theme";
import { useTheme } from "@/lib/theme";

function isCancellation(err: unknown): boolean {
	const code = (err as { code?: string } | null)?.code;
	return code === "ERR_REQUEST_CANCELED" || code === "ERR_CANCELED";
}

function SignInOptions() {
	const colors = useTheme();
	const scheme = useColorScheme();
	const { startAppleAuthenticationFlow } = useSignInWithApple();
	const { startHostedAuth } = useHostedAuth();
	const [busy, setBusy] = useState(false);

	const run = async (flow: () => Promise<void>) => {
		setBusy(true);
		try {
			await flow();
		} catch (err) {
			if (!isCancellation(err)) {
				Alert.alert("Sign in failed", "Please try again.");
			}
		} finally {
			setBusy(false);
		}
	};

	const signInWithApple = () =>
		run(async () => {
			const { createdSessionId, setActive } =
				await startAppleAuthenticationFlow();
			if (createdSessionId && setActive) {
				await setActive({ session: createdSessionId });
			}
		});

	// Clerk's hosted pages cover every other method enabled for the instance
	// (email code, Google, ...), the same options as on the web.
	const signInOther = () =>
		run(async () => {
			await startHostedAuth({ mode: "sign-in" });
		});

	return (
		<View style={styles.section}>
			<Text style={[styles.heading, { color: colors.text }]}>
				Sign in to 919events
			</Text>
			<Text style={[styles.body, { color: colors.textSecondary }]}>
				Save events, get a weekly digest and see recommendations. Browsing works
				without an account.
			</Text>
			{Platform.OS === "ios" ? (
				<AppleAuthentication.AppleAuthenticationButton
					buttonType={AppleAuthentication.AppleAuthenticationButtonType.SIGN_IN}
					buttonStyle={
						scheme === "dark"
							? AppleAuthentication.AppleAuthenticationButtonStyle.WHITE
							: AppleAuthentication.AppleAuthenticationButtonStyle.BLACK
					}
					cornerRadius={Radius.pill}
					style={styles.appleButton}
					onPress={busy ? () => undefined : signInWithApple}
				/>
			) : null}
			<Button
				label="Continue with email"
				variant="secondary"
				onPress={signInOther}
				disabled={busy}
			/>
		</View>
	);
}

function Account() {
	const colors = useTheme();
	const { signOut } = useAuth();
	const { user } = useUser();
	const name =
		user?.fullName || user?.username || user?.primaryEmailAddress?.emailAddress;

	return (
		<View style={styles.section}>
			<Text style={[styles.heading, { color: colors.text }]}>
				{name ?? "Signed in"}
			</Text>
			{user?.primaryEmailAddress &&
			name !== user.primaryEmailAddress.emailAddress ? (
				<Text style={[styles.body, { color: colors.textSecondary }]}>
					{user.primaryEmailAddress.emailAddress}
				</Text>
			) : null}
			<Button label="Sign out" variant="secondary" onPress={() => signOut()} />
		</View>
	);
}

export default function ProfileScreen() {
	const colors = useTheme();
	const { isLoaded, isSignedIn } = useAuth();
	const version = Constants.expoConfig?.version;

	return (
		<SafeAreaView
			style={[styles.screen, { backgroundColor: colors.background }]}
			edges={["top"]}
		>
			<ScrollView contentContainerStyle={styles.content}>
				<Text style={[styles.title, { color: colors.text }]}>Profile</Text>
				{!isLoaded ? (
					<StateView loading />
				) : isSignedIn ? (
					<Account />
				) : (
					<SignInOptions />
				)}
				{version ? (
					<Text style={[styles.version, { color: colors.textSecondary }]}>
						919events {version}
					</Text>
				) : null}
			</ScrollView>
		</SafeAreaView>
	);
}

const styles = StyleSheet.create({
	screen: { flex: 1 },
	content: { padding: Spacing.lg, gap: Spacing.xl, flexGrow: 1 },
	title: { fontSize: 34, fontWeight: "800" },
	section: { gap: Spacing.md },
	heading: { fontSize: 20, fontWeight: "700" },
	body: { fontSize: 15, lineHeight: 21 },
	appleButton: { height: 48, width: "100%" },
	version: { fontSize: 13, textAlign: "center", marginTop: "auto" },
});
