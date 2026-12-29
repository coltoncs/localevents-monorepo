import EventsCore
import SwiftUI

/// Suggests changes to a venue or, for admins, makes them.
struct VenueForm: View {
    let api: APIClient
    @State private var draft: VenueDraft
    private let blank: VenueDraft
    private let savesDirectly: Bool
    private let onSaved: () async -> Void

    init(editing venue: Venue, savesDirectly: Bool, api: APIClient, onSaved: @escaping () async -> Void) {
        self.api = api
        self.savesDirectly = savesDirectly
        self.onSaved = onSaved
        blank = VenueDraft(editing: venue)
        _draft = State(initialValue: blank)
    }

    var body: some View {
        DraftSheet(
            title: savesDirectly ? "Edit venue" : "Suggest a change", purpose: savesDirectly ? .save : .suggest,
            canSend: draft.canSend, hasChanges: draft != blank, send: send
        ) {
            Section("Name") { TextField("Name", text: $draft.name) }
            Section("Address") {
                TextField("Street", text: $draft.address)
                TextField("City", text: $draft.city)
                TextField("State", text: $draft.state)
                TextField("ZIP code", text: $draft.zip).keyboardType(.numbersAndPunctuation)
            }
            Section("Hours") { TextField("Mon–Fri 9 AM–5 PM", text: $draft.hours, axis: .vertical) }
            Section("Description") {
                if draft.description.isEditable {
                    TextField("About this venue", text: $draft.description.text, axis: .vertical).lineLimit(3...)
                } else {
                    Text("This description has links or formatting, so it can only be changed on 919events.com.")
                        .foregroundStyle(Theme.inkSoft)
                }
            }
        }
    }

    private func send() async throws {
        guard savesDirectly else { return try await api.send(draft.suggestion) }
        try await api.saveChanges(draft)
        await onSaved()
    }
}
