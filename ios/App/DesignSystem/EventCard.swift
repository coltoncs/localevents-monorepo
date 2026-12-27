import EventsCore
import SwiftUI

struct EventCard: View {
    let event: Event

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            image
            VStack(alignment: .leading, spacing: 6) {
                Text(event.shortDate())
                    .font(.brand(.footnote, .medium))
                    .foregroundStyle(Theme.link)
                Text(event.title)
                    .font(.brand(.headline, .bold))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(3)
                if let place {
                    Text(place)
                        .font(.brand(.subheadline))
                        .foregroundStyle(Theme.inkSoft)
                }
                if let price = event.priceText() {
                    Text(price)
                        .font(.brand(.subheadline, .medium))
                        .foregroundStyle(Theme.ink)
                }
            }
            .padding(14)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface)
        .clipShape(.rect(cornerRadius: 16))
        .overlay { RoundedRectangle(cornerRadius: 16).strokeBorder(Theme.line) }
        .accessibilityElement(children: .combine)
    }

    private var place: String? {
        let parts = [event.venueName, event.city].compactMap { $0 }.filter { !$0.isEmpty }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    @ViewBuilder private var image: some View {
        if let url = event.imageURL.flatMap(URL.init(string:)) {
            Color.clear
                .frame(height: 170)
                .overlay {
                    AsyncImage(url: url) { image in
                        image.resizable().scaledToFill()
                    } placeholder: {
                        Theme.background
                    }
                }
                .clipped()
                .accessibilityHidden(true)
        }
    }
}
