import EventsCore
import SwiftUI

/// Edits a copy of the search, which is applied with "Show events".
struct FilterView: View {
    @Binding var query: EventQuery
    /// The map sets its own area and has no order, so it hides those.
    private let isForMap: Bool
    @State private var draft: EventQuery
    @State private var firstDay: Date
    @State private var lastDay: Date
    @Environment(\.dismiss) private var dismiss

    init(query: Binding<EventQuery>, isForMap: Bool = false) {
        self.isForMap = isForMap
        _query = query
        _draft = State(initialValue: query.wrappedValue)
        var days = (first: Date.now, last: Date.now)
        if case .range(let first, let last) = query.wrappedValue.dates { days = (first, last) }
        _firstDay = State(initialValue: days.first)
        _lastDay = State(initialValue: days.last)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("When", selection: $draft.dates) {
                        ForEach(DateFilter.presets, id: \.self) { Text($0.name).tag($0) }
                        Text("Choose dates").tag(DateFilter.range(firstDay, lastDay))
                    }
                    if case .range = draft.dates {
                        DatePicker("From", selection: $firstDay, in: today..., displayedComponents: .date)
                        DatePicker("To", selection: $lastDay, in: max(firstDay, today)..., displayedComponents: .date)
                    }
                    if !isForMap {
                        Picker("Within", selection: $draft.area.radiusMiles) {
                            ForEach(radii, id: \.self) { Text("\(Int($0)) miles").tag($0) }
                        }
                        Picker("Sort by", selection: $draft.sort) {
                            Text("Date").tag(EventQuery.Sort?.none)
                            ForEach(EventQuery.Sort.allCases, id: \.self) { Text($0.name).tag(Optional($0)) }
                        }
                    }
                }
                Section("Categories") {
                    ForEach(EventCategory.all, id: \.self) { category in
                        Toggle(category, isOn: isOn(category))
                    }
                }
            }
            .font(.brand(.body))
            // The days on offer are Eastern days, like the events.
            .environment(\.calendar, .eastern)
            .environment(\.timeZone, Calendar.eastern.timeZone)
            .onChange(of: firstDay) {
                lastDay = max(firstDay, lastDay)
                draft.dates = .range(firstDay, lastDay)
            }
            .onChange(of: lastDay) { draft.dates = .range(firstDay, lastDay) }
            .navigationTitle("Filters")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("Reset") {
                        draft.dates = .any
                        draft.categories = []
                        draft.sort = nil
                    }
                    .disabled(draft.filterCount == 0)
                }
            }
            .safeAreaInset(edge: .bottom) {
                Button("Show events") {
                    query = draft
                    dismiss()
                }
                .buttonStyle(.primary)
                .padding()
            }
        }
        .tint(Theme.link)
    }

    private var today: Date { Calendar.eastern.startOfDay(for: .now) }

    /// Includes the area's own radius, so the picker always has a selection.
    private var radii: [Double] {
        Array(Set([5, 10, 15, 20, 25, draft.area.radiusMiles])).sorted()
    }

    private func isOn(_ category: String) -> Binding<Bool> {
        Binding {
            draft.categories.contains(category)
        } set: { isOn in
            if isOn { draft.categories.insert(category) } else { draft.categories.remove(category) }
        }
    }
}

extension DateFilter {
    var name: String {
        switch self {
        case .any: "Any time"
        case .today: "Today"
        case .tomorrow: "Tomorrow"
        case .weekend: "This weekend"
        case .nextSevenDays: "Next 7 days"
        case .range: "Choose dates"
        }
    }
}

extension EventQuery.Sort {
    fileprivate var name: String {
        switch self {
        case .distance: "Distance"
        case .priceAscending: "Price, low to high"
        case .priceDescending: "Price, high to low"
        }
    }
}
