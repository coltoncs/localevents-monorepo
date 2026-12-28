import EventsCore
import SwiftUI

/// Finds a place among the site's venues, then in Apple Maps. Venues come
/// first so that events keep sharing one venue page.
struct PlacePicker: View {
    let api: APIClient
    let onPick: (Place) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var venues: [Place] = []
    @State private var mapPlaces: [Place] = []
    @State private var problem: String?
    @State private var isSearching = false

    var body: some View {
        List {
            if !matchingVenues.isEmpty {
                Section("On 919events") { rows(matchingVenues) }
            }
            if !mapPlaces.isEmpty {
                Section("Apple Maps") { rows(mapPlaces) }
            }
        }
        .font(.brand(.body))
        .overlay {
            if matchingVenues.isEmpty, mapPlaces.isEmpty {
                if query.isEmpty {
                    ContentUnavailableView(
                        "Find the place", systemImage: "mappin.and.ellipse",
                        description: Text("Search by name or address."))
                } else if isSearching {
                    ProgressView()
                } else if let problem {
                    ContentUnavailableView(
                        "Couldn't search", systemImage: "wifi.slash", description: Text(problem))
                } else {
                    ContentUnavailableView.search(text: query)
                }
            }
        }
        .searchable(text: $text, placement: .navigationBarDrawer(displayMode: .always), prompt: "Name or address")
        .autocorrectionDisabled()
        .navigationTitle("Where")
        .navigationBarTitleDisplayMode(.inline)
        // Without the venues, Apple Maps still works.
        .task { venues = ((try? await api.venues(in: Triangle.everywhere)) ?? []).map(Place.init) }
        .task(id: query) { await searchMap() }
    }

    private var query: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var matchingVenues: [Place] {
        guard query.count >= 2 else { return [] }
        // Some venues are listed more than once.
        var seen: Set<String> = []
        let matches = venues.filter {
            $0.name.localizedStandardContains(query) && seen.insert("\($0.name)|\($0.summary)".lowercased()).inserted
        }
        return Array(matches.prefix(8))
    }

    private func rows(_ places: [Place]) -> some View {
        ForEach(places, id: \.self) { place in
            Button {
                onPick(place)
                dismiss()
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(place.name.isEmpty ? place.address : place.name).foregroundStyle(Theme.ink)
                    Text(place.summary)
                        .font(.brand(.subheadline))
                        .foregroundStyle(Theme.inkSoft)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(.rect)
            }
        }
    }

    private func searchMap() async {
        problem = nil
        guard query.count >= 3 else {
            mapPlaces = []
            isSearching = false
            return
        }
        isSearching = true
        // Waits for a pause in typing.
        try? await Task.sleep(for: .milliseconds(350))
        guard !Task.isCancelled else { return }
        do {
            let places = try await PlaceSearch.places(matching: query)
            guard !Task.isCancelled else { return }
            mapPlaces = places
        } catch {
            guard !Task.isCancelled else { return }
            mapPlaces = []
            problem = "Check your connection and try again."
        }
        isSearching = false
    }
}
