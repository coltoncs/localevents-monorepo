import Foundation

/// A notification before a saved event, scheduled on the phone.
public struct Reminder: Equatable, Sendable {
    public enum Lead: String, CaseIterable, Sendable {
        case hour, threeHours, day
    }

    public let eventID: String
    public let title: String
    public let body: String
    public let date: Date

    /// iOS keeps 64 pending notifications per app and drops the rest, so only
    /// the soonest are planned.
    public static func plan(for events: [Event], lead: Lead, now: Date = .now, limit: Int = 60) -> [Reminder] {
        let reminders = events.compactMap { event -> Reminder? in
            let date = date(for: event, lead: lead)
            guard date > now else { return nil }
            let place = event.venueName.flatMap { $0.isEmpty ? nil : $0 }
            return Reminder(
                eventID: event.id, title: event.title,
                body: [event.shortDate(), place].compactMap { $0 }.joined(separator: " · "), date: date)
        }
        return Array(reminders.sorted { $0.date < $1.date }.prefix(limit))
    }

    private static func date(for event: Event, lead: Lead) -> Date {
        let calendar = Calendar.eastern
        // An all-day event has no start to count back from, so use 9 AM.
        let start = event.isAllDay
            ? calendar.date(bySettingHour: 9, minute: 0, second: 0, of: event.startTime) ?? event.startTime
            : event.startTime
        return switch lead {
        case .hour: event.isAllDay ? start : start.addingTimeInterval(-3600)
        case .threeHours: event.isAllDay ? start : start.addingTimeInterval(-3 * 3600)
        case .day: calendar.date(byAdding: .day, value: -1, to: start) ?? start
        }
    }
}
