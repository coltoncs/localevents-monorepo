import Foundation
import Testing
@testable import EventsCore

struct UpNextTests {
    private func at(_ text: String) -> Date { JSON.parseDate(text)! }

    @Test func movesThroughTheDay() throws {
        // An all-day event, then shows at 7:30 PM the same day and the next.
        let fair = try event(["ID": "fair", "StartTime": "2099-06-12T04:00:00Z", "EndTime": "2099-06-13T03:59:00Z"])
        let show = try event(["ID": "show", "StartTime": "2099-06-12T23:30:00Z", "EndTime": "2099-06-13T02:30:00Z"])
        let last = try event(["ID": "last", "StartTime": "2099-06-13T23:30:00Z", "EndTime": "2099-06-14T00:00:00Z"])
        let entries = UpNext.entries(for: [last, show, fair], now: at("2099-06-11T12:00:00Z"))
        #expect(entries.map(\.events.first?.id) == ["fair", "fair", "show", "last", "last", nil])
        #expect(entries[0].events.map(\.id) == ["fair", "show", "last"])
        #expect(entries.map(\.date) == [
            at("2099-06-11T12:00:00Z"), at("2099-06-12T04:00:00Z"), at("2099-06-12T16:00:00Z"),
            // An hour in, and midnight. The last is over sooner than that.
            at("2099-06-13T00:30:00Z"), at("2099-06-13T04:00:00Z"), at("2099-06-14T00:00:00Z"),
        ])
    }

    @Test func skipsWhatHasStarted() throws {
        let exhibit = try event(["ID": "exhibit", "StartTime": "2099-06-01T14:00:00Z", "EndTime": "2099-08-01T14:00:00Z"])
        let show = try event(["ID": "show", "StartTime": "2099-06-20T23:30:00Z", "EndTime": nil])
        let now = at("2099-06-12T12:00:00Z")
        #expect(UpNext.entries(for: [exhibit, show], now: now).first?.events.first?.id == "show")
        #expect(UpNext.entries(for: [exhibit], now: now) == [.init(date: now, events: [])])
        #expect(UpNext.entries(for: [], now: now) == [.init(date: now, events: [])])
    }

    @Test func briefDates() throws {
        let us = Locale(identifier: "en_US"), show = try event(["StartTime": "2099-06-12T23:30:00Z"])
        #expect(show.briefDate(now: at("2099-06-12T03:59:00Z"), locale: us) == "Jun 12")
        #expect(show.briefDate(now: at("2099-06-12T04:00:00Z"), locale: us)
            .replacingOccurrences(of: "\u{202F}", with: " ") == "7:30 PM")
    }
}
