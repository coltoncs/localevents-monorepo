import EventsCore
import MapboxMaps
import UIKit

/// A Mapbox map with clustered pins. Its style, pins and clustering match the
/// web's `EventMap.tsx`.
@MainActor
final class PinMap {
    struct Pin: Equatable {
        let coordinate: EventsCore.Coordinate
        /// How many events are here, shown when there's more than one.
        var count = 1
    }

    /// Named in full, as the Map tab is also called `MapView`.
    let view: MapboxMaps.MapView
    /// Called with the pin's place in the list that was shown.
    var onSelect: (Int) -> Void = { _ in }
    /// Called once the map has stopped moving.
    var onMove: (MapViewport) -> Void = { _ in }

    private var pins: [Pin] = []
    private var area: SearchArea?
    /// What the map was last moved to, and its size then.
    private var fitted: SearchArea?
    private var size = CGSize.zero
    private var isDark: Bool
    private var settling: Task<Void, Never>?
    private var subscriptions = Set<AnyCancelable>()

    private enum ID {
        static let source = "events"
        static let area = "search-area"
        static let areaFill = "search-area-fill"
        static let areaLine = "search-area-line"
        static let cluster = "clusters"
        static let clusterCount = "cluster-count"
        static let pin = "event-points"
        static let pinCount = "event-point-count"
        static let layers = [areaFill, areaLine, cluster, clusterCount, pin, pinCount]
    }

    init(center: EventsCore.Coordinate, zoom: Double, isDark: Bool) {
        self.isDark = isDark
        view = MapboxMaps.MapView(
            frame: .zero,
            mapInitOptions: MapInitOptions(
                mapStyle: nil,
                mapOptions: Self.options,
                cameraOptions: CameraOptions(center: CLLocationCoordinate2D(center), zoom: zoom)))
        view.ornaments.options.scaleBar.visibility = .hidden
        view.ornaments.options.compass.visibility = .hidden
        // Side by side. Mapbox requires both, and the button is where people
        // can turn off its usage reports.
        view.ornaments.options.attributionButton.position = .bottomLeading
        setAttributionInset(0)

        let map = view.mapboxMap!
        map.onStyleLoaded.observe { [weak self] _ in self?.draw() }.store(in: &subscriptions)
        map.onCameraChanged.observe { [weak self] _ in self?.settle() }.store(in: &subscriptions)
        map.addInteraction(TapInteraction(.layer(ID.cluster), radius: 8) { [weak self] cluster, _ in
            self?.zoom(into: cluster)
            return true
        })
        map.addInteraction(TapInteraction(.layer(ID.pin), radius: 8) { [weak self] pin, _ in
            if case .number(let index)? = pin.properties["index"] { self?.onSelect(Int(index)) }
            return true
        })
        // Set last, so its loading isn't missed.
        map.mapStyle = Self.style(isDark: isDark)
    }

    /// Raises Mapbox's logo and button from the bottom of the map.
    func setAttributionInset(_ inset: CGFloat) {
        view.ornaments.options.logo.margins = CGPoint(x: 8, y: inset + 8)
        view.ornaments.options.attributionButton.margins = CGPoint(x: 96, y: inset + 4)
    }

    /// Leaves drags to the page around it.
    var isStill = false {
        didSet {
            view.gestures.options.panEnabled = !isStill
            view.gestures.options.pinchEnabled = !isStill
            view.gestures.options.rotateEnabled = !isStill
            view.gestures.options.pitchEnabled = !isStill
            view.gestures.options.doubleTapToZoomInEnabled = !isStill
            view.gestures.options.doubleTouchToZoomOutEnabled = !isStill
            view.gestures.options.quickZoomEnabled = !isStill
        }
    }

    var showsUserLocation = false {
        didSet { view.location.options.puckType = showsUserLocation ? .puck2D(.makeDefault()) : nil }
    }

    func show(_ pins: [Pin], isDark: Bool) {
        let map = view.mapboxMap!
        if self.isDark != isDark {
            self.isDark = isDark
            map.mapStyle = Self.style(isDark: isDark)
            if map.sourceExists(withId: ID.source) { draw() }
        }
        guard self.pins != pins else { return }
        self.pins = pins
        // Otherwise they're drawn when the style has loaded.
        if map.sourceExists(withId: ID.source) {
            map.updateGeoJSONSource(withId: ID.source, geoJSON: .featureCollection(features))
        }
    }

    /// Outlines the area being searched.
    func show(_ area: SearchArea) {
        guard self.area != area else { return }
        self.area = area
        let map = view.mapboxMap!
        // Otherwise it's drawn when the style has loaded.
        if map.sourceExists(withId: ID.area) {
            map.updateGeoJSONSource(withId: ID.area, geoJSON: .geometry(.polygon(outline)))
        } else if map.sourceExists(withId: ID.source) {
            draw()
        }
    }

    /// Moves to show the area. Also levels the map and turns north up.
    func fit(_ area: SearchArea, animated: Bool) {
        fitted = area
        // Otherwise it's done when the map gets its size.
        guard size != .zero else { return }
        let camera = CameraOptions(
            center: CLLocationCoordinate2D(area.center), zoom: zoom(for: area), bearing: 0, pitch: 0)
        if animated {
            view.camera.fly(to: camera, duration: 1)
        } else {
            view.mapboxMap.setCamera(to: camera)
        }
    }

    /// Fits the area again, unless the map has been moved since.
    func resize(to newSize: CGSize) {
        let isUnmoved = size == .zero || fitted.map(isShowing) == true
        size = newSize
        if isUnmoved, let fitted { fit(fitted, animated: false) }
        // More or less of the map is showing, even if it hasn't moved.
        settle()
    }

    // MARK: Private

    private func zoom(for area: SearchArea) -> Double {
        area.mapZoom(width: size.width, height: size.height)
    }

    private func isShowing(_ area: SearchArea) -> Bool {
        let camera = view.mapboxMap.cameraState
        let center = EventsCore.Coordinate(latitude: camera.center.latitude, longitude: camera.center.longitude)
        return abs(camera.zoom - zoom(for: area)) < 0.01 && center.miles(to: area.center) < 0.1
    }

    private static func style(isDark: Bool) -> MapStyle {
        // UI tests don't use the network, so they get a plain background.
        if AppEnvironment.isStubbed {
            let color = isDark ? "#101018" : "#e8e8ee"
            return MapStyle(json: """
                {"version": 8, "glyphs": "mapbox://fonts/mapbox/{fontstack}/{range}.pbf", "sources": {}, "layers": [
                {"id": "background", "type": "background", "paint": {"background-color": "\(color)"}}]}
                """)
        }
        return .standard(lightPreset: isDark ? .night : .day, show3dLandmarks: false, show3dTrees: false)
    }

    private static var options: MapOptions {
        guard AppEnvironment.isStubbed else { return MapOptions() }
        // The numbers can't use Mapbox's fonts without the network.
        return MapOptions(glyphsRasterizationOptions: GlyphsRasterizationOptions(
            rasterizationMode: .allGlyphsRasterizedLocally, fontFamily: "Helvetica"))
    }

    private var features: FeatureCollection {
        FeatureCollection(features: pins.enumerated().map { index, pin in
            var feature = Feature(geometry: Point(CLLocationCoordinate2D(pin.coordinate)))
            feature.properties = ["index": .number(Double(index)), "count": .number(Double(pin.count))]
            return feature
        })
    }

    private var outline: Polygon {
        Polygon([(area?.outline() ?? []).map { CLLocationCoordinate2D($0) }])
    }

    /// Adds the pins and circle, or replaces them after a change of colors.
    private func draw() {
        let map = view.mapboxMap!
        do {
            for id in ID.layers where map.layerExists(withId: id) { try map.removeLayer(withId: id) }
            if !map.sourceExists(withId: ID.source) {
                var source = GeoJSONSource(id: ID.source)
                source.data = .featureCollection(features)
                source.cluster = true
                source.clusterRadius = 50
                source.clusterMaxZoom = 14
                // Counts events, where Mapbox's own count is of places.
                source.clusterProperties = ["eventCount": Exp(.sum) { Exp(.get) { "count" } }]
                try map.addSource(source)
            }
            if area != nil {
                if !map.sourceExists(withId: ID.area) {
                    var source = GeoJSONSource(id: ID.area)
                    source.data = .geometry(.polygon(outline))
                    try map.addSource(source)
                }
                for layer in areaLayers { try map.addLayer(layer) }
            }
            for layer in layers { try map.addLayer(layer) }
        } catch {
            assertionFailure("Couldn't draw on the map: \(error)")
        }
    }

    private var areaLayers: [any Layer] {
        let traits = UITraitCollection(userInterfaceStyle: isDark ? .dark : .light)
        let color = StyleColor(UIColor(Theme.searchArea).resolvedColor(with: traits))
        // Under the map's labels. The plain test style has no such slot.
        let slot: Slot? = AppEnvironment.isStubbed ? nil : .middle

        var fill = FillLayer(id: ID.areaFill, source: ID.area)
        fill.slot = slot
        fill.fillColor = .constant(color)
        fill.fillOpacity = .constant(isDark ? 0.08 : 0.06)
        fill.fillEmissiveStrength = .constant(1)

        var line = LineLayer(id: ID.areaLine, source: ID.area)
        line.slot = slot
        line.lineColor = .constant(color)
        line.lineOpacity = .constant(isDark ? 0.35 : 0.3)
        line.lineEmissiveStrength = .constant(1)
        line.lineWidth = .constant(2)
        line.lineDasharray = .constant([4, 3])

        return [fill, line]
    }

    private var layers: [any Layer] {
        let traits = UITraitCollection(userInterfaceStyle: isDark ? .dark : .light)
        let fill = StyleColor(UIColor(Theme.pin).resolvedColor(with: traits))
        let text = StyleColor(UIColor(Theme.onPin).resolvedColor(with: traits))
        let stroke = StyleColor(UIColor(Theme.pinStroke).resolvedColor(with: traits))
        let isCluster = Exp(.has) { "point_count" }
        let isPin = Exp(.not) { Exp(.has) { "point_count" } }

        // Full strength, or the style's night lighting would darken them.
        var cluster = CircleLayer(id: ID.cluster, source: ID.source)
        cluster.filter = isCluster
        cluster.circleColor = .constant(fill)
        cluster.circleEmissiveStrength = .constant(1)
        cluster.circleStrokeWidth = .constant(2)
        cluster.circleStrokeColor = .constant(stroke)
        cluster.circleRadius = .expression(Exp(.step) {
            Exp(.get) { "eventCount" }
            17
            10
            23
            50
            31
        })

        var clusterCount = SymbolLayer(id: ID.clusterCount, source: ID.source)
        clusterCount.filter = isCluster
        clusterCount.textField = .expression(Exp(.toString) { Exp(.get) { "eventCount" } })
        clusterCount.textSize = .constant(13)
        clusterCount.textAllowOverlap = .constant(true)
        clusterCount.textColor = .constant(text)
        clusterCount.textEmissiveStrength = .constant(1)

        var pin = CircleLayer(id: ID.pin, source: ID.source)
        pin.filter = isPin
        pin.circleColor = .constant(fill)
        pin.circleEmissiveStrength = .constant(1)
        pin.circleRadius = .constant(13)
        pin.circleStrokeWidth = .constant(2.5)
        pin.circleStrokeColor = .constant(stroke)

        var pinCount = SymbolLayer(id: ID.pinCount, source: ID.source)
        pinCount.filter = isPin
        pinCount.textField = .expression(Exp(.switchCase) {
            Exp(.gt) {
                Exp(.get) { "count" }
                1
            }
            Exp(.toString) { Exp(.get) { "count" } }
            ""
        })
        pinCount.textSize = .constant(11)
        pinCount.textAllowOverlap = .constant(true)
        pinCount.textColor = .constant(text)
        pinCount.textEmissiveStrength = .constant(1)

        return [cluster, clusterCount, pin, pinCount]
    }

    /// Zooms to where the cluster breaks apart.
    private func zoom(into cluster: FeaturesetFeature) {
        guard case .point(let point) = cluster.geometry else { return }
        view.mapboxMap.getGeoJsonClusterExpansionZoom(
            forSourceId: ID.source, feature: cluster.originalFeature
        ) { [weak self] result in
            guard let self else { return }
            let expansion = (try? result.get())?.value as? NSNumber
            let zoom = expansion?.doubleValue ?? view.mapboxMap.cameraState.zoom + 2
            view.camera.ease(to: CameraOptions(center: point.coordinates, zoom: zoom), duration: 0.6)
        }
    }

    /// The camera reports every frame, so this waits for a pause.
    private func settle() {
        settling?.cancel()
        settling = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(200))
            guard !Task.isCancelled, let self, !view.bounds.isEmpty else { return }
            let camera = view.mapboxMap.cameraState
            let center = camera.center
            // As if level, because a tilted map reaches far into the distance.
            let bounds = view.mapboxMap.coordinateBounds(
                for: CameraOptions(center: center, zoom: camera.zoom, bearing: 0, pitch: 0))
            onMove(MapViewport(
                center: .init(latitude: center.latitude, longitude: center.longitude),
                latitudeDelta: bounds.northeast.latitude - bounds.southwest.latitude,
                longitudeDelta: bounds.northeast.longitude - bounds.southwest.longitude))
        }
    }
}

extension CLLocationCoordinate2D {
    fileprivate init(_ coordinate: EventsCore.Coordinate) {
        self.init(latitude: coordinate.latitude, longitude: coordinate.longitude)
    }
}
