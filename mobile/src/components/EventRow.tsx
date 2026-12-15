import { type Event, formatEventTime, formatPrice } from "@localevents/shared";
import { Image } from "expo-image";
import { Link } from "expo-router";
import { Pressable, StyleSheet, Text, View } from "react-native";
import { Radius, Spacing } from "@/constants/theme";
import { useTheme } from "@/lib/theme";

export function EventRow({ event }: { event: Event }) {
	const colors = useTheme();
	const place = [event.VenueName, event.City].filter(Boolean).join(" · ");
	const price = formatPrice(event);

	return (
		<Link href={{ pathname: "/event/[id]", params: { id: event.ID } }} asChild>
			<Pressable
				accessibilityRole="link"
				style={({ pressed }) => [
					styles.row,
					{
						backgroundColor: colors.surface,
						borderColor: colors.border,
						opacity: pressed ? 0.7 : 1,
					},
				]}
			>
				{event.ImageUrl ? (
					<Image
						source={{ uri: event.ImageUrl }}
						style={styles.image}
						contentFit="cover"
						transition={150}
						accessibilityIgnoresInvertColors
					/>
				) : (
					<View
						style={[styles.image, { backgroundColor: colors.accentSoft }]}
					/>
				)}
				<View style={styles.body}>
					<Text
						style={[styles.when, { color: colors.accent }]}
						numberOfLines={1}
					>
						{formatEventTime(event)}
					</Text>
					<Text
						style={[styles.title, { color: colors.text }]}
						numberOfLines={2}
					>
						{event.Title}
					</Text>
					{place || price ? (
						<Text
							style={[styles.meta, { color: colors.textSecondary }]}
							numberOfLines={1}
						>
							{[place, price].filter(Boolean).join(" · ")}
						</Text>
					) : null}
				</View>
			</Pressable>
		</Link>
	);
}

const styles = StyleSheet.create({
	row: {
		flexDirection: "row",
		gap: Spacing.md,
		padding: Spacing.sm,
		borderRadius: Radius.md,
		borderWidth: StyleSheet.hairlineWidth,
	},
	image: {
		width: 84,
		height: 84,
		borderRadius: Radius.sm,
	},
	body: {
		flex: 1,
		justifyContent: "center",
		gap: 2,
	},
	when: {
		fontSize: 13,
		fontWeight: "600",
	},
	title: {
		fontSize: 16,
		fontWeight: "600",
	},
	meta: {
		fontSize: 13,
	},
});
