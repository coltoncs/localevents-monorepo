import EventsCore
import Foundation

enum Support {
    static let page = URL(string: "https://919events.com/support")!

    /// Starts an email that says which event it's about.
    static func report(_ event: Event) -> URL {
        var email = URLComponents()
        email.scheme = "mailto"
        email.path = "support@919events.com"
        email.queryItems = [
            URLQueryItem(name: "subject", value: "Report: \(event.title)"),
            URLQueryItem(name: "body", value: "\(event.webURL.absoluteString)\n\nWhat's wrong with this event?\n"),
        ]
        return email.url!
    }
}
