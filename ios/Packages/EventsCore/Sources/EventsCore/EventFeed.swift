import Foundation
import Observation

/// A search's results, loaded a page at a time.
@MainActor @Observable
public final class EventFeed {
    public enum Phase: Equatable, Sendable {
        case loading
        case loaded
        case failed(String)
    }

    public private(set) var phase = Phase.loading
    public private(set) var events: [Event] = []
    public private(set) var total = 0
    public private(set) var hasMore = false
    /// The last page loaded.
    public private(set) var page = 1
    /// Set when the next page failed. The events already shown stay.
    public private(set) var nextPageError: String?

    private let api: APIClient
    private var query: EventQuery?
    private var isLoadingMore = false
    /// Identifies the newest load, so a slow older response can't replace it.
    private var generation = 0

    public init(api: APIClient) {
        self.api = api
    }

    /// Loads a search, unless its results are already showing. Screens call
    /// this every time they appear, including when returning from an event.
    public func show(_ query: EventQuery) async {
        if query == self.query, phase == .loaded { return }
        self.query = query
        phase = .loading
        events = []
        await reload()
    }

    /// Fetches the first page again. If that fails, events already on screen stay.
    public func reload() async {
        guard let query else { return }
        generation += 1
        let current = generation
        do {
            let result = try await api.events(query)
            guard current == generation, !Task.isCancelled else { return }
            events = []
            append(result, page: 1)
            phase = .loaded
        } catch {
            guard current == generation, !Task.isCancelled, events.isEmpty else { return }
            phase = .failed(error.userMessage)
        }
    }

    public func loadMore() async {
        guard let query, phase == .loaded, hasMore, !isLoadingMore else { return }
        isLoadingMore = true
        defer { isLoadingMore = false }
        nextPageError = nil
        let current = generation
        do {
            let result = try await api.events(query, page: page + 1)
            guard current == generation else { return }
            append(result, page: page + 1)
        } catch {
            guard current == generation, !Task.isCancelled else { return }
            nextPageError = error.userMessage
        }
    }

    private func append(_ result: EventPage, page: Int) {
        // New events can shift the pages, which repeats some. The server also
        // includes everything from earlier today.
        let known = Set(events.map(\.id))
        events += result.events.filter { !known.contains($0.id) && !$0.isPast() }
        total = result.total
        self.page = page
        hasMore = !result.events.isEmpty && page * APIClient.pageSize < result.total
        nextPageError = nil
    }
}
