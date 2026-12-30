import ClerkKit
import EventsCore
import UserNotifications
import WatchKit
import WidgetKit

/// Owns the model, because a notification or a background refresh can start
/// the app before any view exists.
final class WatchDelegate: NSObject, WKApplicationDelegate, UNUserNotificationCenterDelegate {
    /// Signed in and out by the iPhone app.
    private let clerk = AppEnvironment.clerkPublishableKey.map {
        Clerk.configure(publishableKey: $0, options: .init(watchConnectivityEnabled: true))
    }
    let model = WatchModel(api: AppEnvironment.apiClient, savedFile: AppEnvironment.isStubbed ? nil : SavedFile.url)

    var userID: String? { clerk?.user?.id ?? AppEnvironment.stubUserID }

    func applicationDidFinishLaunching() {
        UNUserNotificationCenter.current().delegate = self
    }

    /// Picks up events saved on other devices, for the watch face. The watch
    /// decides when, and only allows it now and then.
    func scheduleRefresh() {
        WKApplication.shared().scheduleBackgroundRefresh(
            withPreferredDate: .now.addingTimeInterval(2 * 60 * 60), userInfo: nil) { _ in }
    }

    func handle(_ backgroundTasks: Set<WKRefreshBackgroundTask>) {
        for task in backgroundTasks {
            guard task is WKApplicationRefreshBackgroundTask else {
                task.setTaskCompletedWithSnapshot(false)
                continue
            }
            scheduleRefresh()
            Task {
                if let userID { await model.refreshSaved(userID: userID) }
                WidgetCenter.shared.reloadAllTimelines()
                task.setTaskCompletedWithSnapshot(false)
            }
        }
    }

    /// One of the iPhone app's notifications was opened on the watch.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        if let link = DeepLink(notification: response.notification.request.content.userInfo) {
            Task { @MainActor in model.open(link) }
        }
        completionHandler()
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .list, .sound])
    }
}
