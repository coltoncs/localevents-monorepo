import Foundation
import Testing
@testable import EventsCore

struct DateFilterTests {
    private func days(_ filter: DateFilter, on date: String) throws -> String {
        // 9 PM Eastern, when it is already the next day in UTC.
        let now = try #require(JSON.parseDate("\(date)T21:00:00-05:00"))
        let days = try #require(filter.days(now: now))
        return "\(EventQuery.day(days.first)) \(EventQuery.day(days.last))"
    }

    @Test func presets() throws {
        #expect(DateFilter.any.days() == nil)
        #expect(try days(.today, on: "2026-12-30") == "2026-12-30 2026-12-30")
        #expect(try days(.tomorrow, on: "2026-12-31") == "2027-01-01 2027-01-01")
        #expect(try days(.nextSevenDays, on: "2026-12-30") == "2026-12-30 2027-01-05")
    }

    /// December 28, 2026 is a Monday.
    @Test(arguments: [
        ("2026-12-28", "2027-01-01 2027-01-03"),
        ("2026-12-31", "2027-01-01 2027-01-03"),
        ("2027-01-01", "2027-01-01 2027-01-03"),
        ("2027-01-02", "2027-01-02 2027-01-03"),
        ("2027-01-03", "2027-01-03 2027-01-03"),
    ])
    func weekend(today: String, expected: String) throws {
        #expect(try days(.weekend, on: today) == expected)
    }

    @Test func rangeInEitherOrder() throws {
        let first = Date(timeIntervalSince1970: 0), last = Date(timeIntervalSince1970: 1_000_000)
        #expect(try #require(DateFilter.range(last, first).days()) == (first, last))
    }
}
