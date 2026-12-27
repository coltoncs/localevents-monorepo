# 919events for iOS: native Swift plan

Status: **Proposed, awaiting approval** · 2026-12-27

Replaces the Expo approach in the earlier mobile plan. That plan's product
decisions still stand. Its framework, shared TypeScript package, repo layout
and push design do not.

## 1. Decisions

**Carried over**

- iOS first. Android is later, and would now be a separate codebase.
- v1 is read-only: no creating or editing content that other users see.
- Push replaces SMS. The weekly digest goes out by email and push.
- Triangle only (Raleigh, Durham, Cary, Chapel Hill). Richmond stays on web.
- Events only. Places and Planner are gone.
- No purchase, donate or "feature this event" UI. No admin tools or AI chat.

**New**

| Area | Choice | Why |
| --- | --- | --- |
| Language and UI | Swift 6, SwiftUI, Observation, async/await | Fully native, with UIKit only where SwiftUI falls short |
| Minimum OS | iOS 18, iPhone only | Modern SwiftUI APIs without cutting off older phones. iPad can follow |
| Map | MapKit, not Mapbox | No SDK, token or usage bill, and it gives Apple Maps directions. The cost is that it won't match the web map's style |
| Auth | Clerk's iOS SDK | Same accounts as web, and the API already accepts Clerk bearer tokens |
| Push | Go server talks directly to APNs | Removes Expo's relay from the design |
| Saved-event reminders | Scheduled on the device | No server cron needed (limits in §5) |
| Offline | Codable files on disk | Only saved events and the last Discover result are kept, so SwiftData isn't needed |
| Project file | XcodeGen (`project.yml`) | Reviewable diffs, and it can be edited without Xcode |

Third-party packages: Clerk, Nuke (image caching and downsampling), SwiftSoup
(HTML descriptions) and Sentry. Anything else needs a reason.

## 2. Layout

```
ios/
├── project.yml
├── Packages/EventsCore/     # Foundation only, no UI
│   ├── Models, APIClient, EventQuery
│   ├── EventFormatting      # dates, all-day, past, price
│   ├── Region               # Triangle cities, default center and radius
│   └── Tests + JSON fixtures
├── App/
│   ├── AppModel, Router     # session, tabs, deep links
│   ├── Features/            # Discover, Map, EventDetail, Venue, Saved, Profile, Onboarding
│   ├── DesignSystem/        # colors, type, pills, cards
│   └── Services/            # Auth, SavedStore, Location, Calendar, Push
└── AppUITests/
```

Each screen has one `@Observable` model that calls a protocol-typed client, so
previews and tests run on fixtures. `EventsCore` stays free of Apple UI
frameworks so its tests can also run on Linux.

## 3. Screens

| Screen | Contents | API |
| --- | --- | --- |
| **Discover** | Featured row, recommendations when signed in, city chips, search, category/date/radius filters, sort, infinite scroll | `/events`, `/events/featured`, `/me/recommendations` |
| **Map** | Clustered pins, date and category filters, "search this area", bottom sheet of results | `/events/map` |
| **Event detail** | Image, description, price, ticket link, directions, save, share, add to calendar, other dates in the series | `/events/{id}`, `/save-count`, `/series/{id}`, `/me/event-views/{id}` |
| **Venue** | Info and upcoming events | `/venues/{id}`, `/events?venue_id=` |
| **Saved** | Saved events, readable offline | `/me/saved` |
| **Profile** | Location and radius, digest settings, reminders, theme, sign out, delete account | `/me`, `/me/notifications` |
| **Onboarding** | City or location, categories. Skippable | |

Browsing works signed out. Tapping Save while signed out opens sign-in, then
completes the save. Push permission is requested when someone turns on the
digest or a reminder, not at first launch.

Implementation notes:

- **Look:** port the light and dark tokens from `frontend/src/styles.css` and
  bundle Space Grotesk, scaled with Dynamic Type. Use standard iOS navigation,
  sheets and tab bar.
- **Map:** wrap `MKMapView`, because SwiftUI's `Map` has no built-in clustering.
- **Descriptions:** parse the HTML into native text blocks. No web view.
- **Calendar:** use the system event editor, which avoids full calendar access.

## 4. API behaviour the app must handle

Found by reading the server code. Not yet checked against live responses.

| Finding | Consequence |
| --- | --- |
| Saving an already-saved event returns **500** (`ON CONFLICT DO NOTHING` returns no row) | Fix on the server, or retries and two-device use will show errors |
| `/me/*` returns 404 until `GET /me` has created the user row | Call `GET /me` straight after sign-in, before anything else |
| `PUT /me` nulls any field that is left out | Always send latitude, longitude and radius together |
| `PUT /me/notifications` also replaces everything | A missing `push_enabled` must mean "unchanged", or saving on web turns push off |
| Email digests need a default location | Push will too, so ask for it in the same flow |
| Date filters use Eastern time | Format and group in `America/New_York`, not the phone's time zone |
| End time can be earlier than start (overnight events) | Port the web rule that treats it as the next day |
| Arrays and most event fields can be null. Fallback recommendations omit genre, free and featured | Decode leniently, and don't infer "not free" from those rows |
| Past events are deleted by the cleanup job, along with their saves | Old links and cached saves need a "this event has passed" state |
| Paging is by offset while scrapers add events | De-duplicate by ID when appending pages |
| The map endpoint returns at most 500 events, silently | Default to one day, as web does, and prompt to zoom in at the cap |

## 5. Server and web work

1. **Idempotent save:** return success when the event is already saved.
2. **`DELETE /api/me`:** Apple requires in-app account deletion. It must delete
   the Clerk user, uploaded R2 images and author applications, and clear
   `events.submitted_by`, `events.featured_by` and
   `edit_suggestions.submitted_by`, which would otherwise block the delete.
3. **Push:** migration `040` (038 and 039 are taken) adds `device_tokens` and
   `push_enabled`. Add `POST /api/me/devices` and
   `DELETE /api/me/devices/{token}`, an APNs sender using a `.p8` key, and a
   push step in the digest runner. Store sandbox or production per token,
   remove tokens Apple reports as dead, and move a token when another account
   signs in on that phone.
4. **`GET /api/app-config`:** minimum supported version, so an old build can be
   told to update.
5. **Contract tests:** pin the JSON for every endpoint the app reads, and use
   the same fixtures in the Swift tests. After launch, fields are only added.
6. **Universal links:** serve `apple-app-site-association` from `919events.com`
   for `/events/*` and `/venues/*`, excluding the edit pages.
7. **Privacy policy:** add push tokens, device location and crash reports.

**Existing gap:** the privacy policy says deleting an account through Clerk
removes all associated data, but the server has no Clerk webhook, so the
database rows stay. Item 2 covers deletion in the app. A `user.deleted` webhook
would cover web too, and I recommend doing both together.

**Reminder limits:** iOS keeps 64 pending notifications per app, so only the
soonest are scheduled. An event saved on web, or one whose time changes, is
picked up the next time the app refreshes.

## 6. Build order

Each step is its own PR.

| # | Step | Done when |
| --- | --- | --- |
| 1 | **Server prep:** items 1, 2, 4 and 5 above | Go tests pass and web behaves as before |
| 2 | **Foundation:** project, `EventsCore`, design system, tabs, macOS CI | CI builds the app, and Core tests pass on the shared fixtures |
| 3 | **Browse:** Discover, filters, event detail, venue, share, calendar | A signed-out user can find an event and open its tickets |
| 4 | **Map:** clustering, filters, location with Triangle fallback | Pins match the list for the same filters |
| 5 | **Account:** sign-in, saved with offline cache, profile, deletion, onboarding | Saves sync with web, and deletion leaves no rows |
| 6 | **Push and links:** APNs, digest push, reminders, universal links | A digest push and an email link both open the right screen on a real phone |
| 7 | **Launch:** VoiceOver, Dynamic Type, empty and error states, store listing, TestFlight | Approved by App Review |

SMS removal is a separate cleanup and can land any time.

**Try early, in step 2:** Clerk sign-in from a bare app to `GET /api/me`. It is
the least certain dependency. I couldn't open Clerk's docs from this
environment, so its minimum iOS version, setup steps and account screens are
unverified.

## 7. What only you can do

- **Apple Developer Program:** enrol, then create the app record to reserve the
  "919events" name. Enrolling as an organisation needs a D-U-N-S number, so
  start early.
- **Clerk dashboard:** enable native apps and Sign in with Apple.
- **APNs key:** create it and add it to Railway's variables, not the repo.
- **A Mac with Xcode, or macOS CI:** this cloud session runs Linux and can't
  build or run an iOS app. CI can compile and run simulator tests, but push and
  universal links need a real iPhone.

## 8. Risks

- **Duplicate accounts:** a web user who picks Apple's "Hide My Email" gets a
  second, empty account. Say so on the sign-in screen and offer email sign-in.
- **App Review:** the map, offline saves, calendar and push answer the
  "just a website" objection. Account deletion and Sign in with Apple cover the
  other likely rejections.
- **Images:** scraped images may be oversized or served over plain HTTP, which
  iOS blocks. Prefer R2 copies, downsample, and show a placeholder.
- **No shared client code:** rules such as all-day and price formatting now
  exist in both TypeScript and Swift. The shared fixtures cover API shapes, and
  the Swift tests should repeat the web's formatting cases.

## 9. Open questions

1. **Building:** your Mac, macOS CI, or both? Recommended: both, with CI on
   every PR.
2. **Bundle ID:** is `com.events919.app` acceptable? It can't change after launch.
3. **Apple account:** individual or organisation? This sets the seller name
   shown in the App Store.
4. **Analytics:** Firebase continues your GA4 reporting but adds a large SDK
   and privacy disclosures. Recommended: launch with Sentry and App Store
   analytics only.

## 10. After v1

Widgets and Live Activities, AI chat, edit suggestions and author tools,
iPad layout, paid featuring, then Android.
