import EventsCore
import SwiftUI

struct SavedView: View {
    @Environment(AppModel.self) private var app
    let api: APIClient

    var body: some View {
        NavigationStack {
            Group {
                if app.isSignedIn { content } else { SignInPrompt(title: "Keep track of events", icon: "bookmark") }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.background)
            .navigationTitle("Saved")
            .eventDestinations(api: api)
        }
    }

    @ViewBuilder private var content: some View {
        let saved = app.saved
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 14) {
                if !saved.events.isEmpty {
                    if case .failed = saved.phase {
                        Label("Showing the copy on your phone", systemImage: "wifi.slash")
                            .font(.brand(.subheadline))
                            .foregroundStyle(Theme.inkSoft)
                            .padding(.horizontal)
                    }
                    let upcoming = saved.events.filter { !$0.isPast() }
                    ForEach(upcoming) { EventLink(event: $0).padding(.horizontal) }
                    let past = saved.events.filter { $0.isPast() }
                    if !past.isEmpty {
                        SectionTitle("Past events")
                        ForEach(past.reversed()) { EventLink(event: $0).padding(.horizontal) }
                    }
                } else {
                    switch saved.phase {
                    case .signedOut, .loading:
                        ProgressView().frame(maxWidth: .infinity).padding(.vertical, 60)
                    case .failed(let message):
                        RetryView(title: "Couldn't load your saved events", message: message) { await saved.refresh() }
                    case .loaded:
                        ContentUnavailableView(
                            "Nothing saved yet", systemImage: "bookmark",
                            description: Text("Tap the bookmark on an event to keep it here."))
                    }
                }
            }
            .padding(.vertical)
        }
        .refreshable { await saved.refresh() }
        // Picks up changes made on the web.
        .task { if saved.phase != .loading { await saved.refresh() } }
    }
}
