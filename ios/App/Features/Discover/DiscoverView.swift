import EventsCore
import SwiftUI

struct DiscoverView: View {
    @State private var model: DiscoverModel

    init(api: APIClient) {
        _model = State(initialValue: DiscoverModel(api: api))
    }

    var body: some View {
        NavigationStack {
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Theme.background)
                .navigationTitle("Discover")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .principal) {
                        Image("BrandLockup")
                            .resizable()
                            .scaledToFit()
                            .frame(height: 24)
                            .accessibilityLabel("919events")
                    }
                }
        }
        .task { await model.load() }
    }

    @ViewBuilder private var content: some View {
        switch model.state {
        case .loading:
            ProgressView()
        case .loaded(let events) where events.isEmpty:
            ContentUnavailableView("No upcoming events", systemImage: "calendar")
        case .loaded(let events):
            ScrollView {
                LazyVStack(spacing: 14) {
                    ForEach(events) { EventCard(event: $0) }
                }
                .padding()
            }
            .refreshable { await model.load() }
        case .failed(let message):
            RetryView(title: "Couldn't load events", message: message) { await model.load() }
        }
    }
}
