import EventsCore
import SwiftUI

enum Route: Hashable {
    case event(Event)
    /// From a link or notification.
    case linkedEvent(id: String)
    case venue(id: String)
}

extension View {
    /// Closes a sheet when a link or notification opens another screen.
    func closesForLinks(_ isPresented: Binding<Bool>) -> some View {
        modifier(ClosesForLinks { isPresented.wrappedValue = false })
    }

    func closesForLinks<Item>(_ item: Binding<Item?>) -> some View {
        modifier(ClosesForLinks { item.wrappedValue = nil })
    }

    /// Lets any tab's navigation stack open events and venues.
    func eventDestinations(api: APIClient) -> some View {
        navigationDestination(for: Route.self) { route in
            switch route {
            case .event(let event): EventView(event: event, api: api)
            // Without an identity, a second link would keep showing the first.
            case .linkedEvent(let id): LinkedEventView(id: id, api: api).id(id)
            case .venue(let id): VenueView(id: id, api: api).id(id)
            }
        }
    }
}

private struct ClosesForLinks: ViewModifier {
    @Environment(AppModel.self) private var app
    let close: () -> Void

    func body(content: Content) -> some View {
        content.onChange(of: app.linkCount) { close() }
    }
}
