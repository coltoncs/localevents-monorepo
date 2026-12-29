import Foundation

// For people who may post events: applying to, the events themselves, and
// reviewing other people's corrections to them.

public struct AuthorApplication: Decodable, Equatable, Sendable {
    public enum Status: String, Decodable, Sendable { case pending, approved, rejected }

    public let status: Status
    public let submittedAt: Date
    public let reviewNotes: String?

    enum CodingKeys: String, CodingKey {
        case status = "Status"
        case submittedAt = "SubmittedAt"
        case reviewNotes = "ReviewNotes"
    }
}

public struct ApplicationForm: Encodable, Equatable, Sendable {
    public var name = ""
    public var email = ""
    public var experience = ""
    /// Optional.
    public var bio = ""

    public init(email: String = "") { self.email = email }

    enum CodingKeys: String, CodingKey {
        case name = "full_name"
        case email, experience, bio
    }

    public var canSend: Bool {
        !name.trimmed.isEmpty && !experience.trimmed.isEmpty && email.trimmed.contains(/^[^@\s]+@[^@\s]+\.[^@\s]+$/)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(name.trimmed, forKey: .name)
        try container.encode(email.trimmed, forKey: .email)
        try container.encode(experience.trimmed, forKey: .experience)
        try container.encode(bio.trimmed, forKey: .bio)
    }
}

struct EventSeries: Encodable {
    let base: [String: Suggestion.Value]
    let instances: [[String: Suggestion.Value]]
}

extension EventDraft {
    /// The whole event. The server clears whatever is left out.
    var fields: [String: Suggestion.Value] {
        var fields = dates[0]
        func add(_ key: String, _ value: String?) {
            if let value = value?.trimmed, !value.isEmpty { fields[key] = .text(value) }
        }
        add("title", title)
        add("description", description.html)
        add("venue_name", place?.name)
        add("venue_id", place?.linkedVenueID)
        add("address", place?.address)
        add("city", place?.city)
        add("state", place?.state)
        add("zip", place?.zip)
        add("image_url", imageURL)
        add("ticket_url", ticketURL)
        if let place {
            fields["latitude"] = .degrees(place.coordinate.latitude)
            fields["longitude"] = .degrees(place.coordinate.longitude)
        }
        fields["categories"] = .list(categories.sorted())
        fields["genre"] = .list(categories.contains("Music") ? genres.sorted() : [])
        fields["is_free"] = .flag(isFree)
        if !isFree {
            if let priceMin { fields["price_min"] = .price(priceMin) }
            if let priceMax { fields["price_max"] = .price(priceMax) }
        }
        return fields
    }

    /// The first date, then the others.
    var dates: [[String: Suggestion.Value]] {
        ([start] + moreStarts.sorted()).map { date in
            var times = ["start_time": Suggestion.Value(date)]
            if let end { times["end_time"] = .init(date.addingTimeInterval(end.timeIntervalSince(start))) }
            return times
        }
    }

    /// Adds a date a week after the last one.
    public mutating func addDate() {
        let last = moreStarts.last ?? start
        moreStarts.append(Calendar.eastern.date(byAdding: .day, value: 7, to: last)!)
    }
}

extension VenueDraft {
    /// The whole venue. The server clears whatever is left out.
    var fields: [String: Suggestion.Value] {
        var fields: [String: Suggestion.Value] = [
            "latitude": .degrees(original.latitude), "longitude": .degrees(original.longitude),
        ]
        for (key, value) in [
            "name": name, "address": address, "city": city, "state": state, "zip": zip, "hours": hours,
            "description": description.html,
        ] where !value.trimmed.isEmpty { fields[key] = .text(value.trimmed) }
        return fields
    }
}

struct UploadSlot: Decodable {
    let url: URL
    let key: String

    enum CodingKeys: String, CodingKey {
        case url = "upload_url"
        case key
    }
}

struct UploadReceipt: Encodable {
    let key: String
    let filename: String
    let contentType: String
    let sizeBytes: Int

    enum CodingKeys: String, CodingKey {
        case key, filename
        case contentType = "content_type"
        case sizeBytes = "size_bytes"
    }
}

struct UploadedImage: Decodable {
    let url: String
    enum CodingKeys: String, CodingKey { case url = "Url" }
}

/// Someone's correction to an event, waiting for its author.
public struct PendingSuggestion: Decodable, Identifiable, Sendable {
    public struct Line: Equatable, Sendable {
        public let label: String
        public let value: String
    }

    public let id: String
    public let eventTitle: String?
    private let changes: [String: Suggestion.Value]?

    enum CodingKeys: String, CodingKey {
        case id = "ID"
        case eventTitle = "TargetName"
        case changes = "ProposedChanges"
    }

    /// Each change in words.
    public func lines(locale: Locale = .current) -> [Line] {
        let labels = [
            ("title", "Title"), ("start_time", "Starts"), ("end_time", "Ends"), ("venue_name", "Venue"),
            ("address", "Address"), ("city", "City"), ("state", "State"), ("zip", "ZIP code"),
            ("latitude", "Map location"), ("is_free", "Free"), ("price_min", "Price from"), ("price_max", "Price to"),
            ("ticket_url", "Ticket link"), ("categories", "Categories"), ("image_url", "Photo"),
            ("description", "Description"),
        ]
        return labels.compactMap { key, label in
            changes?[key].map { Line(label: label, value: words(for: $0, key: key, locale: locale)) }
        }
    }

    private func words(for value: Suggestion.Value, key: String, locale: Locale) -> String {
        if key == "latitude" { return "Moved" }
        let words = switch value {
        case .text(let text) where key.hasSuffix("_time"):
            JSON.parseDate(text).map { date in
                date.formatted(Date.FormatStyle(locale: locale, calendar: .eastern, timeZone: Calendar.eastern.timeZone)
                    .weekday(.abbreviated).month(.abbreviated).day().year().hour().minute())
            } ?? text
        case .text(let html) where key == "description":
            TextBlock.parse(html: html).map(\.text).joined(separator: "\n\n")
        case .text(let text): text
        case .list(let names): names.joined(separator: ", ")
        case .price(let amount): amount.formatted(.currency(code: "USD").locale(locale))
        case .flag(let isOn): isOn ? "Yes" : "No"
        case .degrees, .empty: ""
        }
        return words.isEmpty ? "Removed" : words
    }
}
