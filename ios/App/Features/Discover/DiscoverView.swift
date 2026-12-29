import EventsCore
import SwiftUI

struct DiscoverView: View {
    @Environment(AppModel.self) private var app
    @State private var query = EventQuery(area: Triangle.everywhere)
    @State private var searchText = ""
    @State private var isFiltering = false
    @State private var isSuggesting = false
    @State private var hasChosenArea = false
    @State private var feed: EventFeed
    @State private var featured: [Event] = []
    @State private var recommendations: Recommendations?

    private let api: APIClient

    init(api: APIClient) {
        self.api = api
        _feed = State(initialValue: EventFeed(api: api))
    }

    var body: some View {
        @Bindable var app = app
        NavigationStack(path: $app.discoverPath) {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 14) {
                    areaPicker
                    if isBrowsing {
                        SetupCard()
                        highlights
                    }
                    results
                }
                .padding(.vertical)
            }
            .background(Theme.background)
            .refreshable {
                async let events: Void = feed.reload()
                async let rows: Void = loadHighlights()
                _ = await (events, rows)
            }
            .navigationTitle("Discover")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $searchText, prompt: "Search events and venues")
            .toolbar { toolbar }
            .eventDestinations(api: api)
        }
        .sheet(isPresented: $isFiltering) { FilterView(query: $query) }
        .closesForLinks($isFiltering)
        .sheet(isPresented: $isSuggesting) { EventForm(postsDirectly: canPost, api: api) { await feed.reload() } }
        .closesForLinks($isSuggesting)
        .onChange(of: app.showsWeek, initial: true) { showWeek() }
        .onChange(of: homeArea, initial: true) { old, _ in followHomeArea(from: old) }
        .task(id: query) { await feed.show(query) }
        .task(id: highlightsKey) { await loadHighlights() }
        .task(id: searchText) {
            // Waits for a pause in typing.
            try? await Task.sleep(for: .milliseconds(350))
            if !Task.isCancelled { query.search = searchText.trimmingCharacters(in: .whitespacesAndNewlines) }
        }
    }

    /// Featured and recommended events only make sense before narrowing down.
    private var isBrowsing: Bool { query.filterCount == 0 && query.search.isEmpty }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .principal) {
            Image("BrandLockup")
                .resizable()
                .scaledToFit()
                .frame(height: 24)
                .accessibilityLabel("919events")
        }
        ToolbarItem(placement: .topBarLeading) {
            Button(canPost ? "Post an event" : "Suggest an event", systemImage: "plus") { isSuggesting = true }
        }
        ToolbarItem(placement: .topBarTrailing) {
            Button { isFiltering = true } label: {
                Image(systemName: query.filterCount == 0
                    ? "line.3.horizontal.decrease.circle" : "line.3.horizontal.decrease.circle.fill")
            }
            .accessibilityLabel("Filters")
            .accessibilityValue(query.filterCount == 0 ? "None" : "\(query.filterCount) on")
        }
    }

    private var canPost: Bool { app.user?.canPostEvents == true }

    private var homeArea: SearchArea? { app.user?.homeArea }

    private var areas: [SearchArea] {
        [homeArea, Triangle.everywhere].compactMap { $0 } + Triangle.cities
    }

    /// Starts in the person's own area, and follows changes to it, unless
    /// they have picked another one.
    private func followHomeArea(from old: SearchArea?) {
        let isShowingHome = old != nil && query.area.name == old?.name
        guard isShowingHome || !hasChosenArea else { return }
        query.area = homeArea ?? Triangle.everywhere
    }

    /// What the weekly notification counted: a week in the person's own area.
    private func showWeek() {
        guard app.showsWeek else { return }
        app.showsWeek = false
        searchText = ""
        // On a cold start the area isn't known yet, and follows once it is.
        hasChosenArea = false
        query = EventQuery(area: homeArea ?? Triangle.everywhere)
        query.dates = .nextSevenDays
    }

    private var areaPicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(areas, id: \.name) { area in
                    PillButton(text: area.name, isSelected: query.area.name == area.name) {
                        query.area = area
                        hasChosenArea = true
                    }
                }
            }
            .padding(.horizontal)
        }
        .clippedAtSides()
    }

    @ViewBuilder private var highlights: some View {
        if !featured.isEmpty { EventRow(title: "Featured", events: featured) }
        if let recommendations, !recommendations.events.isEmpty {
            EventRow(
                title: recommendations.status == .ready ? "For you" : "Popular near you",
                events: recommendations.events)
        }
    }

    @ViewBuilder private var results: some View {
        switch feed.phase {
        case .loading:
            ProgressView().frame(maxWidth: .infinity).padding(.vertical, 60)
        case .failed(let message):
            RetryView(title: "Couldn't load events", message: message) { await feed.reload() }
        case .loaded where feed.events.isEmpty && !feed.hasMore:
            ContentUnavailableView {
                Label("No events found", systemImage: "calendar")
            } description: {
                Text("Try another area, or fewer filters.")
            } actions: {
                if !isBrowsing {
                    Button("Clear search and filters") {
                        searchText = ""
                        query = EventQuery(area: query.area)
                    }
                }
                Button(canPost ? "Post an event" : "Suggest an event") { isSuggesting = true }
            }
        case .loaded:
            SectionTitle(resultsTitle)
            EventFeedList(feed: feed).padding(.horizontal)
        }
    }

    private var resultsTitle: String {
        if isBrowsing { return "Upcoming events" }
        // Search ranks every event instead of leaving any out, so its total
        // says nothing. Sorting switches it to plain text matching.
        if !query.search.isEmpty, query.sort == nil { return "Best matches" }
        return feed.total == 1 ? "1 event" : "\(feed.total) events"
    }

    /// Highlights depend on the area and on who is signed in.
    private struct HighlightsKey: Equatable {
        let area: SearchArea
        let userID: String?
    }

    private var highlightsKey: HighlightsKey {
        HighlightsKey(area: query.area, userID: app.user?.id)
    }

    /// Extras: if they fail to load, the rows are left out.
    private func loadHighlights() async {
        let key = highlightsKey
        async let newFeatured = try? api.featuredEvents(in: key.area)
        async let newRecommendations = key.userID == nil ? nil : try? api.recommendations(in: key.area)
        let results = await (newFeatured, newRecommendations)
        guard !Task.isCancelled else { return }
        featured = results.0 ?? []
        recommendations = results.1
    }
}

/// A titled row of cards that scrolls sideways.
struct EventRow: View {
    let title: String
    let events: [Event]
    /// Wider with larger text, up to most of the screen.
    @ScaledMetric private var cardWidth = 260.0

    var body: some View {
        SectionTitle(title)
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(alignment: .top, spacing: 12) {
                ForEach(events) { event in
                    EventLink(event: event, imageHeight: 130).frame(width: min(cardWidth, 330))
                }
            }
            .padding(.horizontal)
        }
        .clippedAtSides()
    }
}

struct SectionTitle: View {
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text)
            .font(.brand(.title3, .bold))
            .foregroundStyle(Theme.ink)
            .padding(.horizontal)
            .padding(.top, 6)
            .accessibilityAddTraits(.isHeader)
    }
}
