import { SafeAreaView } from "react-native-safe-area-context";
import { StateView } from "@/components/StateView";
import { useTheme } from "@/lib/theme";

// Placeholder: the native map (GET /api/events/map) lands in Phase 3.
export default function MapScreen() {
	const colors = useTheme();
	return (
		<SafeAreaView style={{ flex: 1, backgroundColor: colors.background }}>
			<StateView
				title="Map coming soon"
				message="Browse events on a map of the Triangle."
			/>
		</SafeAreaView>
	);
}
