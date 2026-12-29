import EventsCore
import SwiftUI

struct EventCard: View {
    let event: Event
    var imageHeight: CGFloat = 170
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let url = event.imageURL.flatMap(URL.init(string:)) {
                EventImage(url: url, width: 400).frame(height: imageHeight)
            }
            VStack(alignment: .leading, spacing: 6) {
                if event.isFeatured { FeaturedBadge() }
                Text(event.shortDate())
                    .font(.brand(.footnote, .medium))
                    .foregroundStyle(Theme.link)
                Text(event.title)
                    .font(.brand(.headline, .bold))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(textSize.isAccessibilitySize ? nil : 3)
                if let place {
                    Text(place)
                        .font(.brand(.subheadline))
                        .foregroundStyle(Theme.inkSoft)
                        .lineLimit(textSize.isAccessibilitySize ? nil : 2)
                }
                if let price = event.priceText() {
                    Text(price)
                        .font(.brand(.subheadline, .medium))
                        .foregroundStyle(Theme.ink)
                }
            }
            .multilineTextAlignment(.leading)
            .padding(14)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface)
        .clipShape(.rect(cornerRadius: 16))
        .overlay { RoundedRectangle(cornerRadius: 16).strokeBorder(Theme.line) }
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }

    private var place: String? {
        let parts = [event.venueName, event.city].compactMap { $0 }.filter { !$0.isEmpty }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}
