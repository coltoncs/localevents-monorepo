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
        if path == "me" || path.hasPrefix("me/"), let token = try await token() {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        } else if path == "suggestions", let token = try? await token() {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }

        let (data, response) = try await transport(request)
        guard let http = response as? HTTPURLResponse else { throw APIError.notHTTP }
        guard (200..<300).contains(http.statusCode) else {
            let message = (try? JSONDecoder().decode([String: String].self, from: data))?["error"]
            throw APIError.status(http.statusCode, message: message ?? "")
        }
        return data
    }
}
