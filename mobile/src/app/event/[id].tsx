import { useAuth } from "@clerk/expo";
import { formatEventTime, formatPrice, queryKeys } from "@localevents/shared";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { Image } from "expo-image";
import { router, Stack, useLocalSearchParams } from "expo-router";
import * as WebBrowser from "expo-web-browser";
import { ScrollView, Share, StyleSheet, Text, View } from "react-native";
import { Button } from "@/components/Button";
import { StateView } from "@/components/StateView";
import { Radius, Spacing } from "@/constants/theme";
import {
	eventQueries,
	savedEventQueries,
	saveEvent,
	unsaveEvent,
} from "@/lib/api";
import { useTheme } from "@/lib/theme";

const WEB_URL = "https://919events.com";

/** Tiptap descriptions are HTML; show plain text until Phase 3 renders it. */
function htmlToText(html: string): string {
	return html
		.replace(/<\/(p|div|h[1-6]|li)>|<br\s*\/?>/gi, "\n")
		.replace(/<[^>]+>/g, "")
		.replace(/&nbsp;/g, " ")
		.replace(/&amp;/g, "&")
		.replace(/&lt;/g, "<")
		.replace(/&gt;/g, ">")
		.replace(/&#39;|&apos;/g, "'")
		.replace(/&quot;/g, '"')
		.replace(/\n{3,}/g, "\n\n")
		.trim();
}

function SaveButton({ eventId }: { eventId: string }) {
	const { isSignedIn } = useAuth();
	const queryClient = useQueryClient();
	const saved = useQuery({
		...savedEventQueries.list(),
		enabled: !!isSignedIn,
	});
	const isSaved = !!saved.data?.some((e) => e.ID === eventId);

	const toggle = useMutation({
		mutationFn: async () => {
			if (isSaved) await unsaveEvent(eventId);
			else await saveEvent(eventId);
		},
		onSettled: () => {
			queryClient.invalidateQueries({ queryKey: queryKeys.savedEvents.all });
			queryClient.invalidateQueries({
				queryKey: queryKeys.saveCounts.detail(eventId),
			});
		},
	});

	if (!isSignedIn) {
		return (
			<Button
				label="Sign in to save"
				variant="secondary"
				onPress={() => router.navigate("/profile")}
			/>
		);
	}
	return (
		<Button
			label={isSaved ? "Saved" : "Save"}
			variant={isSaved ? "secondary" : "primary"}
			onPress={() => toggle.mutate()}
			disabled={toggle.isPending || saved.isPending}
		/>
	);
}

export default function EventScreen() {
	const colors = useTheme();
	const { id } = useLocalSearchParams<{ id: string }>();
	const event = useQuery(eventQueries.detail(id));

	if (event.isPending) return <StateView loading />;
	if (event.isError || !event.data) {
		return (
			<StateView
				title="Couldn't load this event"
				actionLabel="Try again"
				onAction={() => event.refetch()}
			/>
		);
	}

	const e = event.data;
	const place = [e.VenueName, e.Address, e.City].filter(Boolean).join(", ");
	const price = formatPrice(e);
	const description = e.Description ? htmlToText(e.Description) : "";
	const webUrl = `${WEB_URL}/events/${e.ID}`;

	return (
		<ScrollView
			style={{ backgroundColor: colors.background }}
			contentContainerStyle={styles.content}
		>
			<Stack.Screen options={{ title: e.Title }} />
			{e.ImageUrl ? (
				<Image
					source={{ uri: e.ImageUrl }}
					style={styles.image}
					contentFit="cover"
					accessibilityIgnoresInvertColors
				/>
			) : null}
			<Text style={[styles.when, { color: colors.accent }]}>
				{formatEventTime(e)}
			</Text>
			<Text style={[styles.title, { color: colors.text }]}>{e.Title}</Text>
			{place ? (
				<Text style={[styles.meta, { color: colors.textSecondary }]}>
					{place}
				</Text>
			) : null}
			{price ? (
				<Text style={[styles.meta, { color: colors.textSecondary }]}>
					{price}
				</Text>
			) : null}

			<View style={styles.actions}>
				<SaveButton eventId={e.ID} />
				{e.TicketUrl ? (
					<Button
						label="Get tickets"
						variant="secondary"
						onPress={() => WebBrowser.openBrowserAsync(e.TicketUrl as string)}
					/>
				) : null}
				<Button
					label="Share"
					variant="secondary"
					onPress={() => Share.share({ message: `${e.Title}\n${webUrl}` })}
				/>
			</View>

			{description ? (
				<Text style={[styles.description, { color: colors.text }]}>
					{description}
				</Text>
			) : null}
		</ScrollView>
	);
}

const styles = StyleSheet.create({
	content: { padding: Spacing.lg, gap: Spacing.sm },
	image: {
		width: "100%",
		aspectRatio: 16 / 9,
		borderRadius: Radius.lg,
		marginBottom: Spacing.sm,
	},
	when: { fontSize: 15, fontWeight: "600" },
	title: { fontSize: 26, fontWeight: "800" },
	meta: { fontSize: 15 },
	actions: { gap: Spacing.sm, marginVertical: Spacing.lg },
	description: { fontSize: 16, lineHeight: 23 },
});
