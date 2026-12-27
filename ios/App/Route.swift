import EventsCore
import SwiftUI

enum Route: Hashable {
    case event(Event)
    case venue(id: String)
}

extension View {
    /// Lets any tab's navigation stack open events and venues.
    func eventDestinations(api: APIClient) -> some View {
        navigationDestination(for: Route.self) { route in
            switch route {
            case .event(let event): EventView(event: event, api: api)
            case .venue(let id): VenueView(id: id, api: api)
            }
        }
    }
}
