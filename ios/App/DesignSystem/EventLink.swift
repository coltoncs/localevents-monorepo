import EventsCore
import SwiftUI

/// A card that opens its event, with a Save button in the corner.
struct EventLink: View {
    let event: Event
    var imageHeight: CGFloat = 170

    var body: some View {
        NavigationLink(value: Route.event(event)) { EventCard(event: event, imageHeight: imageHeight) }
            .buttonStyle(.plain)
            // On top of the link, not inside it, so each stays its own button.
            .overlay(alignment: .topTrailing) {
                SaveButton(event: event)
                    .labelStyle(.iconOnly)
                    .foregroundStyle(Theme.link)
                    .frame(width: 44, height: 44)
                    .background(Theme.surface, in: .circle)
                    .buttonStyle(.borderless)
                    .padding(8)
            }
    }
}
