# 919events (iOS app)

Expo (SDK 58) + Expo Router app for browsing Triangle events. v1 is read-only;
see [`docs/mobile-app-plan.md`](../docs/mobile-app-plan.md) for scope and phases.

Data access comes from [`@localevents/shared`](../packages/shared), the same
API client, types and query definitions the web frontend uses. It is linked
with `link:../packages/shared`, and `metro.config.js` adds it to Metro's
watch folders.

## Setup

```bash
cd mobile
pnpm install
cp .env.example .env.local   # then fill in the Clerk publishable key
```

`pnpm-workspace.yaml` holds the pnpm settings: `nodeLinker: hoisted` (React
Native tooling expects a flat `node_modules`) and which dependency build
scripts may run. pnpm 11+ ignores these if they're put in `.npmrc`.

pnpm 11+ also refuses packages published less than a day ago
(`minimumReleaseAge`). When the lockfile has just been updated to brand-new
releases, install once with `pnpm install --minimum-release-age=0`, or wait a
day.

## Run

The app uses native modules (Sign in with Apple, secure store, location), so it
runs in a development build rather than Expo Go:

```bash
eas build --profile development --platform ios   # simulator build, once per native change
pnpm start                                        # then open it in the dev build
```

Building locally with `npx expo run:ios` also works on a Mac with Xcode.

## Checks

```bash
pnpm typecheck
pnpm check          # Biome
pnpm export:ios     # bundles the JS for iOS without a Mac
```

## Layout

- `src/app/`: routes. `(tabs)/` holds Discover, Map, Saved and Profile;
  `event/[id].tsx` is event detail.
- `src/lib/api.ts`: configures the shared client (base URL, `X-Client`
  header). Import request functions from `@/lib/api`.
- `src/lib/auth.tsx`: passes Clerk's session token to the API client and
  clears per-user cache on sign-in or sign-out.
- `src/lib/query-client.ts`: React Query, persisted to AsyncStorage.
- `src/lib/location.ts`: device location with the Triangle fallback.
