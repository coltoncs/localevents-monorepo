import Foundation

// These mirror the server's JSON, pinned in contracts/api. IDs stay strings:
// they are only ever compared and put back into URLs.

public struct Event: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public let title: String
    /// HTML.
    public let description: String?
    public let venueName: String?
    public let address: String?
    public let city: String?
    public let state: String?
    public let zip: String?
    public let latitude: Double
    public let longitude: Double
    public let startTime: Date
    public let endTime: Date?
    public let imageURL: String?
    public let ticketURL: String?
    public let priceMin: Decimal?
    public let priceMax: Decimal?
    public let isFree: Bool
    public let isFeatured: Bool
    public let venueID: String?
    public let seriesID: String?
    /// The user who posted it. Nil for events from other sites.
    public let submittedBy: String?
    private let categoryList: [String]?
    private let genreList: [String]?

    public var categories: [String] { categoryList ?? [] }
    public var genres: [String] { genreList ?? [] }
    public var coordinate: Coordinate { Coordinate(latitude: latitude, longitude: longitude) }

    enum CodingKeys: String, CodingKey {
        case id = "ID"
        case title = "Title"
        case description = "Description"
        case venueName = "VenueName"
        case address = "Address"
        case city = "City"
        case state = "State"
        case zip = "Zip"
        case latitude = "Latitude"
        case longitude = "Longitude"
        case startTime = "StartTime"
        case endTime = "EndTime"
        case imageURL = "ImageUrl"
        case ticketURL = "TicketUrl"
        case priceMin = "PriceMin"
        case priceMax = "PriceMax"
        case isFree = "IsFree"
        case isFeatured = "IsFeatured"
        case venueID = "VenueID"
        case seriesID = "SeriesID"
        case submittedBy = "SubmittedBy"
        case categoryList = "Categories"
        case genreList = "Genre"
    }
}

public struct EventPage: Codable, Sendable {
    public let events: [Event]
    public let total: Int
}

struct EventList: Codable {
    let events: [Event]
}

public struct Venue: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public let name: String
    public let address: String
    public let city: String
    public let state: String
    public let zip: String
    public let latitude: Double
    public let longitude: Double
    public let hours: String?
    public let description: String?

    enum CodingKeys: String, CodingKey {
        case id = "ID"
        case name = "VenueName"
        case address = "Address"
        case city = "City"
        case state = "State"
        case zip = "Zip"
        case latitude = "Latitude"
        case longitude = "Longitude"
        case hours = "Hours"
        case description = "Description"
    }
}

public struct User: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public let username: String?
    public let email: String?
    public let defaultLatitude: Double?
    public let defaultLongitude: Double?
    public let defaultRadiusMiles: Int?
    private let role: String?

    enum CodingKeys: String, CodingKey {
        case id = "ID"
        case username = "Username"
        case email = "Email"
        case defaultLatitude = "DefaultLatitude"
        case defaultLongitude = "DefaultLongitude"
        case defaultRadiusMiles = "DefaultRadiusMiles"
        case role = "Role"
    }
}

/// What to offer. The server checks each request itself.
extension User {
    public var isAdmin: Bool { role == "admin" }
    public var canPostEvents: Bool { isAdmin || role == "author" }

    public func canEdit(_ event: Event) -> Bool {
        isAdmin || canPostEvents && event.submittedBy == id
    }
}

extension User {
    /// Where they chose to look for events, if they have.
    public var homeArea: SearchArea? {
        guard let defaultLatitude, let defaultLongitude else { return nil }
        return SearchArea(
            name: "My area", center: .init(latitude: defaultLatitude, longitude: defaultLongitude),
            radiusMiles: Double(defaultRadiusMiles ?? 25))
    }
}

/// The server replaces all three fields on every update and nulls any that
/// are missing, so none of them is optional here.
public struct LocationSettings: Encodable, Sendable {
    public let latitude: Double
    public let longitude: Double
    public let radiusMiles: Int

    public init(latitude: Double, longitude: Double, radiusMiles: Int) {
        self.latitude = latitude
        self.longitude = longitude
        self.radiusMiles = radiusMiles
    }

    enum CodingKeys: String, CodingKey {
        case latitude = "default_latitude"
        case longitude = "default_longitude"
        case radiusMiles = "default_radius_miles"
    }
}

/// Updates replace the whole object, so change a fetched copy and send it all
/// back. That also preserves the SMS setting, which the app doesn't show.
public struct NotificationSettings: Codable, Hashable, Sendable {
    public enum DigestFormat: String, Codable, Sendable { case daily, bulk }
    public enum EmailStyle: String, Codable, Sendable { case detailed, compact }

    public var emailEnabled: Bool
    var smsEnabled: Bool
    public var digestFormat: DigestFormat
    public var emailStyle: EmailStyle
    /// Nil when the server is too old to send pushes.
    public var pushEnabled: Bool?
    private var preferredCategoryList: [String]?

    /// The server accepts at most three.
    public var preferredCategories: [String] {
        get { preferredCategoryList ?? [] }
        set { preferredCategoryList = newValue }
    }

    enum CodingKeys: String, CodingKey {
        case emailEnabled = "email_enabled"
        case smsEnabled = "sms_enabled"
        case digestFormat = "digest_format"
        case emailStyle = "email_style"
        case pushEnabled = "push_enabled"
        case preferredCategoryList = "preferred_categories"
    }
}

public struct Recommendations: Codable, Sendable {
    /// `learning` means the events are just popular ones, because the person
    /// hasn't saved or viewed enough yet.
    public enum Status: String, Codable, Sendable { case ready, learning }

    public let status: Status
    public let savesRemaining: Int
    public let events: [Event]

    enum CodingKeys: String, CodingKey {
        case status
        case savesRemaining = "saves_remaining"
        case events
    }
}

struct SaveCount: Codable {
    let count: Int
}

public struct AppConfig: Codable, Sendable {
    struct Platform: Codable, Sendable {
        let minVersion: String
        enum CodingKeys: String, CodingKey { case minVersion = "min_version" }
    }

    let ios: Platform

    /// Whether an installed version (such as "1.4.0") is too old for the API.
    public func requiresUpdate(from version: String) -> Bool {
        version.compare(ios.minVersion, options: .numeric) == .orderedAscending
    }
}
