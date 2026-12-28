import EventsCore
import UIKit
import UserNotifications

/// What the app asks of iOS about notifications. Tests replace it.
struct Notifications: Sendable {
    var isAllowed: @MainActor () async -> Bool
    /// Asks the first time. After that, only iPhone Settings can change it.
    var requestPermission: @MainActor () async -> Bool
    /// Replaces every reminder scheduled before.
    var schedule: @MainActor ([Reminder]) -> Void
    /// Asks Apple for a token, which arrives in the app delegate.
    var registerForPush: @MainActor () -> Void
    var unregisterForPush: @MainActor () -> Void

    static let none = Notifications(
        isAllowed: { false }, requestPermission: { false }, schedule: { _ in },
        registerForPush: {}, unregisterForPush: {})

    static let live = Notifications(
        isAllowed: {
            await UNUserNotificationCenter.current().notificationSettings().authorizationStatus == .authorized
        },
        requestPermission: {
            (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
        },
        schedule: { reminders in
            let center = UNUserNotificationCenter.current()
            // Reminders are the only notifications scheduled on the phone.
            center.removeAllPendingNotificationRequests()
            for reminder in reminders {
                let content = UNMutableNotificationContent()
                content.title = reminder.title
                content.body = reminder.body
                content.sound = .default
                content.userInfo = ["event": reminder.eventID]
                var date = Calendar.eastern.dateComponents(
                    [.year, .month, .day, .hour, .minute, .second], from: reminder.date)
                date.timeZone = Calendar.eastern.timeZone
                center.add(UNNotificationRequest(
                    identifier: reminder.eventID, content: content,
                    trigger: UNCalendarNotificationTrigger(dateMatching: date, repeats: false)))
            }
        },
        registerForPush: { UIApplication.shared.registerForRemoteNotifications() },
        unregisterForPush: { UIApplication.shared.unregisterForRemoteNotifications() })
}
