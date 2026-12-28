import EventsCore
import SwiftUI

struct SuggestVenueView: View {
    let api: APIClient
    @State private var draft: VenueDraft
    private let blank: VenueDraft

    init(editing venue: Venue, api: APIClient) {
        self.api = api
        blank = VenueDraft(editing: venue)
        _draft = State(initialValue: blank)
    }

    var body: some View {
        SuggestionSheet(
            title: "Suggest a change", canSend: draft.canSend, hasChanges: draft != blank,
            send: { try await api.send(draft.suggestion) }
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
}
