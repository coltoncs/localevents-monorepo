import Foundation

// Events happen in the Triangle, so their dates are always shown and grouped
// in Eastern time, wherever the phone is. The server's date filters agree.

extension Calendar {
    public static let eastern: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        return calendar
    }()
}

extension Event {
    /// Scrapers store all-day events as midnight to 11:59 PM.
    public var isAllDay: Bool {
        guard let endTime else { return false }
        let start = Calendar.eastern.dateComponents([.hour, .minute], from: startTime)
        let end = Calendar.eastern.dateComponents([.hour, .minute], from: endTime)
        return start.hour == 0 && start.minute == 0 && end.hour == 23 && end.minute == 59
            && Calendar.eastern.isDate(startTime, inSameDayAs: endTime)
    }

    /// When the event is over. Some overnight events are stored with an end
    /// earlier than the start (12 PM to 2 AM), meaning the next day. Without an
    /// end, assumes two hours, so a show isn't "over" the minute it starts.
    public var effectiveEnd: Date {
        guard let endTime else { return startTime.addingTimeInterval(2 * 60 * 60) }
        return endTime < startTime ? endTime.addingTimeInterval(24 * 60 * 60) : endTime
    }

    public func isPast(now: Date = .now) -> Bool {
        effectiveEnd < now
    }

    /// For cards: "Fri, Jun 12 · 7:30 PM" or "Fri, Jun 12 · All Day".
    public func shortDate(locale: Locale = .current) -> String {
        let eastern = Date.FormatStyle(
            locale: locale, calendar: .eastern, timeZone: Calendar.eastern.timeZone)
        let day = startTime.formatted(eastern.weekday(.abbreviated).month(.abbreviated).day())
        return "\(day) · \(startText(locale: locale))"
    }

    /// "7:30 PM" or "All Day".
    public func startText(locale: Locale = .current) -> String {
        if isAllDay { return "All Day" }
        let eastern = Date.FormatStyle(
            locale: locale, calendar: .eastern, timeZone: Calendar.eastern.timeZone)
        return startTime.formatted(eastern.hour().minute())
    }

    /// The least that says when: "7:30 PM" on the day itself, "Jun 12" before.
    public func briefDate(now: Date = .now, locale: Locale = .current) -> String {
        if Calendar.eastern.isDate(startTime, inSameDayAs: now) { return startText(locale: locale) }
        let eastern = Date.FormatStyle(
            locale: locale, calendar: .eastern, timeZone: Calendar.eastern.timeZone)
        return startTime.formatted(eastern.month(.abbreviated).day())
    }

    /// For the event page: "Friday, June 12, 2099 · 7:30 PM – 10:30 PM". An
    /// event that ends days later shows both dates.
    public func longDate(locale: Locale = .current) -> String {
        let eastern = Date.FormatStyle(
            locale: locale, calendar: .eastern, timeZone: Calendar.eastern.timeZone)
        func day(_ date: Date) -> String {
            date.formatted(eastern.weekday(.wide).month(.wide).day().year())
        }
        func time(_ date: Date) -> String { date.formatted(eastern.hour().minute()) }

        if isAllDay { return "\(day(startTime)) · All Day" }
        let start = "\(day(startTime)) · \(time(startTime))"
        guard endTime != nil, effectiveEnd != startTime else { return start }
        // A night out that ends at 2 AM reads better without a second date.
        return effectiveEnd.timeIntervalSince(startTime) < 24 * 60 * 60
            ? "\(start) – \(time(effectiveEnd))"
            : "\(start) – \(day(effectiveEnd)) · \(time(effectiveEnd))"
    }

    /// Start and end for a calendar entry. All-day entries have no time zone,
    /// so their day is given in `calendar`, the phone's own.
    public func calendarDates(calendar: Calendar = .current) -> (start: Date, end: Date) {
        if isAllDay {
            let day = Calendar.eastern.dateComponents([.year, .month, .day], from: startTime)
            let start = calendar.date(from: day) ?? startTime
            return (start, start)
        }
        return (startTime, effectiveEnd)
    }

    public var webURL: URL {
        URL(string: "https://919events.com/events/\(id)")!
    }

    /// "1 Main St, Durham, NC 27701"
    public var fullAddress: String? {
        let region = [state, zip].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " ")
        let parts = [address, city, region].compactMap { $0 }.filter { !$0.isEmpty }
        return parts.isEmpty ? nil : parts.joined(separator: ", ")
    }

    /// "$25.00", "$25.00 – $40.00" or "Free". Nil when the price is unknown,
    /// which is not the same as free.
    public func priceText(locale: Locale = .current) -> String? {
        let usd = Decimal.FormatStyle.Currency(code: "USD", locale: locale)
        switch (priceMin, priceMax) {
        case let (low?, high?) where low != high: return "\(low.formatted(usd)) – \(high.formatted(usd))"
        case let (price?, _), let (nil, price?): return price.formatted(usd)
        case (nil, nil): return isFree ? "Free" : nil
        }
    }
}
