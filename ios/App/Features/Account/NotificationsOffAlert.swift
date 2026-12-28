import SwiftUI

extension View {
    /// Shown when someone wants notifications but has turned them off in iOS.
    func notificationsOffAlert(isPresented: Binding<Bool>) -> some View {
        modifier(NotificationsOffAlert(isPresented: isPresented))
    }
}

private struct NotificationsOffAlert: ViewModifier {
    @Environment(\.openURL) private var openURL
    @Binding var isPresented: Bool

    func body(content: Content) -> some View {
        content.alert("Notifications are off", isPresented: $isPresented) {
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Turn on notifications for 919events in your iPhone's Settings, then try again.")
        }
    }
}
