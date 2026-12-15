import { Pressable, StyleSheet, Text } from "react-native";
import { Radius, Spacing } from "@/constants/theme";
import { useTheme } from "@/lib/theme";

export function Chip({
	label,
	selected,
	onPress,
}: {
	label: string;
	selected: boolean;
	onPress: () => void;
}) {
	const colors = useTheme();
	return (
		<Pressable
			accessibilityRole="button"
			accessibilityState={{ selected }}
			onPress={onPress}
			style={[
				styles.chip,
				selected
					? { backgroundColor: colors.accent, borderColor: colors.accent }
					: { backgroundColor: colors.surface, borderColor: colors.border },
			]}
		>
			<Text
				style={[
					styles.label,
					{ color: selected ? colors.onAccent : colors.text },
				]}
			>
				{label}
			</Text>
		</Pressable>
	);
}

const styles = StyleSheet.create({
	chip: {
		paddingHorizontal: Spacing.md,
		paddingVertical: Spacing.sm,
		borderRadius: Radius.pill,
		borderWidth: 1,
	},
	label: {
		fontSize: 14,
		fontWeight: "600",
	},
});
