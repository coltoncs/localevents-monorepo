import { useAuth } from "@clerk/expo";
import { useQuery } from "@tanstack/react-query";
import { router } from "expo-router";
import { FlatList, RefreshControl, StyleSheet, Text, View } from "react-native";
import { SafeAreaView } from "react-native-safe-area-context";
import { EventRow } from "@/components/EventRow";
import { StateView } from "@/components/StateView";
import { Spacing } from "@/constants/theme";
import { savedEventQueries } from "@/lib/api";
import { useTheme } from "@/lib/theme";

export default function SavedScreen() {
	const colors = useTheme();
	const { isLoaded, isSignedIn } = useAuth();
	const saved = useQuery({
		...savedEventQueries.list(),
		enabled: !!isSignedIn,
	});

	let body: React.ReactNode;
	if (!isLoaded) {
		body = <StateView loading />;
	} else if (!isSignedIn) {
		body = (
			<StateView
				title="Keep track of events"
				message="Sign in to save events and find them here, even offline."
				actionLabel="Sign in"
				onAction={() => router.navigate("/profile")}
			/>
		);
	} else {
		body = (
			<FlatList
				data={saved.data ?? []}
				keyExtractor={(e) => e.ID}
				renderItem={({ item }) => <EventRow event={item} />}
				ListHeaderComponent={
					<Text style={[styles.title, { color: colors.text }]}>Saved</Text>
				}
				ListEmptyComponent={
					saved.isPending ? (
						<StateView loading />
					) : saved.isError && !saved.data ? (
						<StateView
							title="Couldn't load saved events"
							actionLabel="Try again"
							onAction={() => saved.refetch()}
						/>
					) : (
						<StateView
							title="Nothing saved yet"
							message="Tap Save on an event to keep it here."
						/>
					)
				}
				contentContainerStyle={styles.list}
				ItemSeparatorComponent={() => <View style={{ height: Spacing.sm }} />}
				refreshControl={
					<RefreshControl
						refreshing={saved.isRefetching}
						onRefresh={() => {
							void saved.refetch();
						}}
						tintColor={colors.accent}
					/>
				}
			/>
		);
	}

	return (
		<SafeAreaView
			style={[styles.screen, { backgroundColor: colors.background }]}
			edges={["top"]}
		>
			{body}
		</SafeAreaView>
	);
}

const styles = StyleSheet.create({
	screen: { flex: 1 },
	list: { padding: Spacing.lg, flexGrow: 1 },
	title: { fontSize: 34, fontWeight: "800", marginBottom: Spacing.lg },
});
