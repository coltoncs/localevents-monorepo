import Foundation

/// The next saved events, for the widgets.
public enum UpNext {
    public struct Entry: Equatable, Sendable {
        /// When to start showing this.
        public let date: Date
        /// Soonest first, and only as many as a widget has room for.
        public let events: [Event]
    }

    /// What to show from now on. Widgets are drawn ahead of time, so this
    /// covers the changes to come: the next event, and midnight, when an
    /// event's date becomes a time.
    public static func entries(for events: [Event], now: Date = .now) -> [Entry] {
        let events = events.sorted { $0.startTime < $1.startTime }
        let changes = events.flatMap { [Calendar.eastern.startOfDay(for: $0.startTime), lastShown($0)] }
        let dates = [now] + Set(changes).filter { $0 > now }.sorted().prefix(30)
        return dates.map { date in
            Entry(date: date, events: Array(events.filter { lastShown($0) > date }.prefix(6)))
        }
    }

    /// An event makes way for the next one an hour after it starts, so a long
    /// one doesn't hide the rest. All-day ones, which start at midnight, get
    /// until noon.
    private static func lastShown(_ event: Event) -> Date {
        let hours: Double = event.isAllDay ? 12 : 1
        return min(event.startTime.addingTimeInterval(hours * 60 * 60), event.effectiveEnd)
    }
}
