import Foundation

extension SearchArea {
    /// The Mapbox zoom that fits the area's circle on a map of this size, with
    /// a little space around it.
    public func mapZoom(width: Double, height: Double) -> Double {
        // Wider screens leave more space, for the controls around the map. Any
        // more than this and `needsSearch` would offer to search the rest.
        let side = min(width, height)
        let diameter = max(min(side - 24, max(366, side * 0.82)), 100)
        // At zoom 0 the world is 512 points wide.
        let metersPerPoint = 40_075_017 * cos(center.latitude * .pi / 180) / 512
        return log2(metersPerPoint * diameter / (radiusMiles * 2 * 1609.34))
    }

    /// The edge of the area, as a closed ring of points.
    public func outline(points: Int = 64) -> [Coordinate] {
        let degrees = radiusMiles / (3958.8 * .pi / 180)
        let ring = (0..<points).map { index in
            let angle = Double(index) / Double(points) * 2 * .pi
            return Coordinate(
                latitude: center.latitude + degrees * sin(angle),
                longitude: center.longitude + degrees * cos(angle) / cos(center.latitude * .pi / 180))
        }
        return ring + ring.prefix(1)
    }
}

/// The part of the map on screen.
public struct MapViewport: Equatable, Sendable {
    public let center: Coordinate
    /// Full height and width, in degrees.
    public let latitudeDelta: Double
    public let longitudeDelta: Double

    public init(center: Coordinate, latitudeDelta: Double, longitudeDelta: Double) {
        self.center = center
        self.latitudeDelta = latitudeDelta
        self.longitudeDelta = longitudeDelta
    }

    private var halfHeight: Double {
        center.miles(to: .init(latitude: center.latitude + latitudeDelta / 2, longitude: center.longitude))
    }

    private var halfWidth: Double {
        center.miles(to: .init(latitude: center.latitude, longitude: center.longitude + longitudeDelta / 2))
    }

    /// A search that reaches the corners of the screen, within reason.
    public var searchArea: SearchArea {
        let corner = (halfHeight * halfHeight + halfWidth * halfWidth).squareRoot()
        return SearchArea(name: "Map area", center: center, radiusMiles: min(max(corner, 1), 50))
    }

    /// Whether "Search this area" would find events that aren't shown yet.
    public func needsSearch(after searched: SearchArea, isCapped: Bool) -> Bool {
        let distance = searched.center.miles(to: center)
        let hasMovedOut = distance + min(halfHeight, halfWidth) > searched.radiusMiles * 1.25
        // A search only goes so wide, so zooming out further finds nothing new.
        let isSameSearch = distance < 1 && searchArea.radiusMiles == searched.radiusMiles
        // When some events were left out, a closer look can bring them in.
        let canShowMore = isCapped && searchArea.radiusMiles < searched.radiusMiles * 0.7
        return hasMovedOut && !isSameSearch || canShowMore
    }
}
