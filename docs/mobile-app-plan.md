# 919Events Mobile App — Plan

Status: **Draft / for discussion** · Started 2026-12-15

## 1. Goal

Ship native iOS and Android apps for 919Events that cover the core
"discover → save → go" loop better than the mobile web site does, mainly
through push notifications, native maps, location, calendar and share. The Go
API stays the single backend, and as much client logic as practical is shared
with the web frontend.

### Non-goals for v1

- Admin tools (`/admin/*`): stay web-only.
- Event and place authoring with the Tiptap rich-text editor: stays web-only for v1 (see §7).
- Paid features and donations (Clerk `PricingTable`, `feature_events`): no in-app purchase flow in v1 (see §6.6).
- The AI event chat (Cloudflare Agents): planned for a later phase.

## 2. Recommended approach: Expo (React Native) + shared TS package

| Option | Pros | Cons |
| --- | --- | --- |
| **Expo / React Native** (recommended) | Truly native UI and maps; first-class push, location, calendar and deep links; same language and same React Query hooks as web; EAS handles builds, store submission and OTA updates | A second UI layer to build, because web components (Tailwind DOM, Radix, GSAP, Tiptap) don't carry over |
| Capacitor wrapper around the web app | Fastest to ship; reuses all UI | The web app is SSR on Workers, so it would need a separate static build or a remote-URL shell. Apple guideline 4.2 risk for "repackaged website" apps. Mapbox GL JS in a WebView is janky. Push and deep links still need native plumbing |
| Better PWA only | Near-zero cost; a manifest already exists | No App Store presence; iOS web push is limited (home-screen installs only); no background location or calendar |

**Why Expo:** the expensive-to-rewrite parts (the API client, types, query keys
and React Query `queryOptions`) are plain TypeScript and port directly. The
parts that don't port (layout, styling, maps) would need native replacements to
feel good anyway. Doing the PWA polish in parallel is cheap and still
worthwhile for users who never install the app.

## 3. Repository layout

Turn the repo into a pnpm workspace (there is no root `package.json` today):

```
.
├── pnpm-workspace.yaml        # frontend, mobile, packages/*
├── packages/
│   └── shared/                # @localevents/shared — platform-agnostic TS
│       ├── api.ts             # apiClient + setTokenGetter + ApiError (base URL injected)
│       ├── types.ts           # moved from frontend/src/lib/types.ts
│       ├── query-keys.ts      # moved from frontend/src/lib/query-keys.ts
│       ├── queries/           # queryOptions + mutation fns from frontend/src/lib/hooks/*
│       ├── date-utils.ts, price.ts, geo.ts
│       └── storage.ts         # interface; web = localStorage, mobile = MMKV/SecureStore
├── frontend/                  # imports @localevents/shared
├── mobile/                    # NEW: Expo app (expo-router)
└── server/
```

### Extraction notes (from the current code)

- `src/lib/api.ts` is already almost portable. The only web-specific piece is
  `resolveUrl()` reading `import.meta.env` / `process.env`. Make the base URL a
  `configureApi({ baseUrl })` call instead.
- `src/lib/hooks/*` (about 1,000 lines) are thin `useQuery`/`useMutation`
  wrappers over `apiClient` + `queryKeys`. Move the `queryOptions` builders and
  mutation functions into `shared`. Keep the tiny `useX` hooks in each app if
  they touch platform APIs; otherwise share them too.
- Files that touch `window`/`document` and stay app-specific: `analytics.ts`
  (GA4/Meta Pixel), `ics.ts`, `mapUtils.ts`, `horizontal-loop.ts`,
  `tiptap-utils.ts`, `storage.ts` (keep the interface, give each platform its
  own implementation).
- Pin `react` and `@tanstack/react-query` as **peer** deps of `shared`. React
  Native pins its own React version, so `frontend` and `mobile` must agree on a
  compatible React 19.x.
- Expo with pnpm may need `node-linker=hoisted` (or Expo's monorepo
  configuration) in `.npmrc`. Check this during the spike so Cloudflare
  `wrangler deploy` from `frontend/` still works.

Do this extraction first, as its own PR, with no behaviour change on web.

## 4. Mobile stack

| Concern | Choice |
| --- | --- |
| Framework | Expo SDK (latest), **dev builds** (not Expo Go, because of Mapbox) |
| Routing | `expo-router` (file-based, similar to TanStack Router; gives deep links for free) |
| Data | `@tanstack/react-query` + `@localevents/shared`; persist cache with `@tanstack/query-async-storage-persister` (MMKV) for offline saved events |
| Auth | `@clerk/clerk-expo` + `expo-secure-store` token cache, with native Apple/Google sign-in |
| Styling | NativeWind (Tailwind classes, so the team's Tailwind vocabulary and theme tokens carry over), light/dark via `useColorScheme` |
| Maps | `@rnmapbox/maps` (same Mapbox account; iOS needs a secret downloads token at build time) |
| Location | `expo-location` (foreground only in v1) |
| Push | `expo-notifications` + Expo Push Service (wraps APNs/FCM) |
| Calendar | `expo-calendar` (replaces the `.ics` download) |
| Share | RN `Share` API + universal links |
| Images | `expo-image` (caching), `expo-image-picker` for uploads via the existing `/api/images/presign` → R2 → `/confirm` flow |
| HTML descriptions | `react-native-render-html` for Tiptap-authored event descriptions |
| Animations | `react-native-reanimated` (GSAP doesn't run in RN) |
| Analytics | Firebase Analytics (GA4-compatible, so event names from `analytics.ts` can be reused) or PostHog. Decide in Phase 0 |
| Errors | Sentry (`@sentry/react-native`) |
| E2E tests | Maestro flows in CI |
| Build/release | EAS Build, EAS Submit, EAS Update (OTA JS updates) |

## 5. v1 feature scope

Mapped to existing web routes and endpoints:

| Screen (tab) | Web equivalent | API |
| --- | --- | --- |
| **Discover** (tab): list + filters, featured carousel, recommendations | `routes/index.tsx`, `events/index.tsx`, `events/in/$city` | `GET /events`, `/events/featured`, `/me/recommendations` |
| **Map** (tab) | `FullscreenMap`, `EventMap` | `GET /events/map` |
| Event detail: save, share, add to calendar, ticket link, series, nearby places | `events/$eventId/index.tsx` | `GET /events/{id}`, `/save-count`, `/series/{id}`, `POST/DELETE /me/saved/{id}`, `POST /me/event-views/{id}` |
| **Places** (tab): food and drinks list, detail, check-in | `places/`, `place/$placeId`, `food/`, `drinks/` | `GET /places`, `/places/{id}`, `POST /places/{id}/checkins` |
| **Planner** (tab): build a day itinerary, share | `planner.tsx`, `plan.$token.tsx` | `GET /planner/compute`, `POST /planner/share`, `GET /planner/shared/{token}`, `GET /me/planner` |
| **Profile** (tab): saved, check-ins, notification settings, sign out | `profile.tsx`, `saved.tsx`, `settings.tsx` | `/me`, `/me/saved`, `/me/place-checkins`, `/me/notifications` |
| Suggest an edit (simple form) | `SuggestEventEditModal` etc. | `POST /suggestions` |
| Onboarding: location permission, categories, push opt-in | `welcome.tsx` | `PUT /me` |

## 6. Backend and infrastructure changes

### 6.1 Push notifications (the main new server work)

- Migration `038_device_tokens`: `device_tokens(id, user_id FK, expo_push_token UNIQUE, platform, app_version, created_at, last_seen_at, disabled_at)`.
- Endpoints (authenticated): `POST /api/me/devices` (upsert token), `DELETE /api/me/devices/{token}`.
- `internal/notifier/push.go`: an Expo Push API sender with batches of 100, receipt polling, and token pruning on `DeviceNotRegistered`.
- Add a `push` channel to notification preferences, next to email and SMS
  (migration plus `/me/notifications` handler and the shared types).
- First uses: the weekly digest as a push summary that deep-links into the app,
  "a saved event is tomorrow" reminders (new cron), and planner-ready alerts.
- Record sends in the notification log the same way email and SMS are recorded today.

### 6.2 Deep links / universal links

- Serve `/.well-known/apple-app-site-association` and `/.well-known/assetlinks.json` from the Worker (`frontend/public/.well-known/`, with the right `Content-Type`).
- Link paths: `/events/*`, `/place/*`, `/plan/*`, `/places*`, `/planner`.
- Digest emails and share links keep pointing at web URLs. They open the app when it is installed and the website otherwise.

### 6.3 Auth

- No server changes needed. `middleware/auth.go` already verifies Clerk session JWTs from `Authorization: Bearer`, which is what `clerk-expo` sends.
- Add the native bundle IDs and redirect URLs in the Clerk dashboard, and enable Sign in with Apple (required by App Store guideline 4.8 if Google sign-in is offered).

### 6.4 API compatibility

Mobile clients lag behind web deploys, so the API needs to be treated as versioned:

- Changes must be additive only: no removing or renaming JSON fields that the app reads.
- The app sends `X-Client: ios/1.2.0` (add it to the CORS `AllowedHeaders` too, for Expo web dev).
- `GET /api/app-config` returns `{ minSupportedVersion, latestVersion, featureFlags }` so the server can force an upgrade.
- Add Go handler tests that pin response shapes for the endpoints the app uses.

### 6.5 Rate limiting

`middleware.RateLimit` is per IP. Mobile carriers use CGNAT, so many users can
share one IP and hit `/suggestions`, `/planner/compute` and `/planner/share`
limits together. For authenticated requests, key the limit by Clerk user ID
instead of IP.

### 6.6 Payments and donations

Apple and Google have rules about selling digital features (`feature_events`)
outside in-app purchase, and about donations from apps that aren't from
registered nonprofits. These rules changed recently, notably for the US
storefront. For v1:

- Show entitlement *state* only (from the Clerk `has({ feature })` check). Don't show a purchase or donate UI in the app.
- Re-check the current App Store and Play policies before adding paid flows.
  The options are an external purchase link (where allowed) or StoreKit/Play
  Billing through RevenueCat, synced to Clerk entitlements by webhook.

### 6.7 Anonymous digest signup

`POST /api/subscribe` requires Turnstile. In the app, have users sign in to get
the digest (`/me/notifications`), which avoids Turnstile entirely, or offer push
instead.

## 7. Deferred phases (post-v1)

1. **Author tools**: event creation and editing. Use a structured form
   (title, venue picker, dates, image, categories) and a lightweight rich-text
   editor such as `@10play/tentap-editor` (Tiptap-based, so its HTML output
   stays compatible with web), or keep descriptions plain text on mobile.
2. **AI chat**: the `EventChatAgent` Durable Object is reached over WebSocket at
   `/agents/*` on the Worker. Test whether `agents/react`'s `useAgentChat` works
   in RN; otherwise write a thin WebSocket client. Same backend, no changes.
3. **Paid featuring and donations** (§6.6).
4. **Widgets and Live Activities**: "this weekend near you", a countdown for a saved event.
5. **Background location**: "you're near a place you saved". This brings a
   heavy privacy and review burden, so only do it if there is demand.

## 8. Phased roadmap

| Phase | Scope | Rough size |
| --- | --- | --- |
| **0. Decisions and accounts** | Confirm the open questions (§10). Apple Developer ($99/yr) and Google Play ($25) accounts, bundle IDs, Expo/EAS org, Mapbox mobile tokens, Clerk native config | days |
| **1. Shared package** | pnpm workspace; extract `packages/shared`; web consumes it; CI runs `biome check` + `vitest` for all packages. No web behaviour change | ~1 week |
| **2. App skeleton** | Expo app with expo-router tabs, theming (light/dark), Clerk sign-in, API config, React Query + persistence, Sentry, EAS dev and preview builds, internal TestFlight / Play internal track | ~1 week |
| **3. Core browse** | Discover list + filters, event detail, Map tab with `@rnmapbox/maps`, location permission, save/unsave, share, add to calendar | 2–3 weeks |
| **4. Places + Planner + Profile** | Places list/detail/check-in, Planner compute/share/view, Profile (saved, check-ins, settings), suggestions form | 2 weeks |
| **5. Push + deep links** | Server: device tokens, push sender, preferences, reminder cron. Client: permission flow, token registration, notification → screen routing. AASA/assetlinks on the Worker | 1–2 weeks |
| **6. Polish and launch** | Accessibility (VoiceOver/TalkBack, dynamic type), offline states, empty/error states, store listing (screenshots, privacy nutrition labels, data safety form), privacy policy update, App Review | 1–2 weeks |
| 7+ | Deferred items (§7) | — |

That is roughly **8–11 weeks** to a public v1 for one developer, assuming
Claude-assisted implementation and no major App Review surprises.

## 9. Risks

- **App Review**: guideline 4.2 (minimum functionality), 4.8 (Sign in with Apple), 5.1.1 (account deletion must be possible in-app, so add `DELETE /me` or a link to the Clerk account deletion flow), and payments (§6.6).
- **API drift** breaking older installed versions (mitigated by §6.4).
- **Mapbox costs**: native SDK pricing is per monthly active user, unlike GL JS map loads. Check the Mapbox mobile pricing tier.
- **Monorepo tooling**: Expo + pnpm + Cloudflare Vite plugin in one workspace. Spike this in Phase 1.
- **Scraped content images**: the app has no CSP, but some third-party hosts are slow or hotlink-protected. Prefer the R2 mirrors that `internal/storage` already creates.

## 10. Open questions

1. **Platforms**: iOS and Android together at launch, or iOS first?
2. **Authors on mobile**: do authors need to create and edit events on mobile in v1, or is web acceptable?
3. **Push vs SMS**: should push eventually replace the Twilio SMS digest (lower cost), or run alongside it?
4. **App name and store identity**: "919Events"? Bundle ID (e.g. `com.919events.app`)?
5. **Geography**: the copy is Triangle-focused ("919"), but the scrapers also cover Richmond. Should the app be branded for the region, or more generically?
6. **Analytics**: Firebase/GA4 for continuity with the web dashboards, or something else?
7. **Paid features**: any appetite to sell `feature_events` in-app (IAP fees), or keep purchases on web?
