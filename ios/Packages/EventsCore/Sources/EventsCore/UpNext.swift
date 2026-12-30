import Foundation

/// The next saved event, for the watch face.
public enum UpNext {
    public struct Entry: Equatable, Sendable {
        /// When to start showing this.
        public let date: Date
        /// Nil when nothing is coming up.
        public let event: Event?
    }

    /// What to show from now on. Watch faces are drawn ahead of time, so this
    /// covers the changes to come: the next event, and midnight, when an
    /// event's date becomes a time.
    public static func entries(for events: [Event], now: Date = .now) -> [Entry] {
        let events = events.sorted { $0.startTime < $1.startTime }
        let changes = events.flatMap { [Calendar.eastern.startOfDay(for: $0.startTime), lastShown($0)] }
        let dates = [now] + Set(changes).filter { $0 > now }.sorted().prefix(30)
        return dates.map { date in
            Entry(date: date, event: events.first { lastShown($0) > date })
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
