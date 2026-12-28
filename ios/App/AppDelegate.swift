import EventsCore
import UIKit
import UserNotifications

/// Notifications still arrive through the app delegate. It also owns the
/// model, because a tap can launch the app before any view exists.
final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    let app = AppModel(api: AppEnvironment.apiClient, savedFile: AppEnvironment.savedFile, notifications: .live)

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken token: Data) {
        Task { await app.registerDevice(token: token) }
    }

    /// A notification was tapped.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        if let link = DeepLink(notification: response.notification.request.content.userInfo) {
            Task { @MainActor in app.open(link) }
        }
        completionHandler()
    }

    /// Without this, notifications are hidden while the app is open.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .list, .sound])
    }
}
