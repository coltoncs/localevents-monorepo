import Foundation
import Testing
@testable import EventsCore

struct DeepLinkTests {
    private let id = "0b5c1f0e-1111-4222-8333-444455556666"

    @Test func webLinks() {
        func link(_ text: String) -> DeepLink? { DeepLink(url: URL(string: text)!) }
        #expect(link("https://919events.com/events/\(id)") == .event(id: id))
        #expect(link("https://919events.com/events/\(id.uppercased())?utm_source=email") == .event(id: id))
        #expect(link("https://www.919events.com/venues/\(id)/") == .venue(id: id))
        #expect(link("https://919events.com/events/\(id)/edit") == nil)
        #expect(link("https://919events.com/events/in/raleigh") == nil)
        #expect(link("https://919events.com/events/raleigh") == nil)
        #expect(link("https://example.com/events/\(id)") == nil)
        #expect(link("com.919events.app://callback") == nil)
    }

    @Test func notifications() {
        #expect(DeepLink(notification: ["event": id]) == .event(id: id))
        #expect(DeepLink(notification: ["open": "week", "aps": [:] as [String: String]]) == .week)
        #expect(DeepLink(notification: ["open": "something new"]) == nil)
    }
}

struct ReminderTests {
    private func at(_ text: String) -> Date { JSON.parseDate(text)! }

    @Test func timedEvents() throws {
        // 7:30 PM Eastern.
        let show = try event(["StartTime": "2099-06-12T23:30:00Z"])
        let now = at("2099-06-01T00:00:00Z")
        func date(_ lead: Reminder.Lead) -> Date? { Reminder.plan(for: [show], lead: lead, now: now).first?.date }
        #expect(date(.hour) == at("2099-06-12T22:30:00Z"))
        #expect(date(.threeHours) == at("2099-06-12T20:30:00Z"))
        #expect(date(.day) == at("2099-06-11T23:30:00Z"))
        // Too late to remind.
        #expect(Reminder.plan(for: [show], lead: .hour, now: at("2099-06-12T22:31:00Z")).isEmpty)
    }

    @Test func dayBeforeAClockChange() throws {
        // Clocks go forward on March 8, 2099. Noon Eastern both days.
        let show = try event(["StartTime": "2099-03-08T16:00:00Z", "EndTime": nil])
        let plan = Reminder.plan(for: [show], lead: .day, now: at("2099-03-01T00:00:00Z"))
        #expect(plan.first?.date == at("2099-03-07T17:00:00Z"))
    }

    @Test func allDayEventsRemindAtNine() throws {
        // Midnight to 11:59 PM Eastern.
        let fair = try event(["StartTime": "2099-06-12T04:00:00Z", "EndTime": "2099-06-13T03:59:00Z"])
        try #require(fair.isAllDay)
        let now = at("2099-06-01T00:00:00Z")
        #expect(Reminder.plan(for: [fair], lead: .hour, now: now).first?.date == at("2099-06-12T13:00:00Z"))
        #expect(Reminder.plan(for: [fair], lead: .day, now: now).first?.date == at("2099-06-11T13:00:00Z"))
    }

    @Test func keepsTheSoonest() throws {
        let events = try (1...70).reversed().map {
            try event(["ID": "e\($0)", "StartTime": "2099-07-01T00:\(String(format: "%02d", $0 % 60)):0\($0 / 60)Z"])
        }
        let plan = Reminder.plan(for: events, lead: .hour, now: at("2099-06-01T00:00:00Z"))
        #expect(plan.count == 60)
        #expect(plan.map(\.date) == plan.map(\.date).sorted())
        #expect(plan.first?.body.contains("Contract Hall") == true)
    }
}
