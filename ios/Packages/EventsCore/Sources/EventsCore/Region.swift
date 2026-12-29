import Foundation

public struct Coordinate: Codable, Hashable, Sendable {
    public let latitude: Double
    public let longitude: Double

    public init(latitude: Double, longitude: Double) {
        self.latitude = latitude
        self.longitude = longitude
    }

    /// Great-circle distance.
    public func miles(to other: Coordinate) -> Double {
        let radians = Double.pi / 180
        let dLat = (other.latitude - latitude) * radians
        let dLng = (other.longitude - longitude) * radians
        let a = pow(sin(dLat / 2), 2)
            + cos(latitude * radians) * cos(other.latitude * radians) * pow(sin(dLng / 2), 2)
        return 2 * 3958.8 * asin(min(1, sqrt(a)))
    }
}

public struct SearchArea: Codable, Hashable, Sendable {
    public var name: String
    public var center: Coordinate
    public var radiusMiles: Double

    public init(name: String, center: Coordinate, radiusMiles: Double) {
        self.name = name
        self.center = center
        self.radiusMiles = radiusMiles
    }

    /// The distances to choose from, always with the current one among them.
    public static func radiusChoices(including current: Double) -> [Double] {
        Set([5, 10, 15, 20, 25, 50, 100, current]).sorted()
    }
}

/// The app covers the Triangle only. The cities are the ones the web offers,
/// in LocationSearch.tsx.
public enum Triangle {
    public static let raleigh = SearchArea(
        name: "Raleigh", center: .init(latitude: 35.7796, longitude: -78.6382), radiusMiles: 20)

    public static let cities = [
        raleigh,
        SearchArea(name: "Durham", center: .init(latitude: 35.994, longitude: -78.8986), radiusMiles: 20),
        SearchArea(name: "Cary", center: .init(latitude: 35.7915, longitude: -78.7811), radiusMiles: 15),
        SearchArea(name: "Chapel Hill", center: .init(latitude: 35.9132, longitude: -79.0558), radiusMiles: 15),
        SearchArea(name: "Wake Forest", center: .init(latitude: 35.9757, longitude: -78.5132), radiusMiles: 15),
        SearchArea(name: "Clayton", center: .init(latitude: 35.6507, longitude: -78.4564), radiusMiles: 15),
    ]

    /// Covers all the cities.
    public static let everywhere = SearchArea(
        name: "The Triangle", center: .init(latitude: 35.88, longitude: -78.85), radiusMiles: 30)

    /// Whether a place is in or near the Triangle.
    public static func covers(_ place: Coordinate) -> Bool {
        everywhere.center.miles(to: place) <= 50
    }

    /// Where to search for someone at `location`: around them, or the whole
    /// Triangle if they are outside it or haven't shared their location.
    public static func area(near location: Coordinate?) -> SearchArea {
        guard let location, everywhere.center.miles(to: location) <= everywhere.radiusMiles else {
            return everywhere
        }
        return SearchArea(name: "Near me", center: location, radiusMiles: 10)
    }
}
