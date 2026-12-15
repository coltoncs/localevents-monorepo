import { Pressable, StyleSheet, Text } from "react-native";
import { Radius, Spacing } from "@/constants/theme";
import { useTheme } from "@/lib/theme";

export function Button({
	label,
	onPress,
	variant = "primary",
	disabled,
}: {
	label: string;
	onPress: () => void;
	variant?: "primary" | "secondary";
	disabled?: boolean;
}) {
	const colors = useTheme();
	const primary = variant === "primary";
	return (
		<Pressable
			accessibilityRole="button"
			accessibilityState={{ disabled }}
			disabled={disabled}
			onPress={onPress}
			style={({ pressed }) => [
				styles.button,
				primary
					? { backgroundColor: colors.accent }
					: { borderColor: colors.border, borderWidth: 1 },
				{ opacity: disabled ? 0.5 : pressed ? 0.75 : 1 },
			]}
		>
			<Text
				style={[
					styles.label,
					{ color: primary ? colors.onAccent : colors.text },
				]}
			>
				{label}
			</Text>
		</Pressable>
	);
}

const styles = StyleSheet.create({
	button: {
		minHeight: 48,
		paddingHorizontal: Spacing.xl,
		borderRadius: Radius.pill,
		alignItems: "center",
		justifyContent: "center",
	},
	label: {
		fontSize: 16,
		fontWeight: "600",
	},
});
