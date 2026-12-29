import EventsCore
import SwiftUI

struct MapView: View {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL
    @Environment(\.horizontalSizeClass) private var width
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
    /// How far the middle of the screen is from the middle of the space beside
    /// the bars, which iPhone Duo has on one side.
    @State private var middleOffset = 0.0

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
            if let day = query.dates.singleDay() {
                DayStepper(
                    day: day, previous: query.dates.moved(byDays: -1), next: query.dates.moved(byDays: 1)
                ) { query.dates = $0 }
                .offset(x: centering)
            }
            if let viewport, viewport.needsSearch(after: query.area, isCapped: feed.isCapped) {
                Button("Search this area") { query.area = viewport.searchArea }
                    .buttonStyle(.primary)
                    .offset(x: centering)
            } else if fallback != nil {
                Pill(text: Self.fallbackText).multilineTextAlignment(.center).padding(.horizontal)
                    .offset(x: centering)
            }
        }
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity)
        .onGeometryChange(for: Double.self) {
            ($0.safeAreaInsets.trailing - $0.safeAreaInsets.leading) / 2
        } action: { middleOffset = $0 }
    }

    /// Lines controls up with the middle of an open iPhone Duo. Closed, there
    /// isn't room beside the bars.
    private var centering: Double { width == .regular ? middleOffset : 0 }

    /// Filters that the date controls don't already show.
    private var hasOtherFilters: Bool {
        !query.categories.isEmpty
            || (!DateFilter.presets.contains(query.dates) && query.dates.singleDay() == nil)
    }

    private var bottomControls: some View {
        HStack(alignment: .bottom, spacing: 0) {
            // Balances the buttons, to center the summary.
            Color.clear.frame(width: 48, height: 48)
            Spacer(minLength: 8)
            summary
                .padding(.bottom, 56)  // Above Mapbox's logo and button.
                .offset(x: centering)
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

/// Goes a day back or forward, like the web's map.
private struct DayStepper: View {
    let day: Date
    let previous: DateFilter?
    let next: DateFilter?
    let onChange: (DateFilter) -> Void
    /// Fits the longest day, so the buttons stay put while tapping.
    @ScaledMetric(relativeTo: .subheadline) private var dayWidth = 92

    var body: some View {
        HStack(spacing: 0) {
            button("Previous day", icon: "chevron.left", to: previous)
            Text(day.formatted(style))
                .font(.brand(.subheadline, .medium))
                .foregroundStyle(Theme.ink)
                .frame(minWidth: dayWidth)
            button("Next day", icon: "chevron.right", to: next)
        }
        .background(Theme.surface, in: .capsule)
        .overlay { Capsule().strokeBorder(Theme.line) }
    }

    private var style: Date.FormatStyle {
        Date.FormatStyle(calendar: .eastern, timeZone: Calendar.eastern.timeZone)
            .weekday(.abbreviated).month(.abbreviated).day()
    }

    private func button(_ label: String, icon: String, to dates: DateFilter?) -> some View {
        Button { if let dates { onChange(dates) } } label: {
            Image(systemName: icon)
                .font(.subheadline.weight(.semibold))
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .foregroundStyle(dates == nil ? Theme.inkSoft.opacity(0.4) : Theme.link)
                .frame(width: 48, height: 44)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(dates == nil)
        .accessibilityLabel(label)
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
