import EventsCore
import SwiftUI
import WidgetKit

/// The Home Screen sizes, in the app's colors and font.
struct SavedEventsView: View {
    @Environment(\.widgetFamily) private var family
    let events: [Event]

    var body: some View {
        Group {
            if events.isEmpty {
                empty
            } else if family == .systemSmall || events.count == 1 {
                single(events[0])
            } else {
                // As many as fit, since people can make text bigger.
                ViewThatFits(in: .vertical) {
                    ForEach((1...events.count).reversed(), id: \.self) { list(events.prefix($0)) }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .containerBackground(Theme.surface, for: .widget)
    }

    private var empty: some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: "bookmark").font(.title2).foregroundStyle(Theme.link).widgetAccentable()
            Spacer(minLength: 0)
            Text("No saved events").font(.brand(.headline, .bold)).foregroundStyle(Theme.ink)
            Text("Save one and it shows up here.").font(.brand(.caption1)).foregroundStyle(Theme.inkSoft)
        }
    }

    private func single(_ event: Event) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            date(event)
            Text(event.title).font(.brand(.headline, .bold)).foregroundStyle(Theme.ink).lineLimit(3)
            Spacer(minLength: 0)
            if let venue = event.venueName {
                Text(venue).font(.brand(.caption1)).foregroundStyle(Theme.inkSoft).lineLimit(2)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func list(_ events: ArraySlice<Event>) -> some View {
        VStack(alignment: .leading, spacing: family == .systemMedium ? 8 : 14) {
            ForEach(events) { event in
                Link(destination: event.webURL) {
                    VStack(alignment: .leading, spacing: 1) {
                        date(event)
                        Text(event.title)
                            .font(.brand(.subheadline, .bold)).foregroundStyle(Theme.ink)
                            .lineLimit(family == .systemMedium ? 1 : 2)
                        if family != .systemMedium, let venue = event.venueName {
                            Text(venue).font(.brand(.caption1)).foregroundStyle(Theme.inkSoft).lineLimit(1)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    private func date(_ event: Event) -> some View {
        Text(event.shortDate()).font(.brand(.caption1, .medium)).foregroundStyle(Theme.link).widgetAccentable()
    }
}
