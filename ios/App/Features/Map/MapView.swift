import EventsCore
import SwiftUI

struct MapView: View {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL
    @State private var query: EventQuery
    @State private var feed: MapFeed
    @State private var target = EventMap.Target(area: Triangle.everywhere)
    @State private var viewport: MapViewport?
    @State private var selection: Selection?
    @State private var isFiltering = false
    @State private var isLocating = false
    @State private var showsUserLocation = false
    @State private var locationProblem: LocationProblem?

    private let api: APIClient

    init(api: APIClient) {
        self.api = api
        _feed = State(initialValue: MapFeed(api: api))
        // One day at a time, like the web: the server returns at most 500.
        var query = EventQuery(area: Triangle.everywhere)
        query.dates = .today
        _query = State(initialValue: query)
    }

    var body: some View {
        EventMap(
            events: feed.events, target: target, showsUserLocation: showsUserLocation,
            onMove: { viewport = $0 },
            onSelect: { selection = Selection(events: $0) }
        )
        .ignoresSafeArea()
        .safeAreaInset(edge: .top) { topControls }
        .safeAreaInset(edge: .bottom) { bottomControls }
        .sheet(isPresented: $isFiltering) { FilterView(query: $query, isForMap: true) }
        .sheet(item: $selection) { MapSelectionView(events: $0.events, api: api) }
        .alert(
            locationProblem?.title ?? "", isPresented: .constant(locationProblem != nil), presenting: locationProblem
        ) { problem in
            if problem == .denied {
                Button("Open Settings") {
                    locationProblem = nil
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
            }
            Button("OK", role: .cancel) { locationProblem = nil }
        } message: { Text($0.message) }
        .task(id: LoadKey(query: query, isActive: scenePhase == .active)) {
            // Also runs on returning to the app, when "today" may have changed.
            if scenePhase == .active { await feed.show(query) }
        }
    }

    private struct LoadKey: Equatable {
        let query: EventQuery
        let isActive: Bool
    }

    private struct Selection: Identifiable {
        let id = UUID()
        let events: [Event]
    }

    // MARK: Controls

    private var topControls: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(DateFilter.presets, id: \.self) { dates in
                            let isSelected = query.dates == dates
                            Button { query.dates = dates } label: { Pill(text: dates.name, isSelected: isSelected) }
                                .buttonStyle(.plain)
                                .accessibilityAddTraits(isSelected ? .isSelected : [])
                        }
                    }
                    .padding(.leading)
                }
                RoundButton(label: "Filters", icon: hasOtherFilters
                    ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle"
                ) { isFiltering = true }
                .padding(.trailing)
            }
            if let viewport, viewport.needsSearch(after: query.area, isCapped: feed.isCapped) {
                Button("Search this area") { query.area = viewport.searchArea }
                    .buttonStyle(.primary)
            }
        }
        .padding(.vertical, 8)
    }

    /// Filters that the date buttons don't already show.
    private var hasOtherFilters: Bool {
        !query.categories.isEmpty || !DateFilter.presets.contains(query.dates)
    }

    private var bottomControls: some View {
        HStack(alignment: .bottom) {
            // Balances the location button, so the summary is centered.
            Color.clear.frame(width: 48, height: 48)
            Spacer()
            summary
            Spacer()
            RoundButton(label: "Show my location", icon: "location", isBusy: isLocating) {
                Task { await locate() }
            }
        }
        .padding()
    }

    @ViewBuilder private var summary: some View {
        switch feed.phase {
        case .loading:
            ProgressView()
                .padding(12)
                .background(Theme.surface, in: .capsule)
        case .failed(let message):
            VStack(spacing: 8) {
                Text(message)
                    .font(.brand(.subheadline))
                    .foregroundStyle(Theme.ink)
                    .multilineTextAlignment(.center)
                Button("Try again") { Task { await feed.reload() } }
                    .font(.brand(.subheadline, .bold))
                    .foregroundStyle(Theme.link)
            }
            .padding(14)
            .background(Theme.surface, in: .rect(cornerRadius: 16))
        case .loaded where feed.events.isEmpty:
            Pill(text: "No events here")
        case .loaded:
            VStack(spacing: 8) {
                if feed.isCapped { Pill(text: "Zoom in or pick fewer days to see all") }
                Button { selection = Selection(events: feed.events) } label: {
                    Pill(text: feed.events.count == 1 ? "1 event" : "List \(feed.events.count) events")
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: Location

    private enum LocationProblem {
        case denied, unavailable, outsideTheTriangle

        var title: String {
            switch self {
            case .denied: "Location is off"
            case .unavailable: "Couldn't find your location"
            case .outsideTheTriangle: "You're outside the Triangle"
            }
        }

        var message: String {
            switch self {
            case .denied: "To see events near you, allow location for 919events in Settings."
            case .unavailable: "Try again in a moment."
            case .outsideTheTriangle: "919events covers the Raleigh, Durham and Chapel Hill area."
            }
        }
    }

    private func locate() async {
        guard !isLocating else { return }
        isLocating = true
        defer { isLocating = false }
        do {
            let place = try await UserLocation.current()
            guard Triangle.everywhere.center.miles(to: place) <= 50 else {
                locationProblem = .outsideTheTriangle
                target = .init(area: Triangle.everywhere)
                return
            }
            showsUserLocation = true
            let nearby = SearchArea(name: "Near you", center: place, radiusMiles: 5)
            target = .init(area: nearby)
            // Skipped when the events around here are already on the map.
            let reach = query.area.center.miles(to: place) + nearby.radiusMiles
            if feed.isCapped || reach > query.area.radiusMiles {
                query.area = SearchArea(name: nearby.name, center: place, radiusMiles: 15)
            }
        } catch .denied {
            locationProblem = .denied
        } catch {
            locationProblem = .unavailable
        }
    }
}

private struct RoundButton: View {
    let label: String
    let icon: String
    var isBusy = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Group {
                if isBusy { ProgressView() } else { Image(systemName: icon).font(.title3) }
            }
            .foregroundStyle(Theme.link)
            .frame(width: 48, height: 48)
            .background(Theme.surface, in: .circle)
            .overlay { Circle().strokeBorder(Theme.line) }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}
