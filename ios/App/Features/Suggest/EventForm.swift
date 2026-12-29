import EventsCore
import SwiftUI

/// A new event, or changes to an existing one. People who may post events
/// change the site directly, and everyone else sends a suggestion.
struct EventForm: View {
    let api: APIClient
    @State private var draft: EventDraft
    @State private var isUploading = false
    @State private var changesWholeSeries = false
    private let blank: EventDraft
    private let postsDirectly: Bool
    private let onSaved: () async -> Void

    init(
        _ draft: EventDraft = EventDraft(), postsDirectly: Bool, api: APIClient,
        onSaved: @escaping () async -> Void = {}
    ) {
        self.api = api
        self.postsDirectly = postsDirectly
        self.onSaved = onSaved
        blank = draft
        _draft = State(initialValue: draft)
    }

    private var isNew: Bool { draft.original == nil }

    var body: some View {
        DraftSheet(
            title: title, purpose: purpose, canSend: draft.problem() == nil && !isUploading,
            hasChanges: draft != blank, hint: hint, send: send
        ) {
            Section("Title") { TextField("Name of the event", text: $draft.title, axis: .vertical) }
            if postsDirectly {
                Section("Photo") { PhotoField(url: $draft.imageURL, isUploading: $isUploading, api: api) }
                if draft.original?.seriesID != nil { series }
            }
            if !changesWholeSeries { when }
            if postsDirectly, isNew { moreDates }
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
            if isNew || postsDirectly, draft.categories.contains("Music") { tags("Music genres", EventDraft.genres, $draft.genres) }
        }
    }

    private var title: String {
        if postsDirectly { isNew ? "New event" : "Edit event" } else { isNew ? "Suggest an event" : "Suggest a change" }
    }

    private var purpose: DraftPurpose {
        if postsDirectly { isNew ? .post : .save } else { .suggest }
    }

    private func send() async throws {
        if !postsDirectly {
            try await api.send(draft.suggestion)
        } else if isNew {
            try await api.post(draft)
            await onSaved()
        } else {
            try await api.saveChanges(draft, wholeSeries: changesWholeSeries)
            await onSaved()
        }
    }

    private var series: some View {
        Section {
            Toggle("Change every date", isOn: $changesWholeSeries)
        } footer: {
            Text(changesWholeSeries
                ? "Each date in this series gets these details and keeps its own time."
                : "This event is on several dates. Only this one will change.")
        }
        .onChange(of: changesWholeSeries) {
            // Hidden, so changes to them wouldn't be noticed.
            draft.start = blank.start
            draft.end = blank.end
        }
    }

    private var moreDates: some View {
        Section {
            ForEach(draft.moreStarts.indices, id: \.self) { index in
                DatePicker("Also on", selection: Binding {
                    // Rows outlive a deletion for a moment.
                    draft.moreStarts.indices.contains(index) ? draft.moreStarts[index] : draft.start
                } set: { date in
                    if draft.moreStarts.indices.contains(index) { draft.moreStarts[index] = date }
                })
            }
            .onDelete { draft.moreStarts.remove(atOffsets: $0) }
            Button("Add another date", systemImage: "plus") { draft.addDate() }
        } footer: {
            if !draft.moreStarts.isEmpty { Text("Swipe left on a date to remove it.") }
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
                // The website allows others too.
                ForEach(names + selection.wrappedValue.subtracting(names).sorted(), id: \.self) { name in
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
        case .title: "Add a title to \(postsDirectly ? "post" : "send") this."
        case .place: "Add a place and its name to \(postsDirectly ? "post" : "send") this."
        case .past: "The start has already passed."
        case .repeatedDate: "Two of the dates are the same."
        case .endsBeforeStart: "The end must be after the start."
        case .ticketLink: "Check the ticket link. It should look like example.com/tickets."
        case .prices: "The highest price is below the lowest."
        case .nothingChanged, nil: nil
        }
    }
}
