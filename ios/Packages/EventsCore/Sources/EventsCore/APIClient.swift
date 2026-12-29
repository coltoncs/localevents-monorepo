import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public enum APIError: Error, Equatable {
    /// The server answered with an error status.
    case status(Int, message: String)
    case notHTTP
}

public struct APIClient: Sendable {
    public typealias Transport = @Sendable (URLRequest) async throws -> (Data, URLResponse)
    /// Returns the current session token, or nil when signed out. Called for
    /// every account request, because Clerk's tokens last about a minute.
    /// Browsing never waits for it, so it keeps working if Clerk is down.
    public typealias TokenProvider = @Sendable () async throws -> String?

    public static let pageSize = 20

    private let baseURL: URL
    private let token: TokenProvider
    private let transport: Transport

    public init(
        baseURL: URL,
        token: @escaping TokenProvider = { nil },
        transport: @escaping Transport = { try await URLSession.shared.data(for: $0) }
    ) {
        self.baseURL = baseURL
        self.token = token
        self.transport = transport
    }

    // MARK: Browsing (works signed out)

    public func appConfig() async throws -> AppConfig {
        try await get("app-config")
    }

    /// Pages start at 1. Listings change between requests, so callers must
    /// drop events they already have when appending a page.
    public func events(_ query: EventQuery, page: Int = 1) async throws -> EventPage {
        try await get("events", query.items() + [
            .init(name: "limit", value: String(Self.pageSize)),
            .init(name: "page", value: String(page)),
        ])
    }

    /// Everything in the area at once, capped by the server at 500.
    public func mapEvents(_ query: EventQuery) async throws -> [Event] {
        let list: EventList = try await get("events/map", query.items())
        return list.events
    }

    public func featuredEvents(in area: SearchArea) async throws -> [Event] {
        let list: EventList = try await get("events/featured", area.queryItems)
        return list.events
    }

    public func event(_ id: String) async throws -> Event {
        try await get("events/\(id)")
    }

    public func series(_ id: String) async throws -> [Event] {
        try await get("events/series/\(id)")
    }

    public func saveCount(eventID: String) async throws -> Int {
        let result: SaveCount = try await get("events/\(eventID)/save-count")
        return result.count
    }

    public func venue(_ id: String) async throws -> Venue {
        try await get("venues/\(id)")
    }

    public func venues(in area: SearchArea) async throws -> [Venue] {
        let list: VenueList = try await get("venues", area.queryItems)
        return list.venues
    }

    /// Works signed out too. Signed in, it's linked to the account.
    public func send(_ suggestion: Suggestion) async throws {
        _ = try await send("POST", "suggestions", body: suggestion)
    }

    // MARK: Account

    /// Call this first after signing in: it creates the server's user record,
    /// and the other account calls return 404 until that exists.
    public func me() async throws -> User {
        try await get("me")
    }

    public func update(_ settings: LocationSettings) async throws -> User {
        try await decode(send("PUT", "me", body: settings))
    }

    public func deleteAccount() async throws {
        _ = try await send("DELETE", "me")
    }

    public func savedEvents() async throws -> [Event] {
        try await get("me/saved")
    }

    public func save(eventID: String) async throws {
        _ = try await send("POST", "me/saved/\(eventID)")
    }

    public func unsave(eventID: String) async throws {
        _ = try await send("DELETE", "me/saved/\(eventID)")
    }

    public func notificationSettings() async throws -> NotificationSettings {
        try await get("me/notifications")
    }

    public func update(_ settings: NotificationSettings) async throws -> NotificationSettings {
        try await decode(send("PUT", "me/notifications", body: settings))
    }

    /// Links this iPhone to the account so it can receive pushes. `sandbox`
    /// is for development builds, which use a separate Apple server.
    public func registerDevice(token: String, sandbox: Bool) async throws {
        _ = try await send("POST", "me/devices", body: Device(token: token, sandbox: sandbox))
    }

    public func removeDevice(token: String) async throws {
        _ = try await send("DELETE", "me/devices/\(token)")
    }

    public func recommendations(in area: SearchArea) async throws -> Recommendations {
        try await get("me/recommendations", area.queryItems)
    }

    public func recordView(eventID: String) async throws {
        _ = try await send("POST", "me/event-views/\(eventID)")
    }

    // MARK: Posting events

    /// Nil if they haven't applied.
    public func authorApplication() async throws -> AuthorApplication? {
        do { return try await get("me/application") } catch APIError.status(404, _) { return nil }
    }

    public func apply(_ form: ApplicationForm) async throws -> AuthorApplication {
        try await decode(send("POST", "author-applications", body: form))
    }

    /// Soonest first, including past ones that haven't been cleaned up yet.
    public func myEvents() async throws -> [Event] {
        try await get("me/events")
    }

    /// Posts one event for each date.
    public func post(_ draft: EventDraft) async throws {
        if draft.moreStarts.isEmpty {
            _ = try await send("POST", "events", body: draft.fields)
        } else {
            _ = try await send("POST", "events/series", body: EventSeries(base: draft.fields, instances: draft.dates))
        }
    }

    /// Replaces the event. With `wholeSeries`, all of its dates get the same
    /// changes but keep their own times.
    public func saveChanges(_ draft: EventDraft, wholeSeries: Bool = false) async throws {
        guard let event = draft.original else { return }
        if wholeSeries, let series = event.seriesID {
            _ = try await send("PUT", "events/series/\(series)", body: draft.fields)
        } else {
            _ = try await send("PUT", "events/\(event.id)", body: draft.fields)
        }
    }

    public func deleteEvent(_ id: String) async throws {
        _ = try await send("DELETE", "events/\(id)")
    }

    /// Only admins.
    public func saveChanges(_ draft: VenueDraft) async throws {
        _ = try await send("PUT", "venues/\(draft.original.id)", body: draft.fields)
    }

    /// Corrections to this person's events that other people have suggested.
    public func suggestionsToReview() async throws -> [PendingSuggestion] {
        try await get("me/suggestions")
    }

    public func approveSuggestion(_ id: String) async throws {
        _ = try await send("POST", "suggestions/\(id)/approve", body: [String: String]())
    }

    public func rejectSuggestion(_ id: String) async throws {
        _ = try await send("POST", "suggestions/\(id)/reject", body: [String: String]())
    }

    /// Stores a photo and returns its address.
    public func upload(jpeg: Data) async throws -> String {
        let name = "photo.jpg", type = "image/jpeg"
        let slot: UploadSlot = try await decode(
            send("POST", "images/presign", body: ["filename": name, "content_type": type]))
        // Goes straight to storage, whose address already carries permission.
        var request = URLRequest(url: slot.url)
        request.httpMethod = "PUT"
        request.httpBody = jpeg
        request.setValue(type, forHTTPHeaderField: "Content-Type")
        _ = try await data(for: request)
        let image: UploadedImage = try await decode(send(
            "POST", "images/confirm",
            body: UploadReceipt(key: slot.key, filename: name, contentType: type, sizeBytes: jpeg.count)))
        return image.url
    }

    private struct VenueList: Decodable {
        let venues: [Venue]
    }

    private struct Device: Encodable {
        let token: String
        let sandbox: Bool
    }

    // MARK: Requests

    private func get<T: Decodable>(_ path: String, _ query: [URLQueryItem] = []) async throws -> T {
        try await decode(send("GET", path, query: query))
    }

    private func decode<T: Decodable>(_ data: Data) throws -> T {
        try JSON.decoder.decode(T.self, from: data)
    }

    private func send(
        _ method: String, _ path: String, query: [URLQueryItem] = [], body: (any Encodable & Sendable)? = nil
    ) async throws -> Data {
        var components = URLComponents(url: baseURL.appending(path: "api/\(path)"), resolvingAgainstBaseURL: false)!
        if !query.isEmpty {
            components.queryItems = query
            // URLComponents leaves "+" alone, but the server reads it as a space.
            components.percentEncodedQuery = components.percentEncodedQuery?
                .replacingOccurrences(of: "+", with: "%2B")
        }
        var request = URLRequest(url: components.url!)
        request.httpMethod = method
        if let body {
            request.httpBody = try JSON.encoder.encode(body)
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        // Suggesting works without an account.
        let needsAccount = path == "me" || path.hasPrefix("me/") || method != "GET" && path != "suggestions"
        if needsAccount, let token = try await token() {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        } else if path == "suggestions", let token = try? await token() {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        return try await data(for: request)
    }

    private func data(for request: URLRequest) async throws -> Data {
        let (data, response) = try await transport(request)
        guard let http = response as? HTTPURLResponse else { throw APIError.notHTTP }
        guard (200..<300).contains(http.statusCode) else {
            let message = (try? JSONDecoder().decode([String: String].self, from: data))?["error"]
            throw APIError.status(http.statusCode, message: message ?? "")
        }
        return data
    }
}
