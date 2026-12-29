import EventsCore
import SwiftUI

struct MapView: View {
    @Environment(\.dynamicTypeSize) private var textSize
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
    /// Set for a moment after falling back to Raleigh, to say so.
    @State private var fallback: UUID?
    @State private var locationProblem: UserLocation.Failure?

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
            events: feed.events, searched: query.area, target: target, showsUserLocation: showsUserLocation,
            attributionInset: 20,
            onMove: { viewport = $0 },
            onSelect: { selection = Selection(events: $0) }
        )
        .ignoresSafeArea()
        .safeAreaInset(edge: .top) { topControls }
        .safeAreaInset(edge: .bottom) { bottomControls }
        .sheet(isPresented: $isFiltering) { FilterView(query: $query, isForMap: true) }
        .closesForLinks($isFiltering)
        .sheet(item: $selection) { MapSelectionView(events: $0.events, api: api) }
        .closesForLinks($selection)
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
            guard scenePhase == .active else { return }
            await feed.show(query)
            if !Task.isCancelled, feed.shouldFallBack {
                fallback = UUID()
                show(Triangle.raleigh)
                AccessibilityNotification.Announcement(Self.fallbackText).post()
            }
        }
        .task(id: fallback) {
            guard fallback != nil, (try? await Task.sleep(for: .seconds(6))) != nil else { return }
            fallback = nil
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
                            PillButton(text: dates.name, isSelected: query.dates == dates) { query.dates = dates }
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
            } else if fallback != nil {
                Pill(text: Self.fallbackText).multilineTextAlignment(.center).padding(.horizontal)
            }
        }
        .padding(.vertical, 8)
    }

    /// Filters that the date buttons don't already show.
    private var hasOtherFilters: Bool {
        !query.categories.isEmpty || !DateFilter.presets.contains(query.dates)
    }

    /// Too large for the summary to fit beside Mapbox's logo.
    private var isTextHuge: Bool { textSize.isAccessibilitySize }

    private var bottomControls: some View {
        HStack(alignment: .bottom, spacing: 0) {
            // Leaves room for Mapbox's logo and button. Huge text goes above
            // them instead, and this balances the location button.
            Color.clear.frame(width: isTextHuge ? 48 : 114, height: 48)
            Spacer(minLength: 8)
            summary.padding(.bottom, isTextHuge ? 56 : 0)
            Spacer(minLength: 8)
            VStack(spacing: 8) {
                RoundButton(label: "Recenter map", icon: "scope") { show(Triangle.everywhere) }
                RoundButton(label: "Show my location", icon: "location", isBusy: isLocating) {
                    Task { await locate() }
                }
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
            VStack(spacing: 8) {
                Pill(text: "No events here")
                // Pointless after searching all of the Triangle, or Raleigh itself.
                if query.area != Triangle.everywhere, query.area != Triangle.raleigh {
                    PillButton(text: "Go to Raleigh") { show(Triangle.raleigh) }
                }
            }
        case .loaded:
            VStack(spacing: 8) {
                if feed.isCapped { Pill(text: "Zoom in or pick fewer days to see all") }
                PillButton(text: feed.events.count == 1 ? "1 event" : "List \(feed.events.count) events") {
                    selection = Selection(events: feed.events)
                }
            }
        }
    }

    private static let fallbackText = "No events there. Showing Raleigh instead."

    /// Moves the map and searches there. The day and other filters stay.
    private func show(_ area: SearchArea) {
        target = .init(area: area)
        query.area = area
    }

    // MARK: Location

    private func locate() async {
        guard !isLocating else { return }
        isLocating = true
        defer { isLocating = false }
        do {
            let place = try await UserLocation.current()
            showsUserLocation = true
            let nearby = SearchArea(name: "Near you", center: place, radiusMiles: 5)
            target = .init(area: nearby)
            // Skipped when the events around here are already on the map.
            let reach = query.area.center.miles(to: place) + nearby.radiusMiles
            if feed.isCapped || reach > query.area.radiusMiles {
                query.area = SearchArea(name: nearby.name, center: place, radiusMiles: 15)
            }
        } catch {
            locationProblem = error
            if error == .outsideTheTriangle { target = .init(area: Triangle.everywhere) }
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
            // Larger icons would outgrow the circle.
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .frame(width: 48, height: 48)
            .background(Theme.surface, in: .circle)
            .overlay { Circle().strokeBorder(Theme.line) }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}
