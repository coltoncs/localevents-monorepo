# 919events Mobile App — Plan

Status: **Phases 1–2 done (shared package, app skeleton)** · Started 2026-12-15 · Last updated 2026-12-15

## 0. Decisions so far

| # | Decision | Effect on the plan |
| --- | --- | --- |
| D1 | **iOS ships first.** Android comes later. | Only an Apple Developer account and APNs are needed at launch. Android becomes its own phase (§8). The code stays cross-platform, so Android is a port rather than a rewrite. |
| D2 | **v1 is read-only.** The app does not create or edit content. | No event or venue authoring, no edit suggestions and no image uploads. Signed-in users can still do personal actions on their own account (see §5). |
| D3 | **Push replaces SMS.** Twilio isn't set up. | Push becomes the second digest channel next to email. The unused SMS path is retired in a separate cleanup (§6.1). |
| D4 | **The app covers the Triangle and is called "919events".** | The app defaults to the Triangle and hides Richmond (§6.8). The App Store name and identifiers are covered in §6.9. |
| D5 | **Places and Planner are removed from the product** (web and API) before mobile work starts. | The app is events-only: no Places or Planner tabs, no check-ins. |
| D6 | **No pnpm workspace.** `frontend/` and `mobile/` each keep their own lockfile and depend on `packages/shared` with `link:`. | The Cloudflare Workers build stays a plain `pnpm install` in `frontend/`, and Expo's `nodeLinker: hoisted` (in `mobile/pnpm-workspace.yaml`) only applies to `mobile/` (§3). |

## 1. Goal

Ship a native iOS app, 919events, for discovering events in the
Triangle (Raleigh, Durham, Cary, Chapel Hill). It should cover the core
"discover → save → go" loop better than the mobile web site does, mainly
through push notifications, native maps, location, calendar and share. The Go
API stays the single backend, and as much client logic as practical is shared
with the web frontend.

### Non-goals for v1

- Android (it gets its own phase after the iOS launch).
- Creating or editing any shared content: event or venue authoring, edit suggestions, image uploads.
- Admin tools (`/admin/*`): stay web-only.
- Paid features and donations (Clerk `PricingTable`, `feature_events`): no purchase or donate UI in the app (see §6.6).
- The AI event chat (Cloudflare Agents): planned for a later phase.
- Regions outside the Triangle (Richmond stays web-only for now).

## 2. Recommended approach: Expo (React Native) + shared TS package

| Option | Pros | Cons |
| --- | --- | --- |
| **Expo / React Native** (recommended) | Truly native UI and maps; first-class push, location, calendar and deep links; same language and same React Query hooks as web; EAS handles builds, store submission and OTA updates; Android later from the same codebase | A second UI layer to build, because web components (Tailwind DOM, Radix, GSAP, Tiptap) don't carry over |
| Capacitor wrapper around the web app | Fastest to ship; reuses all UI | The web app is SSR on Workers, so it would need a separate static build or a remote-URL shell. Apple guideline 4.2 risk for "repackaged website" apps. Mapbox GL JS in a WebView is janky. Push and deep links still need native plumbing |
| Better PWA only | Near-zero cost; a manifest already exists | No App Store presence; iOS web push is limited (home-screen installs only); no background location or calendar |

**Why Expo:** the expensive-to-rewrite parts (the API client, types, query keys
and React Query `queryOptions`) are plain TypeScript and port directly. The
parts that don't port (layout, styling, maps) would need native replacements to
feel good anyway. Because the app is iOS-first (D1), the cross-platform part
matters less at launch, but it keeps Android cheap later. Doing the PWA polish
in parallel is cheap and still worthwhile for users who never install the app.

## 3. Repository layout

Built in Phases 1–2 (D6):

```
.
├── packages/
│   └── shared/                # @localevents/shared: platform-agnostic TS, no runtime deps
│       └── src/
│           ├── api.ts         # configureApi({ baseUrl, getToken, headers }), apiClient, ApiError
│           ├── types.ts       # moved from frontend/src/lib/types.ts
│           ├── query-keys.ts  # moved from frontend/src/lib/query-keys.ts
│           ├── queries.ts     # { queryKey, queryFn, ... } definitions per endpoint
│           ├── mutations.ts   # save/unsave, profile, notification prefs, event views
│           ├── params.ts      # URL params for list/map/featured/recommendations
│           ├── regions.ts     # Triangle cities, center/radius, location fallback (§6.8)
│           └── date-utils.ts, price.ts, geo.ts
├── frontend/                  # "@localevents/shared": "link:../packages/shared"
├── mobile/                    # Expo app, same link: dependency
└── server/
```

### How the apps consume it

- `shared` has **no runtime dependencies**, not even React or React Query. Its
  query definitions are plain `{ queryKey, queryFn, enabled?, staleTime? }`
  objects that each app passes to its own `queryOptions()`/`useQuery`. That
  sidesteps the React version split (web on React 19.2, Expo SDK 58 pins
  19.3.0) and avoids a second copy of React Query.
- Each app configures the client once in its own `lib/api.ts` and re-exports
  the request functions; import those from `#/lib/api` (web) or `@/lib/api`
  (mobile), never from the package directly, so configuration always runs
  first. Types and pure helpers can be imported from `@localevents/shared`.
- Web: `configureApi({ baseUrl: VITE_API_URL })`, token from `ClerkTokenProvider`.
- Mobile: `configureApi({ baseUrl: EXPO_PUBLIC_API_URL, headers: { "X-Client": "ios/<version>" } })`, token from Clerk via `ClerkTokenBridge`.
- `link:` instead of a workspace: neither lockfile mentions the other app,
  and Metro needs `watchFolders` to include `../packages/shared` (in
  `mobile/metro.config.js`) because `@expo/metro-config` only auto-detects
  real workspace packages.
- Files that touch `window`/`document` stay web-only: `analytics.ts`, `ics.ts`,
  `mapUtils.ts`, `horizontal-loop.ts`, `tiptap-utils.ts`, `storage.ts`.
- Tests: `cd packages/shared && pnpm test` (Vitest). CI for the package is
  still to do.

## 4. Mobile stack

| Concern | Choice |
| --- | --- |
| Framework | Expo SDK 58 (React Native 0.88, React 19.3), **dev builds** (not Expo Go: native modules) |
| Routing | `expo-router` with native tabs (`expo-router/native-tabs`, SF Symbols icons); file-based, gives deep links for free |
| Data | `@tanstack/react-query` + `@localevents/shared`; persisted with `@tanstack/query-async-storage-persister` + AsyncStorage (built in Phase 2; MMKV is an option if it gets slow) |
| Auth | `@clerk/expo` (Core 3; `@clerk/clerk-expo` is deprecated) + `expo-secure-store` token cache. Native Sign in with Apple, and Clerk's hosted pages (`useHostedAuth`) for email and any other enabled method |
| Styling | `StyleSheet` with theme tokens mirroring the web palette (`src/constants/theme.ts`), light/dark via `useColorScheme`. NativeWind can still be added if the screen count grows |
| Maps | `@rnmapbox/maps` (same Mapbox account; iOS needs a secret downloads token at build time) |
| Location | `expo-location` (foreground only in v1) |
| Push | `expo-notifications` + Expo Push Service (APNs at launch; FCM is added when Android ships) |
| Calendar | `expo-calendar` (replaces the `.ics` download) |
| Share | RN `Share` API + universal links |
| Images | `expo-image` (display and caching only; no uploads in v1) |
| HTML descriptions | `react-native-render-html` for Tiptap-authored event descriptions |
| Animations | `react-native-reanimated` (GSAP doesn't run in RN) |
| Analytics | Firebase Analytics (GA4-compatible, so event names from `analytics.ts` can be reused) or PostHog. Decide in Phase 0 |
| Errors | Sentry (`@sentry/react-native`) |
| E2E tests | Maestro flows on the iOS simulator in CI (EAS or a macOS runner) |
| Build/release | EAS Build, EAS Submit (TestFlight → App Store), EAS Update (OTA JS updates) |

## 5. v1 feature scope (read-only)

"Read-only" means the app never creates or edits content that other users see.
Signed-in users can still change their own account:

- **In:** save and unsave events, notification preferences (email digest + push), category and location preferences, recording event views for recommendations, and account deletion (required by App Review).
- **Out:** event and venue create/edit, edit suggestions, author applications, image uploads, admin actions.

| Screen (tab) | Web equivalent | API |
| --- | --- | --- |
| **Discover** (tab): list + filters, Triangle city chips, featured carousel, recommendations | `routes/index.tsx`, `events/index.tsx`, `events/in/$city` | `GET /events`, `/events/featured`, `/me/recommendations` |
| **Map** (tab) | `FullscreenMap`, `EventMap` | `GET /events/map` |
| Event detail: save, share, add to calendar, ticket link, series | `events/$eventId/index.tsx` | `GET /events/{id}`, `/save-count`, `/series/{id}`, `POST/DELETE /me/saved/{id}`, `POST /me/event-views/{id}` |
| **Saved** (tab): saved events, usable offline | `saved.tsx` | `GET /me/saved` |
| **Profile** (tab): notification settings, sign out, delete account | `profile.tsx`, `settings.tsx` | `/me`, `/me/notifications`, `/me/devices` (new) |
| Onboarding: location permission, categories, push opt-in | `welcome.tsx` | `PUT /me`, `PUT /me/notifications` |

Browsing works signed out, the same as on web (the endpoints use optional
auth). Signing in is only needed for save, notifications and
personalised recommendations.

## 6. Backend and infrastructure changes

### 6.1 Push notifications (replaces SMS)

- Migration `040_device_tokens` (038 and 039 were used by the Places/Planner removal): `device_tokens(id, user_id FK, expo_push_token UNIQUE, platform, app_version, created_at, last_seen_at, disabled_at)`.
- Endpoints (authenticated): `POST /api/me/devices` (upsert token), `DELETE /api/me/devices/{token}`.
- `internal/notifier/push.go`: an Expo Push API sender with batches of 100, receipt polling, and token pruning on `DeviceNotRegistered`.
- Add `push_enabled` to notification preferences, next to `email_enabled`
  (migration plus `/me/notifications` handler and the shared types). The digest
  runner sends email and push in place of email and SMS.
- First uses: the weekly digest as a push summary that deep-links into the app,
  and "a saved event is tomorrow" reminders (new cron).
- Record sends in the notification log the same way email is recorded today.

**SMS retirement (separate cleanup PR, not blocking the app):** Twilio is not
configured, so the SMS path is dead code. Remove `internal/notifier/sms.go`,
the `POST /api/sms/incoming` webhook (`sms_webhook.go`), the `TWILIO_*`
config, the SMS toggles and phone input in the web settings
(`react-phone-number-input`), and add a migration that drops `sms_enabled`,
`sms_unsubscribe_token` and `phone_number` once nothing reads them. Update
`CLAUDE.md`, which still describes SMS digests.

### 6.2 Universal links

- Serve `/.well-known/apple-app-site-association` from the Worker (`frontend/public/.well-known/`, with `Content-Type: application/json`). Android's `assetlinks.json` is added in the Android phase.
- Link paths: `/events*` (list, city pages and event detail).
- Digest emails and share links keep pointing at web URLs. They open the app when it is installed and the website otherwise.

### 6.3 Auth

- No server changes needed. `middleware/auth.go` already verifies Clerk session JWTs from `Authorization: Bearer`, which is what the app sends (via the shared client's token getter).
- In the Clerk dashboard, add the iOS bundle ID and redirect URLs, and enable Sign in with Apple (required by App Store guideline 4.8 when any third-party sign-in is offered).
- Account deletion in the app (guideline 5.1.1): either add `DELETE /api/me` (deletes the Clerk user and local rows) or use Clerk's delete-user flow from the client.

### 6.4 API compatibility

Mobile clients lag behind web deploys, so the API needs to be treated as versioned:

- Changes must be additive only: no removing or renaming JSON fields that the app reads.
- The app sends `X-Client: ios/1.2.0` (done in `mobile/src/lib/api.ts`). Native requests aren't subject to CORS; add it to the CORS `AllowedHeaders` only if Expo web is ever used.
- `GET /api/app-config` returns `{ minSupportedVersion, latestVersion, featureFlags }` so the server can force an upgrade.
- Add Go handler tests that pin response shapes for the endpoints the app uses.

### 6.5 Rate limiting

`middleware.RateLimit` is per IP. Mobile carriers use CGNAT, so many users can
share one IP and hit the anonymous `/suggestions` limit together.
For authenticated requests, key the limit by Clerk user ID instead of IP.

### 6.6 Payments and donations

Apple's rules on selling digital features (`feature_events`) outside in-app
purchase, and on donations from apps that aren't from registered nonprofits,
changed recently, notably for the US storefront. Featuring is an author action,
so it is out of scope for a read-only v1 anyway. For v1:

- Don't show a purchase, donate or "feature this event" UI in the app.
- Re-check the current App Store policy before adding paid flows later. The
  options are an external purchase link (where allowed) or StoreKit through
  RevenueCat, synced to Clerk entitlements by webhook.

### 6.7 Anonymous digest signup

`POST /api/subscribe` requires Turnstile. In the app, have users sign in to get
the digest (`/me/notifications`), which avoids Turnstile entirely, or offer
push instead.

### 6.8 Triangle-only region

The data covers more than the Triangle: `landingCities.ts` includes Richmond,
and the Visit Richmond scraper feeds events from there. The API is radius-based
(`lat`, `lng`, `radius`), so the app can stay Triangle-focused without server
changes:

- `packages/shared/regions.ts` defines the Triangle cities (Raleigh, Durham,
  Cary, Chapel Hill), a default center, and a radius that covers all of them.
  The web `landingCities.ts` can import it too.
- If the device location is inside the Triangle, use it. Otherwise (or when
  permission is denied) fall back to the Triangle center with a short "showing
  events in the Triangle" note. This stops users elsewhere from seeing an empty
  list or Richmond results.
- The Discover screen gets city chips for those four cities in place of the web's city landing pages.
- Optional later: a server-side `region=triangle` filter, if a radius proves too coarse at the edges.

### 6.9 Naming and identifiers

- **App Store name:** "919events". Names must be unique on the App Store, so
  reserve it in App Store Connect (create the app record) in Phase 0. Fallback:
  "919events: Triangle Events" (30-character limit). Use the subtitle for
  "Events in Raleigh, Durham & Chapel Hill".
- **Bundle ID:** this is permanent once the app is live. Avoid a segment that
  starts with a digit (for example `com.919events.app`). iOS accepts it, but
  Android package names don't, and using the same ID on both platforms keeps
  Clerk, Expo and analytics setup simple. Suggested: `com.events919.app`.
- **Custom URL scheme:** schemes must start with a letter, so use `events919://`.
  Universal links on the real domain are the primary mechanism anyway.
- **Branding:** the web app currently shows "919Events" in some places (for
  example `manifest.json`). Settle on one capitalisation ("919events") across
  web, app and store listing.

## 7. Deferred phases (post-v1)

1. **Android**: Play Console account ($25), FCM credentials for Expo push,
   `assetlinks.json`, Material-appropriate tweaks, Play data safety form and
   internal testing track. Most of the code is shared.
2. **Contributor features**: edit suggestions, then author tools (event
   create/edit with a structured form plus `@10play/tentap-editor`, which is
   Tiptap-based so its HTML output stays compatible with web) and image uploads
   through the existing `/api/images/presign` → R2 → `/confirm` flow.
3. **AI chat**: the `EventChatAgent` Durable Object is reached over WebSocket at
   `/agents/*` on the Worker. Test whether `agents/react`'s `useAgentChat` works
   in RN; otherwise write a thin WebSocket client. Same backend, no changes.
4. **Paid featuring and donations** (§6.6).
5. **Widgets and Live Activities**: "this weekend in the Triangle", a countdown for a saved event.
6. **Background location**: "a saved event is starting near you". This brings
   a heavy privacy and review burden, so only do it if there is demand.

## 8. Phased roadmap

| Phase | Scope | Rough size |
| --- | --- | --- |
| **0. Decisions and accounts** | Apple Developer Program ($99/yr); reserve the "919events" name and bundle ID in App Store Connect; Expo/EAS org; APNs key; Mapbox mobile tokens; Clerk native config with Sign in with Apple; pick analytics | days |
| **1. Shared package** ✅ | Extract `packages/shared` (including `regions.ts`); web consumes it via `link:` (D6). No web behaviour change. Still to do: CI running `biome check` + `vitest` for the package | ~1 week |
| **2. App skeleton** ✅ (code) | Done: Expo app with native tabs, theming (light/dark), Clerk sign-in, API config, React Query + persistence, EAS profiles, Discover list with city chips, event detail with save/tickets/share. Still to do (needs accounts from Phase 0): Clerk native app config, Sentry DSN, first EAS dev build on a simulator, internal TestFlight | ~1 week |
| **3. Core browse** | Discover list + filters + Triangle city chips, event detail, Map tab with `@rnmapbox/maps`, location permission with Triangle fallback, save/unsave, share, add to calendar | 2–3 weeks |
| **4. Saved + Profile** | Saved tab with offline cache, Profile (notification settings, account deletion), onboarding | ~1 week |
| **5. Push + universal links** | Server: device tokens, push sender, `push_enabled` preference, reminder cron. Client: permission flow, token registration, notification → screen routing. AASA on the Worker | 1–2 weeks |
| **6. Polish and launch** | Accessibility (VoiceOver, Dynamic Type), offline/empty/error states, App Store listing (screenshots, privacy nutrition label), privacy policy update, external TestFlight beta, App Review | 1–2 weeks |
| Side track | SMS retirement cleanup (§6.1). Independent; can land any time | 1–2 days |
| **7. Android** | §7 item 1 | 1–2 weeks |
| 8+ | Remaining deferred items (§7) | — |

That is roughly **6–9 weeks** to the iOS App Store launch for one developer,
assuming Claude-assisted implementation and no major App Review surprises.
Dropping Android and all content creation from v1, then removing Places and
Planner, is what brings it down from the earlier 8–11 week estimate.

## 9. Risks

- **App Review**: guideline 4.2 (minimum functionality: native maps, push, calendar and offline saved events are the answer), 4.8 (Sign in with Apple), 5.1.1 (in-app account deletion) and payments (§6.6).
- **Name availability**: "919events" may already be taken on the App Store. Check in Phase 0.
- **API drift** breaking older installed versions (mitigated by §6.4).
- **Mapbox costs**: native SDK pricing is per monthly active user, unlike GL JS map loads. Check the Mapbox mobile pricing tier.
- **Monorepo tooling**: resolved by D6. The apps install independently and share code through `link:`, so Expo's hoisted layout and the Cloudflare build don't interact.
- **Building iOS without a Mac**: EAS Build compiles in the cloud, but simulator testing and Maestro runs need macOS (a local Mac, a macOS CI runner, or EAS's hosted options).
- **Scraped content images**: some third-party hosts are slow or block hotlinking. Prefer the R2 mirrors that `internal/storage` already creates.

## 10. Open questions

Resolved: platforms (D1), authoring (D2), SMS (D3), region and name (D4), scope trim (D5).

Still open:

1. **Analytics:** Firebase/GA4 for continuity with the web dashboards, or something else?
2. **Domain and bundle ID:** which production domain should universal links
   use, and is `com.events919.app` acceptable as the permanent bundle ID?
3. **Apple Developer enrolment:** as an individual or as an organisation? An
   organisation needs a D-U-N-S number, which can take a week or more. It also
   decides whether the store shows a personal name or a company name as the seller.
