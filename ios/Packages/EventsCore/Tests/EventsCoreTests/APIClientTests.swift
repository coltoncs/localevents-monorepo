import Foundation
import Testing
@testable import EventsCore

struct APIClientTests {
    @Test func buildsEventSearch() async throws {
        let server = StubServer(body: try fixture("events"))
        var query = EventQuery(area: Triangle.cities[1])
        // 1 AM UTC on the 13th is still the 12th in Raleigh.
        query.dates = .range(
            JSON.parseDate("2099-06-13T01:00:00Z")!, JSON.parseDate("2099-06-14T16:00:00Z")!)
        query.categories = ["Music", "Food & Drink"]
        query.search = " r+b "
        query.sort = .priceAscending
        _ = try await server.client(token: "abc").events(query, page: 2)

        let request = try #require(await server.requests.first)
        #expect(request.url?.absoluteString == "https://api.test/api/events"
            + "?lat=35.994&lng=-78.8986&radius=20.0&date=2099-06-12&end_date=2099-06-14"
            + "&category=Food%20%26%20Drink,Music&search=r%2Bb&sort=price_asc&limit=20&page=2")
        // Browsing must not depend on Clerk, even when signed in.
        #expect(request.value(forHTTPHeaderField: "Authorization") == nil)
    }

    @Test func sendsToken() async throws {
        let server = StubServer(status: 201, body: try fixture("save"))
        try await server.client(token: "abc").save(eventID: "e1")

        let request = try #require(await server.requests.first)
        #expect(request.httpMethod == "POST")
        #expect(request.url?.path() == "/api/me/saved/e1")
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer abc")
    }

    @Test func acceptsEmptyResponse() async throws {
        try await StubServer(status: 204).client(token: "abc").deleteAccount()
    }

    @Test func reportsServerErrors() async throws {
        let missing = StubServer(status: 404, body: try fixture("event_not_found"))
        await #expect(throws: APIError.status(404, message: "event not found")) {
            try await missing.client().event("gone")
        }
        let proxy = StubServer(status: 502, body: Data("<html>".utf8))
        await #expect(throws: APIError.status(502, message: "")) {
            try await proxy.client().event("e1")
        }
    }

    @Test func notificationUpdateSendsEveryField() async throws {
        let server = StubServer(body: try fixture("notifications_updated"))
        var settings = try decode(NotificationSettings.self, "notifications_default")
        settings.emailEnabled = true
        settings.preferredCategories = ["Arts"]
        _ = try await server.client(token: "abc").update(settings)

        let body = try #require(await server.requests.first?.httpBody)
        let json = try #require(try JSONSerialization.jsonObject(with: body) as? [String: Any])
        #expect(Set(json.keys) == [
            "email_enabled", "sms_enabled", "digest_format", "email_style", "preferred_categories",
            "push_enabled",
        ])
        #expect(json["email_enabled"] as? Bool == true)
        #expect(json["preferred_categories"] as? [String] == ["Arts"])
    }
}
