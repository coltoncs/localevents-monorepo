import EventsCore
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
    private(set) var account = Account.signedOut
    private(set) var needsUpdate = false

    init(api: APIClient = AppEnvironment.apiClient) {
        self.api = api
    }

    /// Fetching the user also creates their server record, which every other
    /// account request needs.
    func syncAccount(isSignedIn: Bool) async {
        guard isSignedIn else {
            account = .signedOut
            return
        }
        account = .loading
        do {
            let user = try await api.me()
            if !Task.isCancelled { account = .signedIn(user) }
        } catch {
            if !Task.isCancelled { account = .failed(error.userMessage) }
        }
    }

    /// If the check fails, the app carries on as normal.
    func checkVersion() async {
        guard let config = try? await api.appConfig() else { return }
        needsUpdate = config.requiresUpdate(from: AppEnvironment.version)
    }
}
