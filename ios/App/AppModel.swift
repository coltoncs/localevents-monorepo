import EventsCore
import Foundation
import Observation

@MainActor @Observable
final class AppModel {
    enum Account: Equatable {
        case signedOut
        case loading
        case signedIn(EventsCore.User)
        case failed(String)
    }

    let api: APIClient
    let saved: SavedEvents
    private(set) var account = Account.signedOut
    private(set) var needsUpdate = false
    /// An event whose Save button started the sign-in. Saved once that's done.
    var eventToSave: Event?
    /// Why the save after signing in failed.
    var saveProblem: String?

    /// Clerk's ID, known even when the server can't be reached.
    private var userID: String?

    init(api: APIClient, savedFile: URL? = nil) {
        self.api = api
        saved = SavedEvents(api: api, file: savedFile)
    }

    var isSignedIn: Bool { userID != nil }

    var user: EventsCore.User? {
        if case .signedIn(let user) = account { user } else { nil }
    }

    // MARK: Account

    /// Fetching the user also creates their server record, which every other
    /// account request needs.
    func syncAccount(userID: String?) async {
        self.userID = userID
        guard let userID else {
            account = .signedOut
            saved.close()
            return
        }
        saved.open(for: userID)
        account = .loading
        do {
            let user = try await api.me()
            guard !Task.isCancelled, userID == self.userID else { return }
            account = .signedIn(user)
        } catch {
            if !Task.isCancelled, userID == self.userID { account = .failed(error.userMessage) }
            // Saved events have their own offline copy and error.
            await saved.refresh()
            return
        }
        await saved.refresh()
        await saveAfterSignIn()
    }

    func retryAccount() async {
        if case .failed = account { await syncAccount(userID: userID) }
    }

    func update(_ settings: LocationSettings) async throws {
        let user = try await api.update(settings)
        if isSignedIn { account = .signedIn(user) }
    }

    /// Permanent. Afterwards the session is dead, so Clerk must be signed out too.
    func deleteAccount() async throws {
        try await api.deleteAccount()
        forgetAccount()
    }

    /// For leaving on purpose: also removes what's kept on the phone.
    func forgetAccount() {
        userID = nil
        account = .signedOut
        saved.erase()
    }

    private func saveAfterSignIn() async {
        guard let event = eventToSave else { return }
        eventToSave = nil
        do { try await saved.save(event) } catch { saveProblem = error.userMessage }
    }

    // MARK: Version

    /// If the check fails, the app carries on as normal.
    func checkVersion() async {
        guard let config = try? await api.appConfig() else { return }
        needsUpdate = config.requiresUpdate(from: AppEnvironment.version)
    }
}
