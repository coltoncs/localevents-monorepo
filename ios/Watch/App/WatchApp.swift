import ClerkKit
import EventsCore
import SwiftUI
import WidgetKit

@main
struct WatchApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @WKApplicationDelegateAdaptor private var delegate: WatchDelegate

    private var model: WatchModel { delegate.model }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .tint(.brand)
                .task(id: delegate.userID) { await model.syncAccount(userID: delegate.userID) }
                .onChange(of: scenePhase) {
                    switch scenePhase {
                    case .active: Task { await model.refresh() }
                    case .background: delegate.scheduleRefresh()
                    default: break
                    }
                }
                .onChange(of: model.saved.events) { WidgetCenter.shared.reloadAllTimelines() }
                // From the watch face.
                .onOpenURL { url in
                    if let link = DeepLink(url: url) { model.open(link) }
                }
        }
    }
}

extension Color {
    /// The site's accent in dark mode, which is how the watch always looks.
    static let brand = Color(red: 0, green: 0xF0 / 255, blue: 1)
}
