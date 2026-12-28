import EventsCore
import SwiftUI

struct EventView: View {
    @Environment(AppModel.self) private var app
    @State private var event: Event
    @State private var otherDates: [Event] = []
    @State private var isGone = false
    @State private var isAddingToCalendar = false
    @State private var isSuggesting = false
    @State private var saveCount = 0

    private let api: APIClient

    /// Shows what the list already loaded, then refreshes it.
    init(event: Event, api: APIClient) {
        _event = State(initialValue: event)
        self.api = api
    }

    var body: some View {
        Group {
            if isGone {
                EventGoneView()
            } else {
                ScrollView { details }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.background)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if !isGone {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button("Add to calendar", systemImage: "calendar.badge.plus") { isAddingToCalendar = true }
                        .disabled(event.isPast())
                    SaveButton(event: event)
                    ShareLink(item: event.webURL, subject: Text(event.title))
                }
            }
        }
        .sheet(isPresented: $isAddingToCalendar) { CalendarEditor(event: event).ignoresSafeArea() }
        .closesForLinks($isAddingToCalendar)
        .sheet(isPresented: $isSuggesting) { SuggestEventView(editing: event, api: api) }
        .closesForLinks($isSuggesting)
        .task { await load() }
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 20) {
            if let url = event.imageURL.flatMap(URL.init(string:)) {
                EventImage(url: url, width: 440)
                    .frame(height: 240)
                    .clipShape(.rect(cornerRadius: 16))
            }
            VStack(alignment: .leading, spacing: 8) {
                if !tags.isEmpty {
                    Text(tags.joined(separator: " · "))
                        .font(.brand(.subheadline, .medium))
                        .foregroundStyle(Theme.link)
                }
                Text(event.title)
                    .font(.brand(.title1, .bold))
                    .foregroundStyle(Theme.ink)
                    .accessibilityAddTraits(.isHeader)
                if event.isPast() {
                    Label("This event has already happened", systemImage: "clock.arrow.circlepath")
                        .font(.brand(.subheadline, .medium))
                        .foregroundStyle(Theme.inkSoft)
                }
            }
            facts
            if let url = event.ticketURL.flatMap(URL.init(string:)) {
                Link(destination: url) { Text("Get tickets").frame(maxWidth: .infinity) }
                    .buttonStyle(.primary)
            }
            if let description = event.description, !description.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text("About")
                        .font(.brand(.title3, .bold))
                        .foregroundStyle(Theme.ink)
                        .accessibilityAddTraits(.isHeader)
                    DescriptionText(html: description)
                }
            }
            LocationMap(name: event.venueName ?? event.title, coordinate: event.coordinate)
            VStack(alignment: .leading, spacing: 0) {
                if !event.isPast() {
                    Button { isSuggesting = true } label: {
                        Label("Suggest a change", systemImage: "pencil").frame(minHeight: 44)
                    }
                }
                Link(destination: Support.report(event)) {
                    Label("Report this event", systemImage: "flag").frame(minHeight: 44)
                }
            }
            .font(.brand(.subheadline, .medium))
            .foregroundStyle(Theme.link)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
    }

    private var facts: some View {
        VStack(alignment: .leading, spacing: 16) {
            Fact(icon: "calendar") {
                Text(event.longDate())
                if !otherDates.isEmpty {
                    DisclosureGroup("\(otherDates.count) more \(otherDates.count == 1 ? "date" : "dates")") {
                        VStack(alignment: .leading, spacing: 12) {
                            ForEach(otherDates) { other in
                                NavigationLink(other.shortDate(), value: Route.event(other))
                                    .foregroundStyle(Theme.link)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 10)
                    }
                    .tint(Theme.link)
                }
            }
            if event.venueName != nil || event.fullAddress != nil {
                Fact(icon: "mappin.and.ellipse") {
                    if let name = event.venueName, !name.isEmpty {
                        if let id = event.venueID {
                            NavigationLink(name, value: Route.venue(id: id)).foregroundStyle(Theme.link)
                        } else {
                            Text(name)
                        }
                    }
                    if let address = event.fullAddress {
                        Text(address)
                            .font(.brand(.subheadline))
                            .foregroundStyle(Theme.inkSoft)
                    }
                    DirectionsLink(address: event.fullAddress, coordinate: event.coordinate)
                }
            }
            if let price = event.priceText() {
                Fact(icon: "ticket") { Text(price) }
            }
            if saveCount > 0 {
                Fact(icon: "bookmark") { Text(saveCount == 1 ? "Saved by 1 person" : "Saved by \(saveCount) people") }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(Theme.surface, in: .rect(cornerRadius: 16))
        .overlay { RoundedRectangle(cornerRadius: 16).strokeBorder(Theme.line) }
    }

    private var tags: [String] { event.categories + event.genres }

    private func load() async {
        do {
            event = try await api.event(event.id)
        } catch APIError.status(404, _) {
            isGone = true
            return
        } catch {
            // Keep showing the copy from the list.
        }
        if let id = event.seriesID, let series = try? await api.series(id) {
            otherDates = series.filter { $0.id != event.id && !$0.isPast() }
        }
        if let count = try? await api.saveCount(eventID: event.id) { saveCount = count }
        // Feeds recommendations.
        if app.user != nil { try? await api.recordView(eventID: event.id) }
    }
}

/// An icon with one or more lines beside it.
private struct Fact<Content: View>: View {
    let icon: String
    @ViewBuilder let content: Content
    @ScaledMetric private var iconWidth = 24.0

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Image(systemName: icon)
                .foregroundStyle(Theme.link)
                .frame(width: iconWidth)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 6) { content }
        }
        .font(.brand(.body, .medium))
        .foregroundStyle(Theme.ink)
        .multilineTextAlignment(.leading)
    }
}
