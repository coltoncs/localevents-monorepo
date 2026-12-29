import EventsCore
import SwiftUI

/// The map of events. Events in the same place share a pin.
struct EventMap: UIViewRepresentable {
    /// A place to move the map to. Each request has its own identity, so
    /// asking for the same place twice moves the map twice.
    struct Target: Equatable {
        let id = UUID()
        let area: SearchArea
    }

    let events: [Event]
    /// Drawn as a circle.
    let searched: SearchArea
    let target: Target
    let showsUserLocation: Bool
    /// How far to raise Mapbox's logo and button from the bottom.
    let attributionInset: CGFloat
    let onMove: (MapViewport) -> Void
    let onSelect: ([Event]) -> Void

    @MainActor
    final class Coordinator {
        var map: PinMap?
        var target: Target?
        var showsUserLocation = false
        var events: [Event] = []
        var places: [[Event]] = []
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> UIView {
        // Zoomed to fit once its size is known.
        let map = PinMap(center: target.area.center, zoom: 8, isDark: context.environment.colorScheme == .dark)
        map.fit(target.area, animated: false)
        map.setAttributionInset(attributionInset)
        context.coordinator.map = map
        context.coordinator.target = target
        // Pins can't be reached with VoiceOver, but the list has the same events.
        map.view.accessibilityLabel = "Map of events"
        return ResizingView(map.view) { [weak map] in map?.resize(to: $0) }
    }

    func updateUIView(_ view: UIView, context: Context) {
        let coordinator = context.coordinator
        guard let map = coordinator.map else { return }
        map.onMove = onMove
        map.onSelect = { [weak coordinator] index in
            guard let coordinator, coordinator.places.indices.contains(index) else { return }
            onSelect(coordinator.places[index])
        }
        if coordinator.events != events {
            coordinator.events = events
            coordinator.places = Dictionary(grouping: events, by: \.coordinate).values
                .map { $0.sorted { ($0.startTime, $0.id) < ($1.startTime, $1.id) } }
                .sorted { $0[0].id < $1[0].id }
        }
        map.show(
            coordinator.places.map { .init(coordinate: $0[0].coordinate, count: $0.count) },
            isDark: context.environment.colorScheme == .dark)
        map.show(searched)
        if coordinator.showsUserLocation != showsUserLocation {
            coordinator.showsUserLocation = showsUserLocation
            map.showsUserLocation = showsUserLocation
        }
        if coordinator.target != target {
            coordinator.target = target
            map.fit(target.area, animated: true)
        }
    }
}

/// Reports its size, which changes when a folding iPhone opens or closes.
private final class ResizingView: UIView {
    private let onResize: (CGSize) -> Void
    private var size = CGSize.zero

    init(_ content: UIView, onResize: @escaping (CGSize) -> Void) {
        self.onResize = onResize
        super.init(frame: .zero)
        content.frame = bounds
        content.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        addSubview(content)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("Not used in a storyboard") }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.size != size, !bounds.isEmpty else { return }
        size = bounds.size
        onResize(size)
    }
}
