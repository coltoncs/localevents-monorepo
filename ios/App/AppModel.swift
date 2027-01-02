import EventsCore
import Foundation
import Observation

enum AppTab { case discover, map, saved, profile }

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

    // Where the app is. Links and notifications change it.
    var tab = AppTab.discover
    var discoverPath: [Route] = []
    /// Set by the weekly notification until Discover has shown the week.
    var showsWeek = false
    /// Goes up with every link, so open sheets know to get out of the way.
    private(set) var linkCount = 0

    /// Nil is no reminders.
    private(set) var reminderLead: Reminder.Lead?

    /// Clerk's ID, known even when the server can't be reached.
    private var userID: String?
    private let notifications: Notifications
    private let defaults: UserDefaults
    private var deviceToken: String?

    init(
        api: APIClient, savedFile: URL? = nil, notifications: Notifications = .none,
        defaults: UserDefaults = .standard
    ) {
        self.api = api
        self.notifications = notifications
        self.defaults = defaults
        saved = SavedEvents(api: api, file: savedFile)
        reminderLead = defaults.string(forKey: "reminderLead").flatMap(Reminder.Lead.init)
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
        // Apple may change the token at any time, so this is on every launch.
        if self.userID == userID, await notifications.isAllowed() { notifications.registerForPush() }
    }

    func retryAccount() async {
        if case .failed = account { await syncAccount(userID: userID) }
    }

    /// Picks up a change made elsewhere, such as being approved as an author.
    func refreshUser() async throws {
        let id = userID
        let user = try await api.me()
        if id != nil, id == userID { account = .signedIn(user) }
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
        notifications.schedule([])
        // Also stops pushes if the server couldn't be told.
        notifications.unregisterForPush()
        deviceToken = nil
    }

    private func saveAfterSignIn() async {
        guard let event = eventToSave else { return }
        eventToSave = nil
        do { try await saved.save(event) } catch { saveProblem = error.userMessage }
    }

    // MARK: Links

    func open(_ link: DeepLink) {
        linkCount += 1
        tab = .discover
        switch link {
        case .event(let id): discoverPath = [.linkedEvent(id: id)]
        case .venue(let id): discoverPath = [.venue(id: id)]
        case .week:
            discoverPath = []
            showsWeek = true
        }
    }

    // MARK: Notifications

    /// Asks iOS for permission if needed. False means it's turned off there.
    func allowNotifications() async -> Bool {
        guard await notifications.requestPermission() else { return false }
        if user != nil { notifications.registerForPush() }
        return true
    }

    /// False means notifications are turned off in iOS, and nothing changed.
    func setReminders(_ lead: Reminder.Lead?) async -> Bool {
        if lead != nil, await !allowNotifications() { return false }
        reminderLead = lead
        defaults.set(lead?.rawValue, forKey: "reminderLead")
        updateReminders()
        return true
    }

    func updateReminders() {
        // An empty list may only mean that saved events haven't loaded yet.
        guard saved.phase == .loaded || !saved.events.isEmpty else { return }
        notifications.schedule(reminderLead.map { Reminder.plan(for: saved.events, lead: $0) } ?? [])
    }

    func registerDevice(token: Data) async {
        let token = token.map { String(format: "%02x", $0) }.joined()
        guard user != nil else { return }
        deviceToken = token
        // Tried again on the next launch if it fails.
        try? await api.registerDevice(token: token, sandbox: AppEnvironment.usesPushSandbox)
    }

    /// Must run before Clerk signs out, while requests are still allowed.
    func removeDevice() async {
        guard let deviceToken else { return }
        let api = api
        // Signing out shouldn't hang on a bad connection.
        await withTaskGroup(of: Void.self) { group in
            group.addTask { try? await api.removeDevice(token: deviceToken) }
            group.addTask { try? await Task.sleep(for: .seconds(5)) }
            await group.next()
            group.cancelAll()
        }
    }

    // MARK: Ratings

    /// True once per version, after a save by someone who has kept a few
    /// events. Apple decides whether the question really appears.
    func shouldAskForRating(version: String = AppEnvironment.version) -> Bool {
        guard saved.events.count >= 3, defaults.string(forKey: "ratingAskedVersion") != version else { return false }
        defaults.set(version, forKey: "ratingAskedVersion")
        return true
    }

    // MARK: Version

    /// If the check fails, the app carries on as normal.
    func checkVersion() async {
        guard let config = try? await api.appConfig() else { return }
        needsUpdate = config.requiresUpdate(from: AppEnvironment.version)
    }
}
