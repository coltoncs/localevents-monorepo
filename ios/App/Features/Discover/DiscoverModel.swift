import EventsCore
import Observation

@MainActor @Observable
final class DiscoverModel {
    enum State: Equatable {
        case loading
        case loaded([Event])
        case failed(String)
    }

    private(set) var state = State.loading
    private let api: APIClient

    init(api: APIClient) {
        self.api = api
    }

    func load() async {
        do {
            state = .loaded(try await api.events(EventQuery(area: Triangle.everywhere)).events)
        } catch {
            // Leaving the screen cancels the request. A failed refresh keeps
            // the events already on screen.
            if Task.isCancelled { return }
            if case .loaded = state { return }
            state = .failed(error.userMessage)
        }
    }
}
