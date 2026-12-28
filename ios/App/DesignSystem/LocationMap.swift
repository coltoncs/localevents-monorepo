import EventsCore
import SwiftUI

/// A small, still map with one pin.
struct LocationMap: View {
    let coordinate: Coordinate

    var body: some View {
        // Zero means the place was never located.
        if coordinate.latitude != 0 || coordinate.longitude != 0 {
            StillMap(coordinate: coordinate)
                .frame(height: 200)
                .clipShape(.rect(cornerRadius: 16))
                .accessibilityHidden(true)
        }
    }
}

private struct StillMap: UIViewRepresentable {
    let coordinate: Coordinate

    @MainActor
    final class Coordinator {
        var map: PinMap?
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> UIView {
        let map = PinMap(center: coordinate, zoom: 14, isDark: context.environment.colorScheme == .dark)
        map.isStill = true
        context.coordinator.map = map
        return map.view
    }

    func updateUIView(_ view: UIView, context: Context) {
        context.coordinator.map?.show(
            [.init(coordinate: coordinate)], isDark: context.environment.colorScheme == .dark)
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
