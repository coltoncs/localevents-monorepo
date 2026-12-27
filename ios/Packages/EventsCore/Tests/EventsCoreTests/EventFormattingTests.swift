import Foundation
import Testing
@testable import EventsCore

struct EventFormattingTests {
    let us = Locale(identifier: "en_US")

    /// Newer systems put a narrow no-break space before AM/PM.
    func plain(_ text: String) -> String {
        text.replacingOccurrences(of: "\u{202F}", with: " ")
    }

    @Test func datesAreEastern() throws {
        // 23:30 UTC is 7:30 PM in Raleigh.
        #expect(plain(try event().shortDate(locale: us)) == "Fri, Jun 12 · 7:30 PM")
    }

    @Test func allDay() throws {
        let allDay = try event(["StartTime": "2099-06-12T04:00:00Z", "EndTime": "2099-06-13T03:59:00Z"])
        #expect(allDay.isAllDay)
        #expect(allDay.shortDate(locale: us) == "Fri, Jun 12 · All Day")
        #expect(try !event().isAllDay)
        #expect(try !event(["StartTime": "2099-06-12T04:00:00Z", "EndTime": nil]).isAllDay)
        // Midnight to 11:59 PM, but days apart.
        #expect(try !event(["StartTime": "2099-06-12T04:00:00Z", "EndTime": "2099-06-15T03:59:00Z"]).isAllDay)
    }

    @Test func past() throws {
        func at(_ text: String) -> Date { JSON.parseDate(text)! }
        #expect(try !event().isPast(now: at("2099-06-13T02:00:00Z")))
        #expect(try event().isPast(now: at("2099-06-13T03:00:00Z")))

        let noEnd = try event(["EndTime": nil])
        #expect(noEnd.isPast(now: at("2099-06-12T23:31:00Z")))

        // Noon to 2 AM, stored with both on the same date.
        let overnight = try event(["StartTime": "2099-06-12T16:00:00Z", "EndTime": "2099-06-12T06:00:00Z"])
        #expect(!overnight.isPast(now: at("2099-06-13T05:00:00Z")))
        #expect(overnight.isPast(now: at("2099-06-13T07:00:00Z")))
    }

    @Test func price() throws {
        func text(_ low: Double?, _ high: Double?, free: Bool = false) throws -> String? {
            try event(["PriceMin": low, "PriceMax": high, "IsFree": free]).priceText(locale: us)
        }
        #expect(try text(25.5, 40) == "$25.50 – $40.00")
        #expect(try text(25, 25) == "$25.00")
        #expect(try text(nil, 40) == "$40.00")
        #expect(try text(10, nil) == "$10.00")
        #expect(try text(nil, nil, free: true) == "Free")
        #expect(try text(nil, nil) == nil)
    }
}
