import ClerkKit
import ClerkKitUI
import EventsCore
import SwiftUI
import WidgetKit

@main
struct EventsApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @UIApplicationDelegateAdaptor private var delegate: AppDelegate
    private let clerk = AppEnvironment.clerkPublishableKey.map {
        // Signs the watch app in and out along with this one.
        Clerk.configure(publishableKey: $0, options: .init(watchConnectivityEnabled: true))
    }

    private var app: AppModel { delegate.app }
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
                // Also covers event times that changed on the server.
                .onChange(of: app.saved.events) {
                    app.updateReminders()
                    WidgetCenter.shared.reloadAllTimelines()
                }
                .task { await app.checkVersion() }
                .onOpenURL { url in
                    if let link = DeepLink(url: url) {
                        app.open(link)
                    } else {
                        Task { _ = try? await clerk?.handle(url) }
                    }
                }
        }
    }
}
