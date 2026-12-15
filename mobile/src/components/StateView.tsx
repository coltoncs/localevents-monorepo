import type { ReactNode } from "react";
import { ActivityIndicator, StyleSheet, Text, View } from "react-native";
import { Spacing } from "@/constants/theme";
import { useTheme } from "@/lib/theme";
import { Button } from "./Button";

/** Centered loading, empty and error states for a screen or list. */
export function StateView({
	loading,
	title,
	message,
	actionLabel,
	onAction,
	children,
}: {
	loading?: boolean;
	title?: string;
	message?: string;
	actionLabel?: string;
	onAction?: () => void;
	children?: ReactNode;
}) {
	const colors = useTheme();
	return (
		<View style={styles.container}>
			{loading ? <ActivityIndicator color={colors.accent} /> : null}
			{title ? (
				<Text style={[styles.title, { color: colors.text }]}>{title}</Text>
			) : null}
			{message ? (
				<Text style={[styles.message, { color: colors.textSecondary }]}>
					{message}
				</Text>
			) : null}
			{actionLabel && onAction ? (
				<Button label={actionLabel} onPress={onAction} />
			) : null}
			{children}
		</View>
	);
}

const styles = StyleSheet.create({
	container: {
		flex: 1,
		alignItems: "center",
		justifyContent: "center",
		gap: Spacing.md,
		padding: Spacing.xl,
	},
	title: {
		fontSize: 18,
		fontWeight: "600",
		textAlign: "center",
	},
	message: {
		fontSize: 15,
		textAlign: "center",
	},
});
