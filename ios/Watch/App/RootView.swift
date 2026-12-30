import EventsCore
import SwiftUI

struct RootView: View {
    @Environment(WatchModel.self) private var model

    var body: some View {
        @Bindable var model = model
        TabView(selection: $model.screen) {
            NavigationStack(path: $model.savedPath) {
                SavedView().eventDestinations()
            }
            .tag(WatchModel.Screen.saved)
            NavigationStack {
                TodayView().eventDestinations()
            }
            .tag(WatchModel.Screen.today)
        }
        .tabViewStyle(.page)
    }
}

extension View {
    fileprivate func eventDestinations() -> some View {
        navigationDestination(for: WatchModel.Route.self) { route in
            switch route {
            case .event(let event): EventView(event: event)
            case .linkedEvent(let id): LinkedEventView(id: id).id(id)
            }
        }
    }
}

struct SavedView: View {
    @Environment(WatchModel.self) private var model

    var body: some View {
        let events = model.saved.events.filter { !$0.isPast() }
        List(events) { event in
            EventRow(event: event, date: event.shortDate())
        }
        .overlay {
            if !model.isSignedIn {
                ContentUnavailableView(
                    "Not signed in", systemImage: "iphone",
                    description: Text("Sign in to 919events on your iPhone."))
            } else if events.isEmpty {
                switch model.saved.phase {
                case .loading, .signedOut: ProgressView()
                case .failed(let message): Failure(message: message) { await model.saved.refresh() }
                case .loaded:
                    ContentUnavailableView(
                        "Nothing saved", systemImage: "bookmark",
                        description: Text("Events you save show up here."))
                }
            }
        }
        .navigationTitle("Saved")
    }
}

struct TodayView: View {
    @Environment(WatchModel.self) private var model

    var body: some View {
        let today = model.today
        List {
            ForEach(today.events) { event in
                EventRow(event: event, date: event.startText())
            }
            if today.hasMore {
                Button("Show more") { Task { await today.loadMore() } }
            }
        }
        .overlay {
            if today.events.isEmpty {
                switch today.phase {
                case .loading: ProgressView()
                case .failed(let message): Failure(message: message) { await today.reload() }
                case .loaded:
                    ContentUnavailableView("Nothing else today", systemImage: "calendar")
                }
            }
        }
        .navigationTitle("Today")
        .task(id: model.area) { await model.loadToday() }
    }
}

private struct EventRow: View {
    let event: Event
    let date: String

    var body: some View {
        NavigationLink(value: WatchModel.Route.event(event)) {
            VStack(alignment: .leading, spacing: 2) {
                Text(date).font(.caption2).foregroundStyle(.tint)
                Text(event.title).font(.headline).lineLimit(3)
                if let venue = event.venueName, !venue.isEmpty {
                    Text(venue).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            .padding(.vertical, 4)
        }
    }
}

struct Failure: View {
    let message: String
    let retry: () async -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 10) {
                Text(message).font(.footnote).multilineTextAlignment(.center)
                Button("Try again") { Task { await retry() } }
            }
        }
    }
}
