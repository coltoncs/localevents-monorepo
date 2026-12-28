import EventsCore
import SwiftUI

/// An event opened from a link or a notification, which only give its ID.
struct LinkedEventView: View {
    let id: String
    let api: APIClient
    @Environment(AppModel.self) private var app
    @State private var event: Event?
    @State private var isGone = false
    @State private var error: String?

    var body: some View {
        // The saved copy makes a reminder work offline.
        if let event = event ?? app.saved.events.first(where: { $0.id == id }) {
            EventView(event: event, api: api)
        } else {
            Group {
                if isGone {
                    EventGoneView()
                } else if let error {
                    RetryView(title: "Couldn't load this event", message: error) { await load() }
                } else {
                    ProgressView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.background)
            .navigationBarTitleDisplayMode(.inline)
            .task { await load() }
        }
    }

    private func load() async {
        error = nil
        do {
            event = try await api.event(id)
        } catch APIError.status(404, _) {
            isGone = true
        } catch {
            if !Task.isCancelled { self.error = error.userMessage }
        }
    }
}

struct EventGoneView: View {
    var body: some View {
        ContentUnavailableView(
            "This event is no longer listed", systemImage: "calendar.badge.exclamationmark",
            description: Text("Past events are removed automatically."))
    }
}
