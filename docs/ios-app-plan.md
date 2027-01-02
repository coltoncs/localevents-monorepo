# 919events for iOS: native Swift plan

Status: **Proposed, awaiting approval** · 2026-12-27

Replaces the Expo approach in the earlier mobile plan. That plan's product
decisions still stand. Its framework, shared TypeScript package, repo layout
and push design do not.

## 1. Decisions

**Carried over**

- iOS first. Android is later, and would now be a separate codebase.
- v1 publishes nothing directly: people can suggest events and changes, which are
  reviewed first. Posting and editing stay on web.
- Push replaces SMS. The weekly digest goes out by email and push.
- Triangle only (Raleigh, Durham, Cary, Chapel Hill). Richmond stays on web.
- Events only. Places and Planner are gone.
- No purchase, donate or "feature this event" UI. No admin tools or AI chat.

**New**

| Area | Choice | Why |
| --- | --- | --- |
| Language and UI | Swift 6, SwiftUI, Observation, async/await | Fully native, with UIKit only where SwiftUI falls short |
| Minimum OS | iOS 18 for 1.0, iOS 26 from 1.1 | The versions the app is tested on. Older phones can keep 1.0 |
| Map | Mapbox | Matches the web map. Place search for suggestions and directions still use Apple Maps |
| Auth | Clerk's iOS SDK | Same accounts as web, and the API already accepts Clerk bearer tokens |
| Push | Go server talks directly to APNs | Removes Expo's relay from the design |
| Saved-event reminders | Scheduled on the device | No server cron needed (limits in §5) |
| Offline | Codable files on disk | Only saved events and the last Discover result are kept, so SwiftData isn't needed |
| Project file | XcodeGen (`project.yml`) | Reviewable diffs, and it can be edited without Xcode |

Third-party packages: Clerk, Mapbox, Nuke (image caching and downsampling), SwiftSoup
(HTML descriptions). Anything else needs a reason.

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
| **Setup** | A card on Discover after sign-in: city or location, then the digest. Skippable | `/me`, `/me/notifications` |

Browsing works signed out. Tapping Save while signed out opens sign-in, then
completes the save. Push permission is requested when someone turns on the
digest or a reminder, not at first launch.

Implementation notes:

- **Look:** port the light and dark tokens from `frontend/src/styles.css` and
  bundle Space Grotesk, scaled with Dynamic Type. Use standard iOS navigation,
  sheets and tab bar.
- **Map:** wrap `MKMapView`, because SwiftUI's `Map` has no built-in clustering.
- **Descriptions:** `EventsCore` parses the HTML into native text blocks. No web
  view, and no HTML library: live descriptions use only a few tags.
- **Calendar:** use the system event editor, which avoids full calendar access.

## 4. API behaviour the app must handle

Found by reading the server code. Not yet checked against live responses.

| Finding | Consequence |
| --- | --- |
| `/me/*` returns 404 until `GET /me` has created the user row | Call `GET /me` straight after sign-in, before anything else |
| `PUT /me` nulls any field that is left out | Always send latitude, longitude and radius together |
| `PUT /me/notifications` also replaces everything | A missing `push_enabled` must mean "unchanged", or saving on web turns push off |
| Email digests need a default location | Push will too, so ask for it in the same flow |
| Date filters use Eastern time | Format and group in `America/New_York`, not the phone's time zone |
| End time can be earlier than start (overnight events) | Port the web rule that treats it as the next day |
| Arrays and most event fields can be null. | Decode leniently |
| Past events are deleted by the cleanup job, along with their saves | Old links and cached saves need a "this event has passed" state |
| Paging is by offset while scrapers add events | De-duplicate by ID when appending pages |
| Search ranks every event by relevance and filters none out, so `total` is meaningless | Title the results "Best matches" and show no count |
| The map endpoint returns at most 500 events, silently | Default to one day, as web does, and prompt to zoom in at the cap |

## 5. Server and web work

1. **Idempotent save:** done. Repeat saves return the existing one, and saving
   an event that no longer exists returns 404.
2. **`DELETE /api/me`:** done, with a Clerk `user.deleted` webhook so web
   deletions are covered too. Posted events stay up without the person's name
   or uploaded images.
3. **Push:** built. `device_tokens`, `push_enabled`, `POST /api/me/devices`,
   `DELETE /api/me/devices/{token}`, and a push step in the digest runner. Off
   until `APNS_KEY`, `APNS_KEY_ID` and `APNS_TEAM_ID` are set in Railway.
4. **`GET /api/app-config`:** done. `IOS_MIN_VERSION` sets the oldest version
   allowed, so an old build can be told to update.
5. **Contract tests:** done. `contracts/api/` pins the JSON for every endpoint
   the app reads, for the Swift tests to share. After launch, fields are only
   added.
6. **Universal links:** built. The Worker serves `apple-app-site-association` from `919events.com`
   for event and venue pages only, not lists or edit pages.
7. **Privacy policy:** push tokens and device location added. Suggestions
   and viewed events added.

**Reminder limits:** iOS keeps 64 pending notifications per app, so only the
soonest are scheduled. An event saved on web, or one whose time changes, is
picked up the next time the app refreshes.

## 6. Build order

Each step is its own PR.

| # | Step | Done when |
| --- | --- | --- |
| 1 | **Server prep:** items 1, 2, 4 and 5 above. Done | Go tests pass and web behaves as before |
| 2 | **Foundation:** project, `EventsCore`, design system, tabs, macOS CI. Done | CI builds the app, and Core tests pass on the shared fixtures |
| 3 | **Browse:** Discover, filters, event detail, venue, share, calendar. Done | A signed-out user can find an event and open its tickets |
| 4 | **Map:** clustering, filters, location with Triangle fallback. Done | Pins match the list for the same filters |
| 5 | **Account:** sign-in, saved with offline cache, profile, deletion, onboarding. Done; saving tried with a real account, deletion not yet | Saves sync with web, and deletion leaves no rows |
| 6 | **Push and links:** APNs, digest push, reminders, universal links. Built; needs an APNs key, a merge to `main` and a real phone | A digest push and an email link both open the right screen on a real phone |
| 7 | **Suggestions:** new events, changes to events and venues, save counts. Built | A suggestion from the app reaches the review queue and can be approved |
| 8 | **Launch:** VoiceOver, Dynamic Type, empty and error states, store listing (`docs/app-store.md`), TestFlight | Approved by App Review |

SMS removal is a separate cleanup and can land any time.

**Try early, in step 2:** Clerk sign-in from a bare app to `GET /api/me`. The
code is in place but needs a real sign-in to prove it. Clerk's SDK 1.8.2 needs
iOS 17 and Xcode 26, and provides the sign-in screen.

## 7. What only you can do

- **Apple Developer Program:** enrol, then create the app record to reserve the
  "919events" name. Enrolling as an organisation needs a D-U-N-S number, so
  start early.
- **Clerk dashboard:** enable native apps and Sign in with Apple.
- **Clerk webhook:** point one at `/api/webhooks/clerk` for `user.deleted`, and
  set `CLERK_WEBHOOK_SECRET` in Railway.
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

Decided: the bundle ID is `com.919events.app`, it launches from an individual
Apple account (the seller shown is the holder's own name), and GitHub Actions builds and
tests the app on every push.

1. **Analytics:** Firebase continues your GA4 reporting but adds a large SDK
   and privacy disclosures. Recommended: launch with only what Apple provides,
   which is App Store analytics and crash reports in Xcode, and add Sentry if
   those aren't enough.

## 10. After v1

Live Activities, AI chat, photos on suggestions, reusing
earlier uploads in the photo picker, searching for a
city, paid featuring, then Android. iPad and Apple Watch are in section 11.

Author tools and applying to be an author moved into v1.

## 11. Version 1.1: iPad and Apple Watch

Status: **built, and the watch tried on a real one** · 2027-01-02

### iPad

The same app, with the tabs along the top, cards in columns, and event and
settings pages kept to a readable width. All four orientations and any window
size. It needs its own App Store screenshots (13-inch iPad).

### Apple Watch

A companion to the iPhone app, in the same App Store listing. The watch is for
quick looks at what you've already chosen, not for browsing.

| Part | What it does |
| --- | --- |
| Saved | Your saved events, soonest first, kept on the watch for when it's offline |
| Today | Today's events in your area |
| Event | Date, place, price and description. Save or remove it, get directions |
| Watch face | The next saved event and its time |

Left out: the map, search, posting, suggesting, and account settings.

- **Sign-in:** none on the watch. Clerk's Watch Connectivity support carries it
  over from the iPhone (`watchConnectivityEnabled` in both apps).
- **Code:** `EventsCore` is reused as it is, with watchOS added to its
  platforms. Mapbox doesn't support watchOS, so directions open Apple Maps.
- **Reminders and the weekly notification:** no work. The watch already shows
  the iPhone's notifications.
- **Project:** a watch app target (`com.919events.app.watchkitapp`), then a
  widget extension for the watch face, which shares saved events with the watch
  app through an app group.
- **Server:** no changes.

Order: the watch app with Saved and Event, then Today, then the watch face.
Sign-in sync and the watch face were checked on a real iPhone and watch.

### Also in 1.1

- **Widgets:** saved events on the iPhone and iPad Home Screen and Lock Screen.
- **Ratings:** Apple's prompt, once per version, after a save by someone with at
  least three saved events.
- **Icon:** a tinted version, next to the light and dark ones.
