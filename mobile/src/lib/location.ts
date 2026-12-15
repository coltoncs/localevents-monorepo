import { triangleSearchCenter } from "@localevents/shared";
import * as Location from "expo-location";
import { useCallback, useEffect, useState } from "react";

type Coords = { lat: number; lng: number };

/**
 * Where to search from: the device location when permission is granted and it
 * is inside the Triangle, otherwise the Triangle center (`fallback: true`).
 * Never prompts on its own; call `requestPermission` from a user action.
 */
export function useSearchCenter() {
	const [coords, setCoords] = useState<Coords | null>(null);
	const [permission, setPermission] =
		useState<Location.PermissionStatus | null>(null);

	const readPosition = useCallback(async () => {
		const last = await Location.getLastKnownPositionAsync();
		const position =
			last ??
			(await Location.getCurrentPositionAsync({
				accuracy: Location.Accuracy.Balanced,
			}));
		setCoords({
			lat: position.coords.latitude,
			lng: position.coords.longitude,
		});
	}, []);

	useEffect(() => {
		let cancelled = false;
		Location.getForegroundPermissionsAsync()
			.then(async ({ status }) => {
				if (cancelled) return;
				setPermission(status);
				if (status === Location.PermissionStatus.GRANTED) await readPosition();
			})
			.catch(() => {
				// Location unavailable (e.g. simulator without a location): keep the fallback.
			});
		return () => {
			cancelled = true;
		};
	}, [readPosition]);

	const requestPermission = useCallback(async () => {
		const { status } = await Location.requestForegroundPermissionsAsync();
		setPermission(status);
		if (status === Location.PermissionStatus.GRANTED) {
			await readPosition().catch(() => undefined);
		}
	}, [readPosition]);

	return { ...triangleSearchCenter(coords), permission, requestPermission };
}
