# 919events for iOS

SwiftUI app for iOS 26 and later, with a companion app for watchOS 26. The plan is in [docs/ios-app-plan.md](../docs/ios-app-plan.md).

## Setup

Needs Xcode 26 or later with its watchOS platform (Xcode > Settings >
Components), and XcodeGen (`brew install xcodegen`).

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
- `Watch/App`: the Apple Watch app, installed with the iPhone app and signed in
  by it.
- `Widgets`: saved events on the Home Screen, Lock Screen and watch face. The
  apps share them through `Shared` and the `group.com.919events.app` app group.

## Tests

- `swift test --package-path Packages/EventsCore`
- For the app, press Command-U in Xcode. The watch app has its own scheme,
  `Events919Watch`.
- On a real watch, run `Events919Watch` once before anything else. That makes
  Developer Mode appear on the watch (Settings > Privacy & Security), and lets
  Xcode register the watch. Without both, installing from the iPhone's Watch
  app fails with "could not be installed" or "integrity could not be verified".
- Paired simulators may not pass the sign-in from iPhone to watch. Test that on
  real devices.

GitHub Actions runs both on changes to `ios/` or `contracts/`.
