// Mirrors the web palette in frontend/src/styles.css (light and dark).

export const Colors = {
	light: {
		text: "#07070c",
		textSecondary: "#4a4a58",
		background: "#f2f2f5",
		surface: "#ffffff",
		border: "rgba(7, 7, 12, 0.14)",
		accent: "#0066ff",
		accentSoft: "rgba(0, 180, 255, 0.12)",
		onAccent: "#ffffff",
		highlight: "#e000d4",
		danger: "#d92d20",
	},
	dark: {
		text: "#f5f5fa",
		textSecondary: "#9a9ab0",
		background: "#050508",
		surface: "#0c0c14",
		border: "rgba(0, 240, 255, 0.18)",
		accent: "#00f0ff",
		accentSoft: "rgba(0, 240, 255, 0.12)",
		onAccent: "#050508",
		highlight: "#ff3df2",
		danger: "#ff6b5e",
	},
} as const;

export type ThemeColors = { [K in keyof typeof Colors.light]: string };

export const Spacing = {
	xs: 4,
	sm: 8,
	md: 12,
	lg: 16,
	xl: 24,
	xxl: 32,
} as const;

export const Radius = {
	sm: 8,
	md: 12,
	lg: 16,
	pill: 999,
} as const;
