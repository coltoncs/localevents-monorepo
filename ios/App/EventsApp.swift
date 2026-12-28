import ClerkKit
import ClerkKitUI
import EventsCore
import SwiftUI

@main
struct EventsApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @State private var app = AppModel(api: AppEnvironment.apiClient, savedFile: AppEnvironment.savedFile)
    private let clerk = AppEnvironment.clerkPublishableKey.map { Clerk.configure(publishableKey: $0) }

    private var userID: String? { clerk?.user?.id ?? AppEnvironment.stubUserID }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(app)
                .environment(clerk)
                .environment(\.clerkTheme.colors.primary, Theme.link)
                // Keeps the server's account in step with Clerk's session.
                .task(id: userID) { await app.syncAccount(userID: userID) }
                .onChange(of: scenePhase) {
                    // Someone who opened the app offline may be back online.
                    if scenePhase == .active { Task { await app.retryAccount() } }
                }
                .task { await app.checkVersion() }
                .onOpenURL { url in
                    Task { _ = try? await clerk?.handle(url) }
                }
        }
    }
}
