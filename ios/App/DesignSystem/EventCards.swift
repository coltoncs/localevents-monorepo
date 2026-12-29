import EventsCore
import SwiftUI

/// Cards one under another, or side by side on a wide screen such as an open
/// iPhone Duo. Goes inside a lazy stack.
struct EventCards: View {
    let events: [Event]
    @Environment(\.horizontalSizeClass) private var width
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        if width == .regular, !textSize.isAccessibilitySize {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 280), spacing: 14, alignment: .top)], spacing: 14) {
                cards
            }
        } else {
            cards
        }
    }

    private var cards: some View {
        ForEach(events) { EventLink(event: $0) }
    }
}

extension View {
    /// Keeps a row that scrolls sideways out from under the tabs and buttons
    /// at the side of iPhone Duo. Changes nothing where the sides are free.
    func clippedAtSides() -> some View {
        clipped().contentShape(.rect)
    }
}
