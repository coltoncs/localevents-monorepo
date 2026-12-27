import SwiftUI

struct MapView: View {
    var body: some View {
        NavigationStack {
            ContentUnavailableView("The map is coming soon", systemImage: "map")
                .navigationTitle("Map")
        }
    }
}
