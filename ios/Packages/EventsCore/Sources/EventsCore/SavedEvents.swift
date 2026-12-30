import Foundation
import Observation

/// The signed-in person's saved events, with a copy on the phone so they can
/// be read offline.
@MainActor @Observable
public final class SavedEvents {
    public enum Phase: Equatable, Sendable {
        /// Nobody is signed in.
        case signedOut
        case loading
        case loaded
        /// Events from the copy on the phone, if any, are still showing.
        case failed(String)
    }

    public private(set) var phase = Phase.signedOut
    /// Soonest first.
    public private(set) var events: [Event] = []

    private struct Copy: Codable {
        let owner: String
        let events: [Event]
    }

    private let api: APIClient
    private let file: URL?
    private var owner: String?
    private var changing: Set<String> = []
    /// Counts saves and unsaves, to spot one that happened during a refresh.
    private var changes = 0

    /// Without a file, nothing is kept on the phone.
    public init(api: APIClient, file: URL?) {
        self.api = api
        self.file = file
    }

    public func contains(_ eventID: String) -> Bool {
        events.contains { $0.id == eventID }
    }

    /// Shows the copy on the phone, if it belongs to this account.
    public func open(for owner: String) {
        guard owner != self.owner else { return }
        close()
        self.owner = owner
        phase = .loading
        if let copy = file.flatMap(Self.copy), copy.owner == owner { events = copy.events }
    }

    /// Whatever is in the copy, for the watch face, which can't sign in.
    public nonisolated static func events(in file: URL) -> [Event] {
        copy(in: file)?.events ?? []
    }

    private nonisolated static func copy(in file: URL) -> Copy? {
        (try? Data(contentsOf: file)).flatMap { try? JSON.decoder.decode(Copy.self, from: $0) }
    }

    /// Leaves the copy on the phone, since an account can look signed out for
    /// a moment while the app starts.
    public func close() {
        owner = nil
        events = []
        changing = []
        phase = .signedOut
    }

    /// For signing out on purpose, or deleting the account.
    public func erase() {
        close()
        if let file { try? FileManager.default.removeItem(at: file) }
    }

    public func refresh() async {
        guard let owner else { return }
        let changesBefore = changes
        do {
            let result = try await api.savedEvents()
            guard owner == self.owner, !Task.isCancelled else { return }
            // If something was saved meanwhile, this answer may not include it.
            if changes == changesBefore, changing.isEmpty { show(result) }
            phase = .loaded
        } catch {
            guard owner == self.owner, !Task.isCancelled else { return }
            phase = .failed(error.userMessage)
        }
    }

    /// Saves or unsaves. The change shows at once, and is undone if it fails.
    public func toggle(_ event: Event) async throws {
        if contains(event.id) {
            try await change(event, undo: { $0 + [event] }, apply: { $0.filter { $0.id != event.id } }) {
                try await $0.unsave(eventID: event.id)
            }
        } else {
            try await save(event)
        }
    }

    public func save(_ event: Event) async throws {
        guard !contains(event.id) else { return }
        try await change(event, undo: { $0.filter { $0.id != event.id } }, apply: { $0 + [event] }) {
            try await $0.save(eventID: event.id)
        }
    }

    private func change(
        _ event: Event, undo: ([Event]) -> [Event], apply: ([Event]) -> [Event],
        request: (APIClient) async throws -> Void
    ) async throws {
        // Ignores a second tap until the first has finished.
        guard let owner, changing.insert(event.id).inserted else { return }
        changes += 1
        show(apply(events))
        do {
            try await request(api)
            if owner == self.owner { changing.remove(event.id) }
        } catch {
            if owner == self.owner {
                changing.remove(event.id)
                show(undo(events))
            }
            throw error
        }
    }

    private func show(_ newEvents: [Event]) {
        events = newEvents.sorted { $0.startTime < $1.startTime }
        guard let file, let owner else { return }
        // Only a convenience: without it, saved events need a connection.
        try? FileManager.default.createDirectory(
            at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSON.encoder.encode(Copy(owner: owner, events: events)).write(to: file, options: .atomic)
    }
}
