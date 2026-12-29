import Foundation
import Observation

/// The events on the map: one search, without pages.
@MainActor @Observable
public final class MapFeed {
    /// The most the server returns. It doesn't say when it left some out.
    public static let limit = 500

    public private(set) var phase = EventFeed.Phase.loading
    public private(set) var events: [Event] = []
    public private(set) var isCapped = false

    private let api: APIClient
    private var query: EventQuery?
    /// "Today" means something else tomorrow.
    private var loadedDay: String?
    private var generation = 0

    public init(api: APIClient) {
        self.api = api
    }

    /// Whether to show Raleigh instead: the search found nothing, and is too far
    /// from the Triangle for a change of day or filters to be likely to help.
    public var shouldFallBack: Bool {
        guard let query else { return false }
        return phase == .loaded && events.isEmpty && !Triangle.covers(query.area.center)
    }

    /// Loads a search, unless it is already showing from today. The previous events stay
    /// until the new ones arrive, so the map doesn't flash empty.
    public func show(_ query: EventQuery) async {
        if query == self.query, phase == .loaded, loadedDay == EventQuery.day(.now) { return }
        self.query = query
        await reload()
    }

    public func reload() async {
        guard let query else { return }
        phase = .loading
        generation += 1
        let current = generation
        do {
            let result = try await api.mapEvents(query)
            guard current == generation, !Task.isCancelled else { return }
            isCapped = result.count >= Self.limit
            // Zero means the place was never located.
            events = result
                .filter { !$0.isPast() && ($0.latitude != 0 || $0.longitude != 0) }
                .sorted { $0.startTime < $1.startTime }
            loadedDay = EventQuery.day(.now)
            phase = .loaded
        } catch {
            guard current == generation, !Task.isCancelled else { return }
            // Pins from another search would be misleading beside an error.
            events = []
            isCapped = false
            phase = .failed(error.userMessage)
        }
    }
}
