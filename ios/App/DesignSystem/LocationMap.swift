import EventsCore
import MapKit
import SwiftUI

/// A small, still map with one pin.
struct LocationMap: View {
    let name: String
    let coordinate: Coordinate

    var body: some View {
        // Zero means the place was never located.
        if coordinate.latitude != 0 || coordinate.longitude != 0 {
            let center = CLLocationCoordinate2D(latitude: coordinate.latitude, longitude: coordinate.longitude)
            Map(
                initialPosition: .region(
                    MKCoordinateRegion(center: center, latitudinalMeters: 1500, longitudinalMeters: 1500)),
                interactionModes: []
            ) {
                Marker(name, coordinate: center)
            }
            .frame(height: 200)
            .clipShape(.rect(cornerRadius: 16))
            .accessibilityHidden(true)
        }
    }
}

/// Opens Apple Maps with directions.
struct DirectionsLink: View {
    let address: String?
    let coordinate: Coordinate

    var body: some View {
        if let url {
            Link(destination: url) { Text("Directions").frame(minHeight: 44).contentShape(.rect) }
                .font(.brand(.subheadline, .medium))
                .foregroundStyle(Theme.link)
        }
    }

    private var url: URL? {
        let isLocated = coordinate.latitude != 0 || coordinate.longitude != 0
        guard let place = address ?? (isLocated ? "\(coordinate.latitude),\(coordinate.longitude)" : nil)
        else { return nil }
        return URL(string: "https://maps.apple.com/")?.appending(queryItems: [.init(name: "daddr", value: place)])
    }
}
