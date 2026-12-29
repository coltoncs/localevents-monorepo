import EventsCore
import SwiftUI

/// Picks the person's own area: a city or where they are now, and a distance.
struct LocationSettingsView: View {
    @Environment(AppModel.self) private var app
    @State private var center: Coordinate?
    @State private var radiusMiles: Int
    @State private var isLocating = false
    @State private var isSaving = false
    @State private var problem: String?

    private let onSaved: () -> Void

    init(area: SearchArea?, onSaved: @escaping () -> Void) {
        _center = State(initialValue: area?.center)
        _radiusMiles = State(initialValue: Int(area?.radiusMiles ?? 25))
        self.onSaved = onSaved
    }

    var body: some View {
        Form {
            Section("Where") {
                ForEach(Triangle.cities, id: \.name) { city in
                    row(city.name, isSelected: city.center == selectedCity?.center) { center = city.center }
                }
                row(
                    isLocating ? "Finding you…" : "My current location",
                    isSelected: center != nil && selectedCity == nil
                ) { Task { await locate() } }
                .disabled(isLocating)
            }
            Section {
                Picker("Within", selection: $radiusMiles) {
                    ForEach(radii, id: \.self) { Text("\($0) miles").tag($0) }
                }
            } footer: {
                Text("Discover starts here, and your weekly digest covers this area.")
            }
            if let problem {
                Text(problem).foregroundStyle(.red)
            }
        }
        .font(.brand(.body))
        .readableWidth()
        .navigationTitle("Your area")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") { Task { await save() } }
                    .disabled(center == nil || isSaving)
            }
        }
    }

    private func row(_ name: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(name).foregroundStyle(Theme.ink)
                Spacer()
                if isSelected { Image(systemName: "checkmark").foregroundStyle(Theme.link) }
            }
            .contentShape(.rect)
        }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    /// The web's map picker can store a point that's nearly, not exactly, a city.
    private var selectedCity: SearchArea? {
        center.flatMap { center in Triangle.cities.first { $0.center.miles(to: center) < 0.5 } }
    }

    private var radii: [Int] { SearchArea.radiusChoices(including: Double(radiusMiles)).map { Int($0) } }

    private func locate() async {
        isLocating = true
        defer { isLocating = false }
        problem = nil
        do {
            center = try await UserLocation.current()
        } catch {
            problem = "\(error.title). \(error.message)"
        }
    }

    private func save() async {
        guard let center else { return }
        isSaving = true
        defer { isSaving = false }
        do {
            try await app.update(LocationSettings(
                latitude: center.latitude, longitude: center.longitude, radiusMiles: radiusMiles))
            onSaved()
        } catch {
            problem = error.userMessage
        }
    }
}
