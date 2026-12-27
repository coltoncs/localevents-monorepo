import Foundation

public enum EventCategory {
    /// Same names and order as the web's EventFilters.tsx.
    public static let all = [
        "Music", "Sports", "Arts", "Kids", "Food & Drink", "Tech",
        "Entertainment", "Community", "Outdoors", "Nightlife", "Canes",
    ]
}

public struct EventQuery: Hashable, Sendable {
    public enum Sort: String, Sendable, CaseIterable {
        case distance
        case priceAscending = "price_asc"
        case priceDescending = "price_desc"
    }

    public var area: SearchArea
    public var dates = DateFilter.any
    public var categories: Set<String> = []
    public var search = ""
    public var venueID: String?
    /// Nil is the server's default: by day, or by relevance when searching.
    public var sort: Sort?

    public init(area: SearchArea) {
        self.area = area
    }

    /// Everything upcoming at one venue, wherever in the region it is.
    public init(venue: Venue) {
        self.init(area: SearchArea(
            name: venue.name, center: .init(latitude: venue.latitude, longitude: venue.longitude), radiusMiles: 100))
        venueID = venue.id
    }

    /// How many filters are on, not counting the area or search text.
    public var filterCount: Int {
        categories.count + (dates == .any ? 0 : 1) + (sort == nil ? 0 : 1)
    }

    func items(now: Date = .now) -> [URLQueryItem] {
        var items = area.queryItems
        if let days = dates.days(now: now) {
            items.append(.init(name: "date", value: Self.day(days.first)))
            items.append(.init(name: "end_date", value: Self.day(days.last)))
        }
        if !categories.isEmpty {
            // A stable order lets identical searches share a cached response.
            items.append(.init(name: "category", value: categories.sorted().joined(separator: ",")))
        }
        let search = search.trimmingCharacters(in: .whitespacesAndNewlines)
        if !search.isEmpty { items.append(.init(name: "search", value: search)) }
        if let venueID { items.append(.init(name: "venue_id", value: venueID)) }
        if let sort { items.append(.init(name: "sort", value: sort.rawValue)) }
        return items
    }

    static func day(_ date: Date) -> String {
        let parts = Calendar.eastern.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year!, parts.month!, parts.day!)
    }
}

extension SearchArea {
    var queryItems: [URLQueryItem] {
        [
            .init(name: "lat", value: String(center.latitude)),
            .init(name: "lng", value: String(center.longitude)),
            .init(name: "radius", value: String(radiusMiles)),
        ]
    }
}
