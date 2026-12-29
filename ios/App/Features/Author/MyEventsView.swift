import EventsCore
import SwiftUI

/// The events someone has posted, and other people's corrections to them.
struct MyEventsView: View {
    let api: APIClient
    @State private var events: [Event]?
    @State private var suggestions: [PendingSuggestion] = []
    @State private var loadProblem: String?
    @State private var reviewProblem: String?
    @State private var reviewing: String?
    @State private var isPosting = false

    var body: some View {
        Group {
            if let events {
                if events.isEmpty { empty } else { list(events) }
            } else if let loadProblem {
                RetryView(title: "Couldn't load your events", message: loadProblem) { await load() }
            } else {
                ProgressView()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.background)
        .navigationTitle("My events")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Post an event", systemImage: "plus") { isPosting = true }
            }
        }
        .sheet(isPresented: $isPosting) { EventForm(postsDirectly: true, api: api) { await load() } }
        .closesForLinks($isPosting)
        .alert("Couldn't finish the review", isPresented: .constant(reviewProblem != nil)) {
            Button("OK") { reviewProblem = nil }
        } message: { Text(reviewProblem ?? "") }
        // Also on coming back from an event, which may have changed.
        .task { await load() }
    }

    private var empty: some View {
        ContentUnavailableView {
            Label("No events yet", systemImage: "calendar.badge.plus")
        } description: {
            Text("Events you post appear here.")
        } actions: {
            Button("Post an event") { isPosting = true }.buttonStyle(.primary)
        }
    }

    private func list(_ events: [Event]) -> some View {
        let upcoming = events.filter { !$0.isPast() }
        let past = events.filter { $0.isPast() }
        return ScrollView {
            LazyVStack(alignment: .leading, spacing: 14) {
                if !suggestions.isEmpty {
                    SectionTitle("Suggested changes")
                    ForEach(suggestions) { SuggestionCard(suggestion: $0, isBusy: reviewing != nil, review: review) }
                        .padding(.horizontal)
                }
                if !upcoming.isEmpty {
                    SectionTitle("Upcoming")
                    ForEach(upcoming) { EventLink(event: $0) }.padding(.horizontal)
                }
                if !past.isEmpty {
                    SectionTitle("Past")
                    ForEach(past.reversed()) { EventLink(event: $0) }.padding(.horizontal)
                }
            }
            .padding(.vertical)
        }
        .refreshable { await load() }
    }

    private func load() async {
        do {
            async let events = api.myEvents()
            async let suggestions = api.suggestionsToReview()
            (self.events, self.suggestions) = try await (events, suggestions)
            loadProblem = nil
        } catch {
            if !Task.isCancelled { loadProblem = error.userMessage }
        }
    }

    private func review(_ suggestion: PendingSuggestion, isApproved: Bool) {
        guard reviewing == nil else { return }
        reviewing = suggestion.id
        Task {
            defer { reviewing = nil }
            do {
                if isApproved {
                    try await api.approveSuggestion(suggestion.id)
                } else {
                    try await api.rejectSuggestion(suggestion.id)
                }
            } catch APIError.status(404, _), APIError.status(409, _) {
                // Someone else got there first, so it just goes away.
            } catch {
                reviewProblem = error.userMessage
                return
            }
            await load()
        }
    }
}

private struct SuggestionCard: View {
    let suggestion: PendingSuggestion
    let isBusy: Bool
    let review: (PendingSuggestion, _ isApproved: Bool) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(suggestion.eventTitle ?? "Event")
                .font(.brand(.headline, .bold))
                .foregroundStyle(Theme.ink)
                .accessibilityAddTraits(.isHeader)
            ForEach(suggestion.lines(), id: \.label) { line in
                VStack(alignment: .leading, spacing: 2) {
                    Text(line.label).font(.brand(.footnote, .medium)).foregroundStyle(Theme.inkSoft)
                    Text(line.value).font(.brand(.body)).foregroundStyle(Theme.ink)
                }
                .accessibilityElement(children: .combine)
            }
            HStack(spacing: 24) {
                Button("Approve") { review(suggestion, true) }
                Button("Reject", role: .destructive) { review(suggestion, false) }.foregroundStyle(.red)
            }
            .font(.brand(.body, .bold))
            .foregroundStyle(Theme.link)
            .buttonStyle(.borderless)
            .frame(minHeight: 44)
            .disabled(isBusy)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(Theme.surface, in: .rect(cornerRadius: 16))
        .overlay { RoundedRectangle(cornerRadius: 16).strokeBorder(Theme.line) }
    }
}
