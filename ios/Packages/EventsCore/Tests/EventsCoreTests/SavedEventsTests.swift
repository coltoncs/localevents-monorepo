import Foundation
import Testing
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import EventsCore

@MainActor
struct SavedEventsTests {
    private let file = FileManager.default.temporaryDirectory
        .appending(path: "saved-\(UUID().uuidString)/saved.json")

    private func online() throws -> StubServer { StubServer(body: try fixture("saved")) }
    private var offline: StubServer { StubServer(status: 500) }

    @Test func survivesBeingOffline() async throws {
        let first = SavedEvents(api: try online().client(), file: file)
        first.open(for: "ann")
        await first.refresh()
        #expect(first.phase == .loaded)
        let saved = first.events
        #expect(!saved.isEmpty)
        #expect(SavedEvents.events(in: file) == saved)

        let later = SavedEvents(api: offline.client(), file: file)
        later.open(for: "ann")
        await later.refresh()
        #expect(later.events == saved)
        #expect(later.phase == .failed("Something went wrong. Try again in a moment."))
    }

    @Test func copyIsOnlyForItsOwner() async throws {
        let store = SavedEvents(api: try online().client(), file: file)
        store.open(for: "ann")
        await store.refresh()

        store.open(for: "bob")
        #expect(store.events.isEmpty && store.phase == .loading)

        store.close()
        store.open(for: "ann")
        #expect(!store.events.isEmpty)

        store.erase()
        #expect(SavedEvents.events(in: file).isEmpty)
        #expect(store.phase == .signedOut && !FileManager.default.fileExists(atPath: file.path()))
        store.open(for: "ann")
        #expect(store.events.isEmpty)
    }

    @Test func savingAndUnsaving() async throws {
        let server = StubServer()
        let store = SavedEvents(api: server.client(), file: file)
        store.open(for: "ann")
        let late = try event(["ID": "late", "StartTime": "2099-07-01T00:00:00Z"])
        let early = try event(["ID": "early", "StartTime": "2099-06-01T00:00:00Z"])
        try await store.toggle(late)
        try await store.toggle(early)
        try await store.save(early)
        #expect(store.events.map(\.id) == ["early", "late"])

        try await store.toggle(early)
        #expect(!store.contains("early"))
        let requests = await server.requests.map { "\($0.httpMethod!) \($0.url!.path())" }
        #expect(requests == [
            "POST /api/me/saved/late", "POST /api/me/saved/early", "DELETE /api/me/saved/early",
        ])
    }

    @Test func failedChangesAreUndone() async throws {
        let store = SavedEvents(api: offline.client(), file: file)
        store.open(for: "ann")
        let event = try event()
        await #expect(throws: APIError.self) { try await store.toggle(event) }
        #expect(store.events.isEmpty)
    }

    @Test func homeArea() throws {
        #expect(try decode(User.self, "me_new").homeArea == nil)
        let home = try #require(try decode(User.self, "me_updated").homeArea)
        #expect(home.center.latitude != 0 && home.radiusMiles > 0)
    }
}
