import EventsCore
import SwiftUI
import WidgetKit

@main
struct NextEventWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "NextEvent", provider: NextEventProvider()) { entry in
            NextEventView(entry: entry).widgetURL(entry.event?.webURL)
        }
        .configurationDisplayName("Saved events")
        .description("What you've saved that's coming up next.")
        .supportedFamilies(Self.families)
    }

    #if os(watchOS)
    private static let families: [WidgetFamily] = [.accessoryRectangular, .accessoryInline, .accessoryCircular]
    #else
    private static let families: [WidgetFamily] = [
        .systemSmall, .systemMedium, .systemLarge, .accessoryRectangular, .accessoryInline, .accessoryCircular,
    ]
    #endif
}

struct NextEventEntry: TimelineEntry {
    let date: Date
    /// Soonest first.
    let events: [Event]
    var event: Event? { events.first }
}

struct NextEventProvider: TimelineProvider {
    func placeholder(in context: Context) -> NextEventEntry {
        NextEventEntry(date: .now, events: [])
    }

    func getSnapshot(in context: Context, completion: @escaping (NextEventEntry) -> Void) {
        completion(entries()[0])
    }

    /// The app asks for a new timeline whenever saved events change.
    func getTimeline(in context: Context, completion: @escaping (Timeline<NextEventEntry>) -> Void) {
        completion(Timeline(entries: entries(), policy: .atEnd))
    }

    private func entries() -> [NextEventEntry] {
        UpNext.entries(for: SavedFile.url.map(SavedEvents.events) ?? [])
            .map { NextEventEntry(date: $0.date, events: $0.events) }
    }
}

struct NextEventView: View {
    @Environment(\.widgetFamily) private var family
    let entry: NextEventEntry

    var body: some View {
        #if os(iOS)
        switch family {
        case .systemSmall, .systemMedium, .systemLarge: SavedEventsView(events: entry.events)
        default: accessory
        }
        #else
        accessory
        #endif
    }

    /// The watch face and the iPhone's Lock Screen.
    private var accessory: some View {
        Group {
            switch family {
            case .accessoryInline:
                if let event = entry.event {
                    Text("\(event.briefDate(now: entry.date)) \(event.title)")
                } else {
                    Text("No saved events")
                }
            case .accessoryCircular:
                ZStack {
                    AccessoryWidgetBackground()
                    if let event = entry.event {
                        Text(event.briefDate(now: entry.date))
                            .font(.headline)
                            .multilineTextAlignment(.center)
                            .minimumScaleFactor(0.6)
                            .padding(4)
                    } else {
                        Image(systemName: "bookmark")
                    }
                }
            default:
                VStack(alignment: .leading) {
                    if let event = entry.event {
                        Text(event.shortDate()).font(.headline).foregroundStyle(.tint).widgetAccentable()
                        Text(event.title).lineLimit(event.venueName == nil ? 2 : 1)
                        if let venue = event.venueName { Text(venue).foregroundStyle(.secondary).lineLimit(1) }
                    } else {
                        Text("919events").font(.headline).widgetAccentable()
                        Text("No saved events coming up").foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .tint(Color(red: 0, green: 0xF0 / 255, blue: 1))
            }
        }
        .containerBackground(.clear, for: .widget)
    }
}
