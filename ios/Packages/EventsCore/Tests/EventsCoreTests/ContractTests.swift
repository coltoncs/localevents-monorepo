import Foundation
import Testing
@testable import EventsCore

/// Every response the server's contract test pins must decode.
struct ContractTests {
    @Test func fullEvent() throws {
        let event = try decode(Event.self, "event_full")
        #expect(event.title == "Full Event")
        #expect(event.categories == ["Music", "Nightlife"])
        #expect(event.genres == ["Rock"])
        #expect(event.priceMin == Decimal(string: "25.5"))
        #expect(event.priceMax == 40)
        #expect(event.startTime == Date(timeIntervalSince1970: 4_084_990_200))
        #expect(event.endTime == Date(timeIntervalSince1970: 4_085_001_000))
        #expect(event.imageURL != nil && event.ticketURL != nil)
        #expect(event.venueID != nil && event.seriesID != nil)
        #expect(event.isFeatured && !event.isFree)
    }

    @Test func minimalEvent() throws {
        let event = try decode(Event.self, "event_minimal")
        #expect(event.categories.isEmpty && event.genres.isEmpty)
        #expect(event.endTime == nil && event.venueName == nil && event.priceMin == nil)
        #expect(event.isFree)
    }

    @Test func lists() throws {
        let page = try decode(EventPage.self, "events")
        #expect(page.events.count == 2 && page.total == 2)
        #expect(try decode(EventPage.self, "events_empty").events.isEmpty)
        #expect(try decode(EventList.self, "events_map").events.count == 2)
        #expect(try decode(EventList.self, "events_featured").events.count == 1)
        #expect(try decode([Event].self, "event_series").count == 1)
        #expect(try decode([Event].self, "saved").count == 1)
        #expect(try decode([Event].self, "saved_empty").isEmpty)
    }

    @Test func account() throws {
        #expect(try decode(User.self, "me_new").defaultLatitude == nil)
        #expect(try decode(User.self, "me_updated").defaultRadiusMiles == 15)
        #expect(try decode(SaveCount.self, "save_count").count == 1)
        #expect(try decode(Venue.self, "venue").name == "Contract Hall")

        let recommendations = try decode(Recommendations.self, "recommendations_learning")
        #expect(recommendations.status == .learning && recommendations.savesRemaining == 4)

        #expect(try decode(NotificationSettings.self, "notifications_default").preferredCategories.isEmpty)
        let settings = try decode(NotificationSettings.self, "notifications_updated")
        #expect(settings.digestFormat == .bulk && settings.emailStyle == .compact)
        #expect(settings.preferredCategories == ["Music"])
    }

    @Test func eventsSurviveTheOfflineCache() throws {
        for name in ["event_full", "event_minimal"] {
            let event = try decode(Event.self, name)
            #expect(try JSON.decoder.decode(Event.self, from: JSON.encoder.encode(event)) == event)
        }
    }

    @Test(arguments: [
        ("0.9.9", true), ("1.0.0", false), ("1.10.0", false), ("2.0", false),
    ])
    func minimumVersion(version: String, needsUpdate: Bool) throws {
        #expect(try decode(AppConfig.self, "app_config").requiresUpdate(from: version) == needsUpdate)
    }

    @Test(arguments: [
        ("2026-01-02T03:04:05Z", 1_767_323_045.0),
        ("2026-01-02T03:04:05.5Z", 1_767_323_045.5),
        ("2026-01-02T03:04:05.678901Z", 1_767_323_045.678901),
        ("2026-01-01T22:04:05.5-05:00", 1_767_323_045.5),
    ])
    func dates(text: String, seconds: Double) throws {
        let date = try #require(JSON.parseDate(text))
        #expect(abs(date.timeIntervalSince1970 - seconds) < 0.00001)
    }

    @Test func badDateIsRejected() {
        #expect(JSON.parseDate("tomorrow") == nil)
        #expect(JSON.parseDate("2026-01-02T03:04:05.Z") == nil)
    }
}
