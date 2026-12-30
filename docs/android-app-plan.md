# 919events for Android: native Kotlin plan

Status: **In progress** · 2026-12-30

A second native app with the same features as the iPhone app as built (see
`docs/ios-app-plan.md`), which has grown past its own v1 plan: suggestions,
author applications, and posting and editing events are all in it. The Swift code
is the specification. Where this document is silent, do what the iPhone app does.

## 1. Decisions

| Area | Choice | Why |
| --- | --- | --- |
| Language and UI | Kotlin, Jetpack Compose, Material 3, coroutines | The native equivalent of the SwiftUI app |
| Sharing code with iOS | None. Port `EventsCore` to Kotlin | It is about 2,000 lines. Kotlin Multiplatform would mean replacing tested Swift just before the iOS launch |
| Minimum OS | Android 10 (API 29) | Modern storage, dark theme and date APIs with no workarounds. Clerk's SDK needs 24 |
| Target | API 36, compiled against 37.2 | Google Play has required it for new apps since August 31, 2026 |
| Devices | Phones first, but every screen must survive resizing | At target 36, Android ignores a portrait lock on tablets and open foldables |
| Application ID | `com.events919.app` | **Can't match iOS.** Android rejects `com.919events.app` because no part may start with a digit |
| Map | Mapbox, with its Compose extension | Same styles and pins as web and iOS |
| Auth | `clerk-android-ui` | Same accounts, with a prebuilt sign-in screen |
| Push | Go server calls Firebase Cloud Messaging directly | Same design as APNs. Only the messaging library, no Firebase Analytics |
| Offline | JSON files, as on iOS | Room isn't needed for one list |

Libraries: Clerk, Mapbox, Coil (images), OkHttp, kotlinx.serialization, Firebase
Messaging and AndroidX. No dependency injection framework: one `AppModel` is
passed down, as on iOS. Anything else needs a reason.

## 2. Layout

```
android/
├── gradle/libs.versions.toml   # every version in one place
├── core/                       # plain Kotlin, no Android: port of EventsCore
│   └── src/test                # reads ../contracts/api, like the Swift tests
└── app/
    ├── AppModel, Route         # session, tabs, deep links
    ├── features/               # discover, map, event, venue, saved, profile, suggest, author
    ├── design/                 # colors, Space Grotesk, cards, pills
    └── services/               # location, reminders, push, place search
```

`core` is a plain JVM module, so its tests need no Android SDK or emulator.
Port the Swift tests along with the code: they hold the rules for
all-day events, overnight end times, Eastern time and price text.

The API behaviours in section 4 of the iOS plan all apply here too.

## 3. What differs from iOS

Everything not listed is a direct translation.

| Feature | iPhone | Android |
| --- | --- | --- |
| Navigation | Tab bar, swipe back | Bottom bar, system back gesture, content drawn behind the system bars |
| Reminders | System holds up to 64 | `AlarmManager`, inexact, so they may arrive some minutes late. Exact alarms need a permission that Android 14 denies by default. Alarms are lost on restart, so reschedule at boot |
| Notification permission | Always asked | Asked on Android 13 and later only. Needs channels: "Weekly digest", whose ID must be `weekly_digest` to match the server, and "Reminders" |
| Add to calendar | System editor | Insert intent. No permission needed |
| Photo picker | PhotosPicker | System photo picker. Same shrinking, JPEG conversion and location removal |
| Place search | Apple Maps | Mapbox (see §8) |
| Directions | Apple Maps | `geo:` link, so people use their own maps app |
| Location | Core Location | Must accept "approximate" location |
| Sign in | Apple, Google, email code | Same three. Apple opens in a browser tab, and must stay: people who joined on iPhone with a hidden email have no other way into that account |
| Backup | Not an issue | Exclude saved events and the push token, or Android copies them to a new phone |

## 4. Server and web work

All additive, so the iPhone app is unaffected. Items 1 to 3 are done; the text
below says why they were needed.

1. **Device tokens.** `POST /api/me/devices` rejects Android today: it accepts
   only Apple's hex tokens. It also lowercases them, on both register and
   remove, and Firebase tokens are case-sensitive. Add a `platform` column
   and field, defaulting to `ios` when absent, with separate validation. Remove
   must also handle the `:` in Firebase tokens.
2. **Firebase sender.** A second sender beside `PushSender`, chosen by the
   device's platform, for both the digest and `/admin/push/test`. Off until
   `FCM_SERVICE_ACCOUNT` is set. **The digest must also skip platforms with no
   sender**; otherwise Android tokens would go to Apple, which calls them dead,
   and the server would delete them.
3. **App config.** Add `android.min_version` from `ANDROID_MIN_VERSION`, and
   update `contracts/api/app_config.json`.
4. **App links.** The Worker serves `/.well-known/assetlinks.json` (404 today),
   beside the Apple file. It needs the fingerprint of Google Play's signing key,
   not just ours. Match event and venue IDs only, as on iOS.
5. **Privacy policy.** It names Apple, iPhone and the iOS app throughout. Add
   Google (push delivery) and the Android app.
6. **Deletion page.** Google Play asks for a web address where people can
   request account deletion without the app.

## 5. Build order

Each step is its own PR.

| # | Step | Done when |
| --- | --- | --- |
| 1 | **Server prep:** §4 items 1 to 3. Done; not yet tried with a real Firebase project | Go tests pass, and existing contract files only gain fields |
| 2 | **Core:** port `EventsCore` and its tests | Kotlin tests pass on the same contract files as Swift |
| 3 | **Foundation:** app, theme, tabs, CI, **and a real Clerk sign-in reaching `GET /api/me`** | CI builds an APK, and sign-in works on a phone |
| 4 | **Browse:** Discover, filters, event, venue, share, calendar | A signed-out user can find an event and open its tickets |
| 5 | **Map:** clustering, filters, location | Pins match iOS for the same filters |
| 6 | **Account:** saved with offline copy, profile, setup card, deletion | Saves sync with web and iPhone |
| 7 | **Push and links:** Firebase, digest, reminders, §4 item 4 | A push, a reminder after a restart, and an email link each open the right screen |
| 8 | **Contribute:** suggestions, applications, posting, photos | Each reaches the review queue or goes live, as on iOS |
| 9 | **Launch:** TalkBack, large text, tablets, §4 items 5 and 6, store listing | Approved by Google |

Steps 1 and 2 need nothing from you and don't touch the iOS launch.

**CI:** `.github/workflows/android.yml` on Linux runners: `core` tests, lint, an
APK, and emulator tests with stubbed responses, as `STUB_API` does on iOS. It
runs on changes to `android/` or `contracts/`.

## 6. What only you can do

- **Google Play developer account** ($25, once). Start here: see §7.
- **Firebase project:** add the Android app, then put a service account key in
  Railway's variables, not the repo.
- **Clerk dashboard:** register the Android package and its signing fingerprint.
  Google sign-in will probably need Google Cloud credentials too.
- **Mapbox:** a public token for this app. No secret download token is needed.
- **An Android phone** for sign-in, push, links and reminders.

## 7. Risks

- **Two-week testing rule.** A personal Play account created after November 13,
  2023 must run a closed test with at least 12 people, opted in for 14 days in a
  row, before it can publish. Organization accounts are exempt but need a
  D-U-N-S number. Recruit testers by step 6.
- **Changes in two apps.** Every feature is now built twice. The shared contract
  files catch API drift, not behaviour drift, so a fix to `EventsCore` needs the
  same fix and test in `core`.
- **Phone makers that kill background work** can delay or drop reminders. Test on
  a Samsung as well as a Pixel.
- **iOS feedback.** App Review or the first users may change the iPhone app.
  Finishing that launch before step 4 avoids porting screens twice.

## 8. Decisions for you

1. **Application ID:** `com.events919.app`? It is permanent once published.
2. **Play account:** personal or organization? Recommended: personal, matching
   the Apple account, if you can find 12 testers.
3. **Scope:** launch with everything on iOS, or without step 8? Recommended:
   launch without posting and applications but with suggestions, since authors
   can post on the web. Add the rest in the first update.
4. **Place search:** Mapbox's Search Box finds venues by name, as Apple Maps does
   on iOS; the geocoder the website uses is set up for addresses only. Check
   its pricing before step 8.

## 9. Checked, and not checked

Checked on 2026-12-30: the server code; Clerk's Android SDK (1.5.3) and Mapbox's
(11.29.0) download without a secret token; Clerk's live settings offer Apple,
Google and email codes; `assetlinks.json` returns 404; Google's
[API level](https://support.google.com/googleplay/android-developer/answer/11926878)
and [testing](https://support.google.com/googleplay/android-developer/answer/14151465)
rules; Android's [alarm limits](https://developer.android.com/about/versions/14/changes/schedule-exact-alarms).

A throwaway app using every main library compiled into an APK with these versions:
Gradle 9.9.4, Android Gradle plugin 9.5.3, Kotlin 2.5.0, Compose BOM 2026.12.00,
Clerk 1.5.3, Mapbox 11.29.0, Coil 3.7.0, OkHttp 5.5.1, Firebase Messaging 26.0.3.
It needs `compileSdk` 37.1 or later (37.2 was used), separate from the target of 36.
It was built, not run.

Not checked: anything on a device, Clerk's exact Android setup,
Google Play's deletion page rule, and Mapbox search pricing.
