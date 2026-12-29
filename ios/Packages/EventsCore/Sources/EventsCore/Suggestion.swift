import Foundation

/// A proposed change to an event or venue, or a new event. Someone reviews it
/// before anything changes.
public struct Suggestion: Encodable, Sendable {
    let targetType: String
    /// Nil for something new.
    let targetID: String?
    let action: String
    let changes: [String: Value]

    enum CodingKeys: String, CodingKey {
        case targetType = "target_type"
        case targetID = "target_id"
        case action
        case changes = "proposed_changes"
    }

    enum Value: Codable, Equatable, Sendable {
        case text(String), list([String]), price(Decimal), degrees(Double), flag(Bool), empty

        init(_ date: Date) { self = .text(date.formatted(.iso8601)) }

        init(_ price: Decimal?) { self = price.map(Value.price) ?? .empty }

        init(from decoder: any Decoder) throws {
            let container = try decoder.singleValueContainer()
            if let value = try? container.decode(Bool.self) {
                self = .flag(value)
            } else if let value = try? container.decode(Decimal.self) {
                self = .price(value)
            } else if let value = try? container.decode(String.self) {
                self = .text(value)
            } else if let value = try? container.decode([String].self) {
                self = .list(value)
            } else {
                self = .empty
            }
        }

        func encode(to encoder: any Encoder) throws {
            var container = encoder.singleValueContainer()
            switch self {
            case .text(let value): try container.encode(value)
            case .list(let value): try container.encode(value)
            case .price(let value): try container.encode(value)
            case .degrees(let value): try container.encode(value)
            case .flag(let value): try container.encode(value)
            case .empty: try container.encodeNil()
            }
        }
    }
}

/// Where an event happens: one of the site's venues, or from a map search.
public struct Place: Hashable, Sendable {
    public var name: String
    public let address: String
    public let city: String
    public let state: String
    public let zip: String
    public let coordinate: Coordinate
    /// The site's page for it, and the name it has there.
    private var venueID: String?
    private var venueName: String?

    /// Nil if it's been given another name, as then it's another venue.
    var linkedVenueID: String? { name.trimmed == venueName?.trimmed ? venueID : nil }

    public init(name: String, address: String, city: String, state: String, zip: String, coordinate: Coordinate) {
        self.name = name
        self.address = address
        self.city = city
        self.state = state
        self.zip = zip
        self.coordinate = coordinate
    }

    public init(_ venue: Venue) {
        self.init(
            name: venue.name, address: venue.address, city: venue.city, state: venue.state, zip: venue.zip,
            coordinate: .init(latitude: venue.latitude, longitude: venue.longitude))
        venueID = venue.id
        venueName = venue.name
    }

    init(_ event: Event) {
        self.init(
            name: event.venueName ?? "", address: event.address ?? "", city: event.city ?? "",
            state: event.state ?? "", zip: event.zip ?? "", coordinate: event.coordinate)
        venueID = event.venueID
        venueName = event.venueName
    }

    /// "1 Main St, Durham"
    public var summary: String {
        [address, city].filter { !$0.isEmpty }.joined(separator: ", ")
    }
}

/// The form for an event: a new one, or changes to one. It's either sent as a
/// suggestion or, for people who may post events, straight to the site.
public struct EventDraft: Equatable, Sendable {
    public enum Problem: Equatable, Sendable {
        case title, place, past, endsBeforeStart, repeatedDate, ticketLink, prices, nothingChanged
    }

    /// Same names and order as the web's EventFilters.tsx.
    public static let genres = [
        "Rock", "Pop", "Hip-Hop", "R&B", "Country", "Jazz", "Blues", "Classical", "Folk", "Metal",
        "Punk", "Electronic", "Latin", "Reggae", "Indie", "Alternative", "Soul", "Funk",
    ]

    public var title = ""
    public var place: Place?
    public var start: Date
    public var end: Date?
    /// Further dates for a new event, each lasting as long as the first.
    /// Not for suggestions.
    public var moreStarts: [Date] = []
    public var categories: Set<String> = []
    /// Suggestions only send these for new events: the server can't change an
    /// existing event's that way.
    public var genres: Set<String> = []
    public var description = DescriptionDraft(html: nil)
    public var ticketLink = ""
    public var isFree = false
    public var priceMin: Decimal?
    public var priceMax: Decimal?
    /// Not for suggestions.
    public var imageURL: String?

    /// The event being changed. Nil for a new one.
    public let original: Event?

    /// A new event, tomorrow at 7 PM until changed.
    public init(now: Date = .now) {
        let calendar = Calendar.eastern
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: now)!
        start = calendar.date(bySettingHour: 19, minute: 0, second: 0, of: tomorrow)!
        original = nil
    }

    public init(editing event: Event) {
        original = event
        start = event.startTime
        end = event.endTime == nil ? nil : event.effectiveEnd
        fill(from: event)
    }

    /// A new event like another one, at the same time tomorrow until changed.
    public init(copying event: Event, now: Date = .now) {
        self.init(now: now)
        let calendar = Calendar.eastern
        let time = calendar.dateComponents([.hour, .minute], from: event.startTime)
        start = calendar.date(bySettingHour: time.hour!, minute: time.minute!, second: 0, of: start) ?? start
        if event.endTime != nil {
            end = start.addingTimeInterval(event.effectiveEnd.timeIntervalSince(event.startTime))
        }
        fill(from: event)
    }

    private mutating func fill(from event: Event) {
        title = event.title
        place = Place(event)
        categories = Set(event.categories)
        genres = Set(event.genres)
        imageURL = event.imageURL
        description = DescriptionDraft(html: event.description)
        ticketLink = event.ticketURL ?? ""
        isFree = event.isFree
        priceMin = event.priceMin
        priceMax = event.priceMax
    }

    /// What must be fixed before it can be sent.
    public func problem(now: Date = .now) -> Problem? {
        if title.trimmed.isEmpty { return .title }
        guard let place, original != nil || !place.name.trimmed.isEmpty else { return .place }
        // An event already under way can still be corrected.
        if start < now, start != original?.startTime { return .past }
        if moreStarts.contains(where: { $0 < now }) { return .past }
        if Set(moreStarts + [start]).count <= moreStarts.count { return .repeatedDate }
        if let end, end <= start { return .endsBeforeStart }
        if !ticketLink.trimmed.isEmpty, ticketURL == nil { return .ticketLink }
        if !isFree, let priceMin, let priceMax, priceMax < priceMin { return .prices }
        if original != nil, self == EventDraft(editing: original!) { return .nothingChanged }
        return nil
    }

    public var suggestion: Suggestion {
        Suggestion(
            targetType: "event", targetID: original?.id, action: original == nil ? "create" : "edit",
            changes: changes)
    }

    /// People often leave out "https://".
    var ticketURL: String? {
        let text = ticketLink.trimmed
        let link = text.contains("://") ? text : "https://\(text)"
        guard let url = URL(string: link), ["http", "https"].contains(url.scheme?.lowercased()),
              let host = url.host(), host.contains(".")
        else { return nil }
        return link
    }

    /// Everything filled in for a new event, or only what's different.
    var changes: [String: Suggestion.Value] {
        let before = original.map(EventDraft.init(editing:))
        var changes: [String: Suggestion.Value] = [:]

        if title != before?.title { changes["title"] = .text(title.trimmed) }
        if let place, place != before?.place {
            let old = before?.place
            func add(_ key: String, _ path: KeyPath<Place, String>) {
                let value = place[keyPath: path].trimmed
                if value != old?[keyPath: path] ?? "" { changes[key] = .text(value) }
            }
            add("venue_name", \.name)
            add("address", \.address)
            add("city", \.city)
            add("state", \.state)
            add("zip", \.zip)
            // Together they tell the server that the event has moved.
            if place.coordinate != old?.coordinate {
                changes["latitude"] = .degrees(place.coordinate.latitude)
                changes["longitude"] = .degrees(place.coordinate.longitude)
            }
        }
        if start != before?.start { changes["start_time"] = .init(start) }
        if end != before?.end { changes["end_time"] = end.map { .init($0) } ?? .empty }
        if categories != before?.categories ?? [] { changes["categories"] = .list(categories.sorted()) }
        if before == nil, categories.contains("Music"), !genres.isEmpty { changes["genre"] = .list(genres.sorted()) }
        if let html = description.changedHTML { changes["description"] = .text(html) }
        if ticketLink.trimmed != before?.ticketLink ?? "" {
            changes["ticket_url"] = .text(ticketURL ?? "")
        }
        if isFree != before?.isFree ?? false { changes["is_free"] = .flag(isFree) }
        let prices = isFree ? (nil, nil) : (priceMin, priceMax)
        if prices.0 != before?.priceMin { changes["price_min"] = .init(prices.0) }
        if prices.1 != before?.priceMax { changes["price_max"] = .init(prices.1) }
        return changes
    }
}

/// The form for suggesting changes to a venue.
public struct VenueDraft: Equatable, Sendable {
    public var name: String
    public var address: String
    public var city: String
    public var state: String
    public var zip: String
    public var hours: String
    public var description: DescriptionDraft
    public let original: Venue

    public init(editing venue: Venue) {
        original = venue
        name = venue.name
        address = venue.address
        city = venue.city
        state = venue.state
        zip = venue.zip
        hours = venue.hours ?? ""
        description = DescriptionDraft(html: venue.description)
    }

    public var canSend: Bool { !name.trimmed.isEmpty && !changes.isEmpty }

    public var suggestion: Suggestion {
        Suggestion(targetType: "venue", targetID: original.id, action: "edit", changes: changes)
    }

    var changes: [String: Suggestion.Value] {
        let before = VenueDraft(editing: original)
        var changes: [String: Suggestion.Value] = [:]
        func add(_ key: String, _ path: KeyPath<VenueDraft, String>) {
            if self[keyPath: path] != before[keyPath: path] { changes[key] = .text(self[keyPath: path].trimmed) }
        }
        add("name", \.name)
        add("address", \.address)
        add("city", \.city)
        add("state", \.state)
        add("zip", \.zip)
        add("hours", \.hours)
        if let html = description.changedHTML { changes["description"] = .text(html) }
        return changes
    }
}

/// A description edited as plain text and stored as HTML.
public struct DescriptionDraft: Equatable, Sendable {
    public var text: String
    /// False when editing it as plain text would lose links or formatting.
    public let isEditable: Bool
    private let original: String
    private let originalHTML: String

    init(html: String?) {
        originalHTML = html ?? ""
        let blocks = TextBlock.parse(html: html ?? "")
        isEditable = blocks.allSatisfy { block in
            block.kind == .paragraph && block.runs.allSatisfy { !$0.isBold && !$0.isItalic && $0.link == nil }
        }
        original = blocks.map(\.text).joined(separator: "\n\n")
        text = original
    }

    var html: String { changedHTML ?? originalHTML }

    /// Nil if it's the same as before.
    var changedHTML: String? {
        guard isEditable, text != original else { return nil }
        return text.trimmed.split(separator: /\n\s*\n/).map { paragraph in
            let escaped = String(paragraph).trimmed
                .replacing("&", with: "&amp;").replacing("<", with: "&lt;").replacing(">", with: "&gt;")
                .replacing("\n", with: "<br>")
            return "<p>\(escaped)</p>"
        }.joined()
    }
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
