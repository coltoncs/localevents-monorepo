import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import Testing
@testable import EventsCore

struct PostingTests {
    private let now = JSON.parseDate("2099-06-01T16:00:00Z")!

    private func json(_ value: some Encodable) throws -> [String: Any] {
        try #require(try JSONSerialization.jsonObject(with: JSON.encoder.encode(value)) as? [String: Any])
    }

    private func json(_ data: Data?) throws -> [String: Any] {
        let data = try #require(data)
        return try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    @Test func whoCanPostAndEdit() throws {
        let mine = try event()
        let someoneElses = try decode(Event.self, "event_minimal")
        let author = try decode(User.self, "me_author")
        #expect(author.canPostEvents && !author.isAdmin)
        #expect(author.canEdit(mine) && !author.canEdit(someoneElses))
        // The same person before they were approved.
        let user = try decode(User.self, "me_updated")
        #expect(!user.canPostEvents && !user.canEdit(mine))
        let admin = try JSON.decoder.decode(User.self, from: Data(#"{"ID": "a", "Role": "admin"}"#.utf8))
        #expect(admin.canPostEvents && admin.canEdit(mine) && admin.canEdit(someoneElses))
    }

    @Test func applications() async throws {
        let sent = try decode(AuthorApplication.self, "application")
        #expect(sent.status == .pending && sent.reviewNotes == nil)
        let none = StubServer(status: 404, body: try fixture("application_none"))
        #expect(try await none.client(token: "abc").authorApplication() == nil)

        var form = ApplicationForm(email: "pat@example")
        form.name = " Pat Lee "
        form.experience = "Shows"
        #expect(!form.canSend)
        form.email = "pat@example.com "
        #expect(form.canSend)
        #expect(try json(form) as NSDictionary == [
            "full_name": "Pat Lee", "email": "pat@example.com", "experience": "Shows", "bio": "",
        ])
    }

    /// Saving an event as it is must not lose anything, since the server
    /// replaces all of it.
    @Test func unchangedEventKeepsEveryField() throws {
        let fields = try json(EventDraft(editing: try decode(Event.self, "event_edited")).fields)
        // The request that the contract test sent to get this event.
        #expect(fields as NSDictionary == [
            "title": "New Show", "venue_name": "Contract Hall", "venue_id": "00000000-0000-4000-8000-000000000002",
            "address": "1 Main St", "city": "Durham", "state": "NC", "zip": "27701",
            "latitude": 35.994, "longitude": -78.8986,
            "start_time": "2099-06-12T23:30:00Z", "end_time": "2099-06-13T02:30:00Z",
            "categories": ["Music"], "genre": ["Rock"], "description": "<p>Loud</p>",
            "image_url": "https://img.test/b.jpg", "ticket_url": "https://tickets.test/a",
            "is_free": false, "price_min": 19.99, "price_max": 25,
        ])
        // Formatting the app can't edit is kept too.
        let full = EventDraft(editing: try event())
        #expect(!full.description.isEditable)
        #expect(full.fields["description"] == .text("<p>Loud &amp; <strong>live</strong></p>"))
    }

    @Test func clearedFieldsAreLeftOut() throws {
        var draft = EventDraft(editing: try event())
        #expect(draft.problem(now: now) == .nothingChanged)
        draft.imageURL = nil
        #expect(draft.problem(now: now) == nil)
        draft.end = nil
        draft.ticketLink = ""
        draft.isFree = true
        draft.categories = []
        let fields = draft.fields
        for key in ["image_url", "end_time", "ticket_url", "price_min", "price_max"] { #expect(fields[key] == nil) }
        #expect(fields["is_free"] == .flag(true) && fields["genre"] == .list([]))
    }

    /// Suggestions can't change these, so they must not look like a change.
    @Test func suggestionsIgnoreGenresAndPhotos() throws {
        var draft = EventDraft(editing: try event())
        draft.genres = ["Jazz"]
        draft.imageURL = nil
        #expect(draft.changes.isEmpty)
    }

    @Test func anotherNameIsAnotherVenue() throws {
        var draft = EventDraft(editing: try event())
        #expect(draft.fields["venue_id"] != nil)
        draft.place?.name = "Upstairs"
        #expect(draft.fields["venue_id"] == nil)
        draft.place = Place(try decode(Venue.self, "venue"))
        #expect(draft.fields["venue_id"] == .text("00000000-0000-4000-8000-000000000002"))
    }

    @Test func copies() throws {
        let original = try event()
        let copy = EventDraft(copying: original, now: now)
        #expect(copy.original == nil && copy.title == "Full Event" && copy.problem(now: now) == nil)
        // Tomorrow, 7:30 to 10:30 PM like the original.
        #expect(copy.start == JSON.parseDate("2099-06-02T23:30:00Z"))
        #expect(copy.end == JSON.parseDate("2099-06-03T02:30:00Z"))
    }

    @Test func severalDates() async throws {
        var draft = EventDraft(copying: try event(), now: JSON.parseDate("2099-10-25T16:00:00Z")!)
        draft.addDate()
        // The clocks go back in between, but it still starts at 7:30 PM.
        #expect(draft.dates.map { $0["start_time"] } == [
            .text("2099-10-26T23:30:00Z"), .text("2099-11-03T00:30:00Z"),
        ])
        #expect(draft.dates[1]["end_time"] == .text("2099-11-03T03:30:00Z"))
        #expect(draft.problem(now: now) == nil)

        let server = StubServer(status: 201, body: try fixture("event_series"))
        try await server.client(token: "abc").post(draft)
        let request = try #require(await server.requests.first)
        #expect(request.url?.path == "/api/events/series" && request.httpMethod == "POST")
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer abc")
        let body = try json(request.httpBody)
        #expect((body["base"] as? [String: Any])?["title"] as? String == "Full Event")
        #expect((body["instances"] as? [Any])?.count == 2)

        draft.moreStarts = [draft.start]
        #expect(draft.problem(now: now) == .repeatedDate)
        draft.moreStarts = [now.addingTimeInterval(-60)]
        #expect(draft.problem(now: now) == .past)
    }

    @Test func requests() async throws {
        let server = StubServer(body: Data())
        let api = server.client(token: "abc")
        var draft = EventDraft(editing: try event())
        draft.title = "Better"
        try await api.saveChanges(draft)
        try await api.saveChanges(draft, wholeSeries: true)
        try await api.post(EventDraft(copying: try event()))
        try await api.deleteEvent("e1")
        try await api.approveSuggestion("s1")
        try await api.rejectSuggestion("s2")
        let sent = await server.requests
        #expect(sent.map { "\($0.httpMethod!) \($0.url!.path)" } == [
            "PUT /api/events/00000000-0000-4000-8000-000000000004",
            "PUT /api/events/series/00000000-0000-4000-8000-000000000003",
            "POST /api/events", "DELETE /api/events/e1",
            "POST /api/suggestions/s1/approve", "POST /api/suggestions/s2/reject",
        ])
        #expect(sent.allSatisfy { $0.value(forHTTPHeaderField: "Authorization") == "Bearer abc" })
    }

    @Test func venueKeepsEveryField() throws {
        let venue = try decode(Venue.self, "venue_edited")
        #expect(try json(VenueDraft(editing: venue).fields) as NSDictionary == [
            "name": "New Hall", "address": "2 Main St", "city": "Cary", "state": "NC", "zip": "27511",
            "hours": "Daily", "description": "<p>Big</p>", "latitude": 35.994, "longitude": -78.8986,
        ])
    }

    /// The account's token must not be sent to the storage service.
    @Test func uploads() async throws {
        actor Storage {
            var requests: [URLRequest] = []
            func respond(to request: URLRequest) throws -> (Data, URLResponse) {
                requests.append(request)
                let body = switch request.url!.path {
                case "/api/images/presign": try fixture("image_presign")
                case "/api/images/confirm": try fixture("image_confirm")
                default: Data()
                }
                return (body, HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!)
            }
        }
        let storage = Storage()
        let api = APIClient(
            baseURL: URL(string: "https://api.test")!, token: { "abc" }, transport: { try await storage.respond(to: $0) })
        #expect(try await api.upload(jpeg: Data([1, 2, 3])) == "https://img.test/users/user_contract/photo.jpg")

        let requests = await storage.requests
        #expect(requests.count == 3)
        #expect(requests[1].httpMethod == "PUT" && requests[1].httpBody == Data([1, 2, 3]))
        #expect(requests[1].url?.host() == "storage.test")
        #expect(requests[1].value(forHTTPHeaderField: "Authorization") == nil)
        #expect(requests[1].value(forHTTPHeaderField: "Content-Type") == "image/jpeg")
        #expect(try json(requests[2].httpBody)["size_bytes"] as? Int == 3)
    }

    @Test func correctionsInWords() throws {
        let suggestions = try decode([PendingSuggestion].self, "my_suggestions")
        #expect(suggestions.map(\.eventTitle) == ["Full Event", "Full Event"])
        let lines = suggestions[0].lines(locale: Locale(identifier: "en_US"))
        let words = Dictionary(uniqueKeysWithValues: lines.map { ($0.label, $0.value) })
        #expect(words["Title"] == "Fuller Event" && words["Ends"] == "Removed" && words["Map location"] == "Moved")
        #expect(words["Price from"] == "$19.99" && words["Free"] == "No" && words["Description"] == "Louder")
        #expect(words["Starts"]?.contains("Jun 12, 2099") == true && words["Starts"]?.contains("8:00") == true)
        #expect(lines.count == 8)
    }

    @Test func lists() throws {
        #expect(try decode([Event].self, "my_events").count == 2)
        #expect(try decode([Event].self, "series_edited").count == 1)
        #expect(try decode(Event.self, "event_created").submittedBy == "00000000-0000-4000-8000-000000000001")
    }
}
