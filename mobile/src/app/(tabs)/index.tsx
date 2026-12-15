import {
	type EventFilters,
	TRIANGLE_CITIES,
	TRIANGLE_RADIUS_MILES,
} from "@localevents/shared";
import { useQuery } from "@tanstack/react-query";
import { PermissionStatus } from "expo-location";
import { useState } from "react";
import {
	FlatList,
	Pressable,
	RefreshControl,
	ScrollView,
	StyleSheet,
	Text,
	View,
} from "react-native";
import { SafeAreaView } from "react-native-safe-area-context";
import { Chip } from "@/components/Chip";
import { EventRow } from "@/components/EventRow";
import { StateView } from "@/components/StateView";
import { Spacing } from "@/constants/theme";
import { eventQueries } from "@/lib/api";
import { useSearchCenter } from "@/lib/location";
import { useTheme } from "@/lib/theme";

const PAGE_SIZE = 40;
const NEAR_ME_RADIUS_MILES = 25;

export default function DiscoverScreen() {
	const colors = useTheme();
	const center = useSearchCenter();
	const [citySlug, setCitySlug] = useState<string | null>(null);
	const city = TRIANGLE_CITIES.find((c) => c.slug === citySlug);

	const filters: EventFilters = city
		? { lat: city.lat, lng: city.lng, radius: city.radius, limit: PAGE_SIZE }
		: {
				lat: center.lat,
				lng: center.lng,
				radius: center.fallback ? TRIANGLE_RADIUS_MILES : NEAR_ME_RADIUS_MILES,
				limit: PAGE_SIZE,
			};
	const events = useQuery(eventQueries.list(filters));

	const subtitle = city
		? `Events in ${city.name}`
		: center.fallback
			? "Showing events across the Triangle"
			: "Events near you";
	const canAskForLocation =
		!city && center.permission === PermissionStatus.UNDETERMINED;

	const header = (
		<View style={styles.header}>
			<Text style={[styles.title, { color: colors.text }]}>919events</Text>
			<Text style={[styles.subtitle, { color: colors.textSecondary }]}>
				{subtitle}
			</Text>
			{canAskForLocation ? (
				<Pressable onPress={center.requestPermission} hitSlop={8}>
					<Text style={[styles.link, { color: colors.accent }]}>
						Use my location
					</Text>
				</Pressable>
			) : null}
			<ScrollView
				horizontal
				showsHorizontalScrollIndicator={false}
				contentContainerStyle={styles.chips}
			>
				<Chip
					label={center.fallback ? "Triangle" : "Near me"}
					selected={!city}
					onPress={() => setCitySlug(null)}
				/>
				{TRIANGLE_CITIES.map((c) => (
					<Chip
						key={c.slug}
						label={c.name}
						selected={c.slug === citySlug}
						onPress={() => setCitySlug(c.slug)}
					/>
				))}
			</ScrollView>
		</View>
	);

	return (
		<SafeAreaView
			style={[styles.screen, { backgroundColor: colors.background }]}
			edges={["top"]}
		>
			<FlatList
				data={events.data?.events ?? []}
				keyExtractor={(e) => e.ID}
				renderItem={({ item }) => <EventRow event={item} />}
				ListHeaderComponent={header}
				ListEmptyComponent={
					events.isPending ? (
						<StateView loading />
					) : events.isError ? (
						<StateView
							title="Couldn't load events"
							message="Check your connection and try again."
							actionLabel="Try again"
							onAction={() => events.refetch()}
						/>
					) : (
						<StateView title="No upcoming events" message="Try another city." />
					)
				}
				contentContainerStyle={styles.list}
				ItemSeparatorComponent={() => <View style={{ height: Spacing.sm }} />}
				refreshControl={
					<RefreshControl
						refreshing={events.isRefetching}
						onRefresh={() => {
							void events.refetch();
						}}
						tintColor={colors.accent}
					/>
				}
			/>
		</SafeAreaView>
	);
}

const styles = StyleSheet.create({
	screen: { flex: 1 },
	list: { padding: Spacing.lg, flexGrow: 1 },
	header: { gap: Spacing.xs, marginBottom: Spacing.lg },
	title: { fontSize: 34, fontWeight: "800" },
	subtitle: { fontSize: 15 },
	link: { fontSize: 15, fontWeight: "600", paddingVertical: Spacing.xs },
	chips: { gap: Spacing.sm, paddingTop: Spacing.md },
});
