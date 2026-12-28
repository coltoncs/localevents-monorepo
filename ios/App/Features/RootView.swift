import SwiftUI

struct RootView: View {
    @Environment(AppModel.self) private var app
    @AppStorage(Appearance.key) private var appearance = Appearance.system

    var body: some View {
        if app.needsUpdate {
            ContentUnavailableView(
                "Update needed", systemImage: "arrow.down.app",
                description: Text("This version of 919events is no longer supported. Update it in the App Store."))
        } else {
            @Bindable var app = app
            TabView(selection: $app.tab) {
                Tab("Discover", systemImage: "sparkles", value: AppTab.discover) { DiscoverView(api: app.api) }
                Tab("Map", systemImage: "map", value: AppTab.map) { MapView(api: app.api) }
                Tab("Saved", systemImage: "bookmark", value: AppTab.saved) { SavedView(api: app.api) }
                Tab("Profile", systemImage: "person.crop.circle", value: AppTab.profile) { ProfileView() }
            }
            .tint(Theme.link)
            .preferredColorScheme(appearance.colorScheme)
            .alert("Couldn't save the event", isPresented: .constant(app.saveProblem != nil)) {
                Button("OK") { app.saveProblem = nil }
            } message: { Text(app.saveProblem ?? "") }
        }
    }
}
