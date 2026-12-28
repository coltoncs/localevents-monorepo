import SwiftUI

struct RootView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        if app.needsUpdate {
            ContentUnavailableView(
                "Update needed", systemImage: "arrow.down.app",
                description: Text("This version of 919events is no longer supported. Update it in the App Store."))
        } else {
            TabView {
                Tab("Discover", systemImage: "sparkles") { DiscoverView(api: app.api) }
                Tab("Map", systemImage: "map") { MapView(api: app.api) }
                Tab("Saved", systemImage: "bookmark") { SavedView() }
                Tab("Profile", systemImage: "person.crop.circle") { ProfileView() }
            }
            .tint(Theme.link)
        }
    }
}
