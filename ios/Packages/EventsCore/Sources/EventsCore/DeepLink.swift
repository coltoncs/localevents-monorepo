import Foundation

/// Where a link or a notification leads.
public enum DeepLink: Equatable, Sendable {
    case event(id: String)
    case venue(id: String)
    /// The next seven days, from the weekly digest.
    case week

    /// The same paths as the web's apple-app-site-association.
    public init?(url: URL) {
        guard let host = url.host(), ["919events.com", "www.919events.com"].contains(host) else { return nil }
        let parts = url.pathComponents.filter { $0 != "/" }
        guard parts.count == 2, let id = UUID(uuidString: parts[1])?.uuidString.lowercased() else { return nil }
        switch parts[0] {
        case "events": self = .event(id: id)
        case "venues": self = .venue(id: id)
        default: return nil
        }
    }

    /// The extra data in a notification: `event` in the app's own reminders,
    /// `open` in the server's pushes.
    public init?(notification: [AnyHashable: Any]) {
        if let id = notification["event"] as? String {
            self = .event(id: id)
        } else if notification["open"] as? String == "week" {
            self = .week
        } else {
            return nil
        }
    }
}
