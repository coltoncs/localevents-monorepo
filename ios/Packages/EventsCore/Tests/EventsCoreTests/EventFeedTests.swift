import Foundation
import Testing
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import EventsCore

/// Serves pages from a list of event IDs, like the server does.
private actor PagedServer {
    var ids: [String]
    var isDown = false
    private var pastIDs: Set<String> = []
    private(set) var requestCount = 0

    init(count: Int) {
        ids = (1...count).map { "e\($0)" }
    }

    func insertAtFront(_ id: String) { ids.insert(id, at: 0) }
    func setPast(_ ids: Set<String>) { pastIDs = ids }
    func setDown(_ down: Bool) { isDown = down }

    func respond(to request: URLRequest) async throws -> (Data, URLResponse) {
        requestCount += 1
        let items = URLComponents(url: request.url!, resolvingAgainstBaseURL: false)!.queryItems!
        func value(_ name: String) -> String? { items.first { $0.name == name }?.value }
        if value("search") == "slow" { try? await Task.sleep(for: .milliseconds(200)) }
        if isDown { throw URLError(.notConnectedToInternet) }

        let start = (Int(value("page")!)! - 1) * Int(value("limit")!)!
        let events = try ids.dropFirst(start).prefix(20).map { id in
            var json = try JSONSerialization.jsonObject(with: fixture("event_minimal")) as! [String: Any]
            json["ID"] = id
            json["Title"] = value("search") ?? "event"
            if pastIDs.contains(id) { json["StartTime"] = "2020-01-01T00:00:00Z" }
            return json
        }
        let body = try JSONSerialization.data(withJSONObject: ["events": events, "total": ids.count])
        return (body, HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!)
    }

    nonisolated var api: APIClient {
        APIClient(baseURL: URL(string: "https://api.test")!, transport: { try await self.respond(to: $0) })
    }
}

@MainActor
struct EventFeedTests {
    private let query = EventQuery(area: Triangle.everywhere)

    @Test func loadsEveryPageOnce() async {
        let server = PagedServer(count: 45)
        let feed = EventFeed(api: server.api)
        await feed.show(query)
        #expect(feed.phase == .loaded && feed.events.count == 20 && feed.total == 45)

        // A new event pushes the last one of page 1 onto page 2.
        await server.insertAtFront("new")
        await feed.loadMore()
        await feed.loadMore()
        #expect(feed.events.map(\.id) == (1...45).map { "e\($0)" })
        #expect(!feed.hasMore)

        await feed.loadMore()
        #expect(await server.requestCount == 3)
    }

    @Test func finishedEventsAreHidden() async {
        let server = PagedServer(count: 25)
        await server.setPast(Set((1...20).map { "e\($0)" }))
        let feed = EventFeed(api: server.api)
        await feed.show(query)
        #expect(feed.events.isEmpty && feed.hasMore)

        await feed.loadMore()
        #expect(feed.events.map(\.id) == (21...25).map { "e\($0)" })
    }

    @Test func returningToTheScreenKeepsResults() async {
        let server = PagedServer(count: 5)
        let feed = EventFeed(api: server.api)
        await feed.show(query)
        await feed.show(query)
        #expect(await server.requestCount == 1)
    }

    @Test func slowOldSearchIsIgnored() async throws {
        let feed = EventFeed(api: PagedServer(count: 1).api)
        var slow = query, fast = query
        slow.search = "slow"
        fast.search = "fast"
        async let first: Void = feed.show(slow)
        try await Task.sleep(for: .milliseconds(50))
        await feed.show(fast)
        await first
        #expect(feed.events.map(\.title) == ["fast"])
    }

    @Test func failures() async {
        let server = PagedServer(count: 30)
        let feed = EventFeed(api: server.api)
        await server.setDown(true)
        await feed.show(query)
        #expect(feed.phase == .failed("You're offline. Check your connection and try again."))

        await server.setDown(false)
        await feed.show(query)
        #expect(feed.events.count == 20)

        await server.setDown(true)
        await feed.loadMore()
        await feed.reload()
        #expect(feed.phase == .loaded && feed.events.count == 20 && feed.nextPageError != nil)

        await server.setDown(false)
        await feed.loadMore()
        #expect(feed.events.count == 30 && feed.nextPageError == nil)
    }
}
