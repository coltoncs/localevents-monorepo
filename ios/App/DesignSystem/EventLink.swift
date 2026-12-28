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
                    .labelStyle(CircleIconStyle())
                    .buttonStyle(.borderless)
                    .padding(8)
            }
    }
}

/// Sized inside the button, so all of the circle can be tapped.
private struct CircleIconStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.icon
            .foregroundStyle(Theme.link)
            // Larger icons would outgrow the circle.
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .frame(width: 44, height: 44)
            .background(Theme.surface, in: .circle)
            .contentShape(.circle)
    }
}
