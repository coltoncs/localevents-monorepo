import EventsCore
import SwiftUI

struct VenueView: View {
    @Environment(AppModel.self) private var app
    @State private var venue: Venue?
    @State private var error: String?
    @State private var feed: EventFeed
    @State private var isSuggesting = false

    private let id: String
    private let api: APIClient

    init(id: String, api: APIClient) {
        self.id = id
        self.api = api
        _feed = State(initialValue: EventFeed(api: api))
    }

    var body: some View {
        Group {
            if let venue {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 14) {
                        header(venue).padding(.horizontal)
                        SectionTitle("Upcoming events")
                        events
                    }
                    .padding(.vertical)
                }
            } else if let error {
                RetryView(title: "Couldn't load this venue", message: error) { await load() }
            } else {
                ProgressView()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.background)
        .navigationTitle(venue?.name ?? "")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $isSuggesting) {
            if let venue {
                VenueForm(editing: venue, savesDirectly: isAdmin, api: api) {
                    if let updated = try? await api.venue(id) { self.venue = updated }
                }
            }
        }
        .closesForLinks($isSuggesting)
        .task { await load() }
    }

    private var isAdmin: Bool { app.user?.isAdmin == true }

    private func header(_ venue: Venue) -> some View {
        let coordinate = Coordinate(latitude: venue.latitude, longitude: venue.longitude)
        let address = "\(venue.address), \(venue.city), \(venue.state) \(venue.zip)"
        return VStack(alignment: .leading, spacing: 10) {
            Text(venue.name)
                .font(.brand(.title1, .bold))
                .foregroundStyle(Theme.ink)
                .accessibilityAddTraits(.isHeader)
            Text(address)
            DirectionsLink(address: address, coordinate: coordinate)
            if let hours = venue.hours, !hours.isEmpty { Label(hours, systemImage: "clock") }
            if let description = venue.description, !description.isEmpty { DescriptionText(html: description) }
            LocationMap(coordinate: coordinate)
            Button { isSuggesting = true } label: {
                Label(isAdmin ? "Edit venue" : "Suggest a change", systemImage: "pencil").frame(minHeight: 44)
            }
            .font(.brand(.subheadline, .medium))
            .foregroundStyle(Theme.link)
        }
        .font(.brand(.body))
        .foregroundStyle(Theme.inkSoft)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private var events: some View {
        switch feed.phase {
        case .loading:
            ProgressView().frame(maxWidth: .infinity).padding()
        case .failed(let message):
            RetryView(title: "Couldn't load events", message: message) { await feed.reload() }
        case .loaded where feed.events.isEmpty && !feed.hasMore:
            Text("Nothing coming up here right now.")
                .font(.brand(.body))
                .foregroundStyle(Theme.inkSoft)
                .padding(.horizontal)
        case .loaded:
            EventFeedList(feed: feed).padding(.horizontal)
        }
    }

    private func load() async {
        if venue == nil {
            error = nil
            do {
                venue = try await api.venue(id)
            } catch {
                if !Task.isCancelled { self.error = error.userMessage }
            }
        }
        if let venue { await feed.show(EventQuery(venue: venue)) }
    }
}
