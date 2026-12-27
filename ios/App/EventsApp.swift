import ClerkKit
import ClerkKitUI
import EventsCore
import SwiftUI

@main
struct EventsApp: App {
    @State private var app = AppModel()
    private let clerk = AppEnvironment.clerkPublishableKey.map { Clerk.configure(publishableKey: $0) }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(app)
                .environment(clerk)
                .environment(\.clerkTheme.colors.primary, Theme.link)
                // Keeps the server's account in step with Clerk's session.
                .task(id: clerk?.user?.id) { await app.syncAccount(isSignedIn: clerk?.user != nil) }
                .task { await app.checkVersion() }
                .onOpenURL { url in
                    Task { _ = try? await clerk?.handle(url) }
                }
        }
    }
}
