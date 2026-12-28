import EventsCore
import SwiftUI

/// What was tapped on the map: one event's page, or a list.
struct MapSelectionView: View {
    let events: [Event]
    let api: APIClient
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            content
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Close", systemImage: "xmark") { dismiss() }
                    }
                }
                .eventDestinations(api: api)
        }
        .tint(Theme.link)
        .presentationDetents([.medium, .large])
    }

    @ViewBuilder private var content: some View {
        if events.count == 1 {
            EventView(event: events[0], api: api)
        } else {
            ScrollView {
                LazyVStack(spacing: 14) {
                    ForEach(events) { event in
                        NavigationLink(value: Route.event(event)) { EventCard(event: event, imageHeight: 130) }
                            .buttonStyle(.plain)
                    }
                }
                .padding()
            }
            .background(Theme.background)
            .navigationTitle("\(events.count) events")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}
