import Foundation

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
