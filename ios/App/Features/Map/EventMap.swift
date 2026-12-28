import EventsCore
import MapKit
import SwiftUI

/// Apple's map with clustered event pins. SwiftUI's own `Map` can't cluster.
struct EventMap: UIViewRepresentable {
    /// A place to move the map to. Each request has its own identity, so
    /// asking for the same place twice moves the map twice.
    struct Target: Equatable {
        let id = UUID()
        let area: SearchArea
    }

    let events: [Event]
    let target: Target
    let showsUserLocation: Bool
    let onMove: (MapViewport) -> Void
    let onSelect: ([Event]) -> Void

    func makeUIView(context: Context) -> MKMapView {
        let map = MKMapView()
        map.preferredConfiguration = MKStandardMapConfiguration(emphasisStyle: .muted)
        map.isPitchEnabled = false
        map.register(EventMarker.self, forAnnotationViewWithReuseIdentifier: MKMapViewDefaultAnnotationViewReuseIdentifier)
        map.register(
            ClusterMarker.self, forAnnotationViewWithReuseIdentifier: MKMapViewDefaultClusterAnnotationViewReuseIdentifier)
        map.delegate = context.coordinator
        map.setRegion(region(for: target.area), animated: false)
        context.coordinator.target = target
        return map
    }

    func updateUIView(_ map: MKMapView, context: Context) {
        let coordinator = context.coordinator
        coordinator.parent = self
        if map.showsUserLocation != showsUserLocation { map.showsUserLocation = showsUserLocation }
        coordinator.showPins(for: events, on: map)
        if coordinator.target != target {
            coordinator.target = target
            map.setRegion(region(for: target.area), animated: true)
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    private func region(for area: SearchArea) -> MKCoordinateRegion {
        let meters = area.radiusMiles * 2 * 1609.34
        return MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: area.center.latitude, longitude: area.center.longitude),
            latitudinalMeters: meters, longitudinalMeters: meters)
    }

    @MainActor
    final class Coordinator: NSObject, MKMapViewDelegate {
        var parent: EventMap
        var target: Target?
        private var pins: [String: EventPin] = [:]

        init(parent: EventMap) {
            self.parent = parent
        }

        /// Changes only the pins that differ, so the rest don't flicker.
        func showPins(for events: [Event], on map: MKMapView) {
            let wanted = Dictionary(events.map { ($0.id, $0) }) { first, _ in first }
            let old = pins.values.filter { wanted[$0.event.id] != $0.event }
            old.forEach { pins[$0.event.id] = nil }
            let new = wanted.values.filter { pins[$0.id] == nil }.map(EventPin.init)
            new.forEach { pins[$0.event.id] = $0 }
            if !old.isEmpty { map.removeAnnotations(old) }
            if !new.isEmpty { map.addAnnotations(new) }
        }

        func mapView(_ map: MKMapView, regionDidChangeAnimated animated: Bool) {
            let region = map.region
            let viewport = MapViewport(
                center: Coordinate(latitude: region.center.latitude, longitude: region.center.longitude),
                latitudeDelta: region.span.latitudeDelta, longitudeDelta: region.span.longitudeDelta)
            // This can arrive in the middle of a SwiftUI update.
            Task { parent.onMove(viewport) }
        }

        func mapView(_ map: MKMapView, didSelect annotation: any MKAnnotation) {
            if let pin = annotation as? EventPin {
                parent.onSelect([pin.event])
            } else if let cluster = annotation as? MKClusterAnnotation {
                let pins = cluster.memberAnnotations.compactMap { $0 as? EventPin }
                let bounds = pins.reduce(MKMapRect.null) {
                    $0.union(MKMapRect(origin: MKMapPoint($1.coordinate), size: MKMapSize(width: 0, height: 0)))
                }
                let corner = MKMapPoint(x: bounds.maxX, y: bounds.maxY)
                // Zooming can't separate events in the same building.
                if bounds.origin.distance(to: corner) < 100 {
                    parent.onSelect(pins.map(\.event).sorted { $0.startTime < $1.startTime })
                } else {
                    let padding = UIEdgeInsets(top: 160, left: 60, bottom: 160, right: 60)
                    map.setVisibleMapRect(bounds, edgePadding: padding, animated: true)
                }
            } else {
                return
            }
            // So the same pin can be tapped again.
            map.deselectAnnotation(annotation, animated: false)
        }
    }
}

final class EventPin: NSObject, MKAnnotation {
    let event: Event
    let coordinate: CLLocationCoordinate2D
    var title: String? { event.title }

    init(event: Event) {
        self.event = event
        coordinate = CLLocationCoordinate2D(latitude: event.latitude, longitude: event.longitude)
    }
}

private final class EventMarker: MKMarkerAnnotationView {
    override var annotation: (any MKAnnotation)? {
        didSet {
            clusteringIdentifier = "event"
            markerTintColor = UIColor(Theme.link)
            glyphTintColor = UIColor(Theme.onLink)
            glyphImage = UIImage(systemName: "calendar")
        }
    }
}

private final class ClusterMarker: MKMarkerAnnotationView {
    override var annotation: (any MKAnnotation)? {
        didSet {
            guard let cluster = annotation as? MKClusterAnnotation else { return }
            let count = cluster.memberAnnotations.count
            markerTintColor = UIColor(Theme.link)
            glyphTintColor = UIColor(Theme.onLink)
            glyphText = "\(count)"
            // Otherwise it's "Some event and 12 more".
            titleVisibility = .hidden
            subtitleVisibility = .hidden
            accessibilityLabel = "\(count) events"
        }
    }
}
