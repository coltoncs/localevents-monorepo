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
    /// earlier than the start (12 PM to 2 AM), meaning the next day.
    public var effectiveEnd: Date {
        guard let endTime else { return startTime }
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
        let time = isAllDay ? "All Day" : startTime.formatted(eastern.hour().minute())
        return "\(day) · \(time)"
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
