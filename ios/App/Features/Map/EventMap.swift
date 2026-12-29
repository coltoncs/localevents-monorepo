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
        var attributionInset: CGFloat = 0
        var showsUserLocation = false
        var events: [Event] = []
        var places: [[Event]] = []
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> UIView {
        let map = PinMap(
            center: target.area.center, zoom: target.area.mapZoom, isDark: context.environment.colorScheme == .dark)
        context.coordinator.map = map
        context.coordinator.target = target
        // Pins can't be reached with VoiceOver, but the list has the same events.
        map.view.accessibilityLabel = "Map of events"
        return map.view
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
        if coordinator.attributionInset != attributionInset {
            coordinator.attributionInset = attributionInset
            map.setAttributionInset(attributionInset)
        }
        if coordinator.showsUserLocation != showsUserLocation {
            coordinator.showsUserLocation = showsUserLocation
            map.showsUserLocation = showsUserLocation
        }
        if coordinator.target != target {
            coordinator.target = target
            map.move(to: target.area.center, zoom: target.area.mapZoom)
        }
    }
}
