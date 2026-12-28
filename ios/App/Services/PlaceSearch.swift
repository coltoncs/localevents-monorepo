import EventsCore
import MapKit

enum PlaceSearch {
    /// Places in and around the Triangle, from Apple Maps.
    static func places(matching text: String) async throws -> [Place] {
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = text
        request.resultTypes = [.pointOfInterest, .address]
        let center = Triangle.everywhere.center
        request.region = MKCoordinateRegion(
            center: .init(latitude: center.latitude, longitude: center.longitude),
            latitudinalMeters: 100_000, longitudinalMeters: 100_000)
        do {
            return try await MKLocalSearch(request: request).start().mapItems.compactMap(place)
        } catch let error as MKError where error.code == .placemarkNotFound {
            return []
        }
    }

    private static func place(_ item: MKMapItem) -> Place? {
        let mark = item.placemark
        let coordinate = Coordinate(latitude: mark.coordinate.latitude, longitude: mark.coordinate.longitude)
        // Apple still returns far-off matches if they're better.
        guard Triangle.everywhere.center.miles(to: coordinate) <= 50 else { return nil }
        let address = [mark.subThoroughfare, mark.thoroughfare].compactMap { $0 }.joined(separator: " ")
        // A bare address comes back named after its street.
        let name = item.pointOfInterestCategory == nil && item.name == address ? "" : item.name ?? ""
        return Place(
            name: name, address: address, city: mark.locality ?? "", state: mark.administrativeArea ?? "",
            zip: mark.postalCode ?? "", coordinate: coordinate)
    }
}
