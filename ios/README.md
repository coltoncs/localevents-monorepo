# 919events for iOS

SwiftUI app for iOS 18 and later. The plan is in [docs/ios-app-plan.md](../docs/ios-app-plan.md).

## Setup

Needs Xcode 26 or later and XcodeGen (`brew install xcodegen`).

1. Copy `Config/Local.example.xcconfig` to `Config/Local.xcconfig` and set the
   Clerk publishable key and Mapbox token. Without them the app runs, but
   sign-in is unavailable and the map has no streets.
2. Run `xcodegen` in this folder. The Xcode project is generated, not
   committed, so run it again after pulling changes or adding files.
3. Open `Events919.xcodeproj`.

Clerk sign-in also needs, in the Clerk dashboard, the native API enabled and
an iOS app added with bundle ID `com.919events.app`.

## Layout

- `Packages/EventsCore`: API client, models and formatting rules. Uses only
  Foundation. Its tests read the server's contract files in `contracts/api`,
  so an incompatible API change fails them.
- `App`: the SwiftUI app.
- `AppTests`, `AppUITests`: run in the simulator.

## Tests

- `swift test --package-path Packages/EventsCore`
- For the app, press Command-U in Xcode.

GitHub Actions runs both on changes to `ios/` or `contracts/`.
