import Foundation

public enum DateFilter: Hashable, Sendable {
    /// Everything from today on.
    case any
    case today
    case tomorrow
    /// Friday to Sunday.
    case weekend
    case nextSevenDays
    /// Both days included.
    case range(Date, Date)

    public static let presets: [DateFilter] = [.any, .today, .tomorrow, .weekend, .nextSevenDays]

    /// First and last day, in Eastern time. Worked out when needed, so "today"
    /// stays right if the app is left open past midnight.
    public func days(now: Date = .now) -> (first: Date, last: Date)? {
        let calendar = Calendar.eastern
        let today = calendar.startOfDay(for: now)
        func day(_ offset: Int) -> Date { calendar.date(byAdding: .day, value: offset, to: today)! }

        switch self {
        case .any:
            return nil
        case .today:
            return (today, today)
        case .tomorrow:
            return (day(1), day(1))
        case .weekend:
            let weekday = calendar.component(.weekday, from: today)  // Sunday is 1, Friday is 6.
            let untilSunday = (8 - weekday) % 7
            return (day(max(0, untilSunday - 2)), day(untilSunday))
        case .nextSevenDays:
            return (today, day(6))
        case .range(let first, let last):
            return (min(first, last), max(first, last))
        }
    }
}
