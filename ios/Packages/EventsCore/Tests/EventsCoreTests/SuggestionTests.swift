import Foundation
import Testing
@testable import EventsCore

struct SuggestionTests {
    private let now = JSON.parseDate("2099-06-01T16:00:00Z")!
    private let newPlace = Place(
        name: "New Hall", address: "2 Main St", city: "Cary", state: "NC", zip: "27511",
        coordinate: .init(latitude: 35.8, longitude: -78.7))

    /// What the server recorded from the contract test's request.
    private func accepted(_ name: String) throws -> [String: Any] {
        let json = try #require(try JSONSerialization.jsonObject(with: fixture(name)) as? [String: Any])
        return try #require(json["ProposedChanges"] as? [String: Any])
    }

    private func sent(_ suggestion: Suggestion) throws -> [String: Any] {
        try #require(try JSONSerialization.jsonObject(with: JSON.encoder.encode(suggestion)) as? [String: Any])
    }

    private func newEvent() throws -> EventDraft {
        var draft = EventDraft(now: now)
        draft.title = " New Show "
        draft.place = Place(try decode(Venue.self, "venue"))
        draft.start = JSON.parseDate("2099-06-12T23:30:00Z")!
        draft.end = JSON.parseDate("2099-06-13T02:30:00Z")!
        draft.categories = ["Music"]
        draft.genres = ["Rock"]
        draft.description.text = "Loud"
        draft.ticketLink = "tickets.test/a"
        draft.priceMin = Decimal(string: "19.99")
        draft.priceMax = 25
        return draft
    }

    @Test func newEventMatchesTheContract() throws {
        let draft = try newEvent()
        #expect(draft.problem(now: now) == nil)
        let body = try sent(draft.suggestion)
        #expect(body["target_type"] as? String == "event" && body["action"] as? String == "create")
        #expect(body["target_id"] == nil)

        let changes = try #require(body["proposed_changes"] as? [String: Any])
        var expected = try accepted("suggestion_event")
        expected["is_free"] = nil  // Left out, which means false.
        #expect(changes as NSDictionary == expected as NSDictionary)
    }

    @Test func startsTomorrowEvening() {
        #expect(EventDraft(now: now).start == JSON.parseDate("2099-06-02T23:00:00Z"))
    }

    @Test func problems() throws {
        func problem(_ change: (inout EventDraft) -> Void) throws -> EventDraft.Problem? {
            var draft = try newEvent()
            change(&draft)
            return draft.problem(now: now)
        }
        #expect(try problem { $0.title = "  " } == .title)
        #expect(try problem { $0.place = nil } == .place)
        #expect(try problem { $0.place?.name = "" } == .place)
        #expect(try problem { $0.start = now.addingTimeInterval(-60) } == .past)
        #expect(try problem { $0.end = $0.start } == .endsBeforeStart)
        #expect(try problem { $0.ticketLink = "at the door" } == .ticketLink)
        #expect(try problem { $0.ticketLink = "javascript://x.y" } == .ticketLink)
        #expect(try problem { $0.priceMax = 5 } == .prices)
        #expect(try problem { $0.priceMax = 5; $0.isFree = true } == nil)
    }

    @Test func editsSendOnlyWhatChanged() throws {
        let original = try event()
        var draft = EventDraft(editing: original)
        #expect(draft.changes.isEmpty && draft.problem(now: now) == .nothingChanged)

        draft.title = "Better"
        draft.end = nil
        draft.isFree = true
        #expect(draft.changes == [
            "title": .text("Better"), "end_time": .empty, "is_free": .flag(true),
            "price_min": .empty, "price_max": .empty,
        ])
        let body = try sent(draft.suggestion)
        #expect(body["target_id"] as? String == original.id && body["action"] as? String == "edit")
        #expect((body["proposed_changes"] as? [String: Any])?["end_time"] is NSNull)
    }

    /// The server moves the event to another venue only if it gets coordinates.
    @Test func renamingOrMovingThePlace() throws {
        var draft = EventDraft(editing: try event())
        draft.place?.name = "The Contract Hall"
        #expect(draft.changes == ["venue_name": .text("The Contract Hall")])
        draft.place = newPlace
        #expect(draft.changes == [
            "venue_name": .text("New Hall"), "address": .text("2 Main St"), "city": .text("Cary"),
            "zip": .text("27511"), "latitude": .degrees(35.8), "longitude": .degrees(-78.7),
        ])
    }

    @Test func barestEventCanBeCorrected() throws {
        var draft = EventDraft(editing: try decode(Event.self, "event_minimal"))
        draft.title = "Better"
        #expect(draft.problem(now: now) == nil && draft.changes == ["title": .text("Better")])
    }

    @Test func overnightEventsAreUnchanged() throws {
        let draft = EventDraft(editing: try event(["EndTime": "2099-06-12T06:00:00Z"]))
        #expect(draft.changes.isEmpty)
    }

    @Test func descriptions() {
        var plain = DescriptionDraft(html: "<p>One &amp; two</p><p>Three</p>")
        #expect(plain.isEditable && plain.text == "One & two\n\nThree" && plain.changedHTML == nil)
        plain.text = "1 < 2 & 3\nfour\n\nfive\n"
        #expect(plain.changedHTML == "<p>1 &lt; 2 &amp; 3<br>four</p><p>five</p>")
        plain.text = ""
        #expect(plain.changedHTML == "")

        // Editing these as plain text would throw away the formatting.
        #expect(!DescriptionDraft(html: #"<p>See <a href="https://a.test">this</a></p>"#).isEditable)
        #expect(!DescriptionDraft(html: "<ul><li>One</li></ul>").isEditable)
    }

    @Test func venueEdits() throws {
        let venue = try decode(Venue.self, "venue")
        var draft = VenueDraft(editing: venue)
        #expect(!draft.canSend)
        draft.name = "New Hall"
        draft.address = "2 Main St"
        draft.city = "Cary"
        draft.state = "SC"
        draft.zip = "27511"
        draft.hours = "Daily"
        draft.description.text = "Big"
        #expect(draft.canSend)
        let changes = try #require(try sent(draft.suggestion)["proposed_changes"] as? [String: Any])
        #expect(Set(changes.keys) == Set(try accepted("suggestion_venue").keys))
    }

    /// Suggestions carry the account when there is one, but don't need it.
    @Test func sendsWithOrWithoutAnAccount() async throws {
        let suggestion = try newEvent().suggestion
        let server = StubServer(status: 201, body: try fixture("suggestion_event"))
        try await server.client(token: "abc").send(suggestion)
        try await server.client().send(suggestion)
        let broken = APIClient(
            baseURL: URL(string: "https://api.test")!, token: { throw URLError(.timedOut) },
            transport: { await server.respond(to: $0) })
        try await broken.send(suggestion)
        let tokens = await server.requests.map { $0.value(forHTTPHeaderField: "Authorization") }
        #expect(tokens == ["Bearer abc", nil, nil])
    }

    @Test func venueList() async throws {
        let server = StubServer(body: try fixture("venues"))
        #expect(try await server.client().venues(in: Triangle.everywhere).map(\.name) == ["Contract Hall"])
    }
}
