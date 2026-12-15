import { NativeTabs } from "expo-router/native-tabs";
import { useTheme } from "@/lib/theme";

export default function TabsLayout() {
	const colors = useTheme();
	return (
		<NativeTabs tintColor={colors.accent}>
			<NativeTabs.Trigger name="index">
				<NativeTabs.Trigger.Label>Discover</NativeTabs.Trigger.Label>
				<NativeTabs.Trigger.Icon
					sf={{ default: "sparkles", selected: "sparkles" }}
				/>
			</NativeTabs.Trigger>
			<NativeTabs.Trigger name="map">
				<NativeTabs.Trigger.Label>Map</NativeTabs.Trigger.Label>
				<NativeTabs.Trigger.Icon
					sf={{ default: "map", selected: "map.fill" }}
				/>
			</NativeTabs.Trigger>
			<NativeTabs.Trigger name="saved">
				<NativeTabs.Trigger.Label>Saved</NativeTabs.Trigger.Label>
				<NativeTabs.Trigger.Icon
					sf={{ default: "bookmark", selected: "bookmark.fill" }}
				/>
			</NativeTabs.Trigger>
			<NativeTabs.Trigger name="profile">
				<NativeTabs.Trigger.Label>Profile</NativeTabs.Trigger.Label>
				<NativeTabs.Trigger.Icon
					sf={{
						default: "person.crop.circle",
						selected: "person.crop.circle.fill",
					}}
				/>
			</NativeTabs.Trigger>
		</NativeTabs>
	);
}
