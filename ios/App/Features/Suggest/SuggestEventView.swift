import EventsCore
import SwiftUI

/// Suggests a new event, or changes to an existing one.
struct SuggestEventView: View {
    let api: APIClient
    @State private var draft: EventDraft
    private let blank: EventDraft

    init(editing event: Event? = nil, api: APIClient) {
        self.api = api
        blank = event.map(EventDraft.init(editing:)) ?? EventDraft()
        _draft = State(initialValue: blank)
    }

    private var isNew: Bool { draft.original == nil }

    var body: some View {
        SuggestionSheet(
            title: isNew ? "Suggest an event" : "Suggest a change",
            canSend: draft.problem() == nil, hasChanges: draft != blank, hint: hint,
            send: { try await api.send(draft.suggestion) }
        ) {
            Section("Title") { TextField("Name of the event", text: $draft.title, axis: .vertical) }
            when
            place
            price
            Section("Description") {
                if draft.description.isEditable {
                    TextField("What to expect", text: $draft.description.text, axis: .vertical)
                        .lineLimit(4...)
                } else {
                    Text("This description has links or formatting, so it can only be changed on 919events.com.")
                        .foregroundStyle(Theme.inkSoft)
                }
            }
            tags("Categories", EventCategory.all, $draft.categories)
            if isNew, draft.categories.contains("Music") { tags("Music genres", EventDraft.genres, $draft.genres) }
        }
    }

    private var when: some View {
        Section("When") {
            DatePicker("Starts", selection: $draft.start)
            Toggle("Has an end time", isOn: Binding { draft.end != nil } set: {
                draft.end = $0 ? draft.start.addingTimeInterval(2 * 60 * 60) : nil
            })
            if draft.end != nil {
                DatePicker("Ends", selection: Binding { draft.end ?? draft.start } set: { draft.end = $0 })
            }
        }
        .onChange(of: draft.start) { old, new in
            // Keeps the length when the start moves.
            if let end = draft.end { draft.end = end.addingTimeInterval(new.timeIntervalSince(old)) }
        }
    }

    private var place: some View {
        Section("Where") {
            NavigationLink {
                PlacePicker(api: api) { draft.place = $0 }
            } label: {
                if let place = draft.place, !place.summary.isEmpty {
                    Text(place.summary)
                } else {
                    Text(draft.place == nil ? "Find the place" : "Change the place")
                }
            }
            if draft.place != nil {
                TextField("Venue name", text: Binding { draft.place?.name ?? "" } set: { draft.place?.name = $0 })
            }
        }
    }

    private var price: some View {
        Section("Tickets") {
            Toggle("Free", isOn: $draft.isFree)
            if !draft.isFree {
                amount("Price from", $draft.priceMin)
                amount("Price to", $draft.priceMax)
            }
            TextField("Ticket or event link", text: $draft.ticketLink)
                .keyboardType(.URL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
        }
    }

    private func amount(_ name: String, _ value: Binding<Decimal?>) -> some View {
        LabeledContent(name) {
            TextField("Optional", value: value, format: .number.precision(.fractionLength(0...2)))
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .accessibilityLabel("\(name), in dollars")
        }
    }

    private func tags(_ title: String, _ names: [String], _ selection: Binding<Set<String>>) -> some View {
        Section {
            DisclosureGroup {
                ForEach(names, id: \.self) { name in
                    Toggle(name, isOn: Binding { selection.wrappedValue.contains(name) } set: { isOn in
                        if isOn { selection.wrappedValue.insert(name) } else { selection.wrappedValue.remove(name) }
                    })
                }
            } label: {
                LabeledContent(title, value: selection.wrappedValue.sorted().joined(separator: ", "))
            }
        }
    }

    private var hint: String? {
        switch draft.problem() {
        case .title: "Add a title to send this."
        case .place: "Add a place and its name to send this."
        case .past: "The start has already passed."
        case .endsBeforeStart: "The end must be after the start."
        case .ticketLink: "Check the ticket link. It should look like example.com/tickets."
        case .prices: "The highest price is below the lowest."
        case .nothingChanged, nil: nil
        }
    }
}
