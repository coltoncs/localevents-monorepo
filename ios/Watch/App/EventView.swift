import EventsCore
import MapKit
import SwiftUI

struct EventView: View {
    @Environment(WatchModel.self) private var model
    @State private var event: Event
    @State private var isGone = false
    @State private var problem: String?

    /// Shows what the list already loaded, then refreshes it.
    init(event: Event) {
        _event = State(initialValue: event)
    }

    var body: some View {
        Group {
            if isGone { EventGone() } else { ScrollView { details } }
        }
        .task {
            do { event = try await model.api.event(event.id) } catch APIError.status(404, _) {
                isGone = true
            } catch {
                // Keep showing the copy from the list.
            }
        }
        .alert("Couldn't change your saved events", isPresented: .constant(problem != nil)) {
            Button("OK") { problem = nil }
        } message: { Text(problem ?? "") }
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(event.title).font(.headline).accessibilityAddTraits(.isHeader)
            if event.isPast() {
                Text("This event has already happened").font(.footnote).foregroundStyle(.secondary)
            }
            Text(event.longDate()).font(.footnote).foregroundStyle(.tint)
            VStack(alignment: .leading, spacing: 2) {
                if let venue = event.venueName, !venue.isEmpty { Text(venue).font(.body) }
                if let address = event.fullAddress {
                    Text(address).font(.footnote).foregroundStyle(.secondary)
                }
            }
            if let price = event.priceText() { Text(price).font(.footnote) }
            if model.isSignedIn { saveButton }
            if event.latitude != 0 || event.longitude != 0 {
                Button("Directions", systemImage: "arrow.triangle.turn.up.right.diamond") { showDirections() }
            }
            if let description = event.description, !description.isEmpty {
                ForEach(Array(TextBlock.parse(html: description).enumerated()), id: \.offset) { _, block in
                    Text(block.kind == .listItem ? "• \(block.text)" : block.text)
                        .font(block.kind == .heading ? .headline : .footnote)
                }
                .padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .scenePadding(.horizontal)
    }

    private var saveButton: some View {
        let isSaved = model.saved.contains(event.id)
        return Button(isSaved ? "Saved" : "Save", systemImage: isSaved ? "bookmark.fill" : "bookmark") {
            Task {
                do { try await model.saved.toggle(event) } catch APIError.status(404, _) {
                    problem = "This event is no longer listed."
                } catch {
                    problem = error.userMessage
                }
            }
        }
        .accessibilityAddTraits(isSaved ? .isSelected : [])
        .sensoryFeedback(.selection, trigger: isSaved)
    }

    private func showDirections() {
        let place = MKMapItem(
            location: CLLocation(latitude: event.latitude, longitude: event.longitude),
            address: event.fullAddress.flatMap { MKAddress(fullAddress: $0, shortAddress: nil) })
        place.name = event.venueName ?? event.title
        place.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeDefault])
    }
}

/// An event from the watch face or a notification, which only give its ID.
struct LinkedEventView: View {
    @Environment(WatchModel.self) private var model
    let id: String
    @State private var event: Event?
    @State private var isGone = false
    @State private var problem: String?

    var body: some View {
        // The saved copy works offline.
        if let event = event ?? model.saved.events.first(where: { $0.id == id }) {
            EventView(event: event)
        } else if isGone {
            EventGone()
        } else if let problem {
            Failure(message: problem) { await load() }
        } else {
            ProgressView().task { await load() }
        }
    }

    private func load() async {
        problem = nil
        do { event = try await model.api.event(id) } catch APIError.status(404, _) {
            isGone = true
        } catch {
            if !Task.isCancelled { problem = error.userMessage }
        }
    }
}

private struct EventGone: View {
    var body: some View {
        ContentUnavailableView("This event is no longer listed", systemImage: "calendar.badge.exclamationmark")
    }
}
