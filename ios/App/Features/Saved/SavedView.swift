import SwiftUI

struct SavedView: View {
    var body: some View {
        NavigationStack {
            ContentUnavailableView("Saved events are coming soon", systemImage: "bookmark")
                .navigationTitle("Saved")
        }
    }
}
