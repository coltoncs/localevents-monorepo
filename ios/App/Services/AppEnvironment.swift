import ClerkKit
import EventsCore
import Foundation

/// Build settings from Config/App.xcconfig, passed through Info.plist.
enum AppEnvironment {
    static let version = string("CFBundleShortVersionString") ?? "0"
    /// Left out of UI tests, so they never use a real account.
    static let clerkPublishableKey = isStubbed ? nil : string("ClerkPublishableKey")

    /// Development builds get their pushes from a separate Apple server.
    static var usesPushSandbox: Bool {
        #if DEBUG
        true
        #else
        false
        #endif
    }

    static var isStubbed: Bool {
        #if DEBUG
        ProcessInfo.processInfo.environment["STUB_API"] != nil
        #else
        false
        #endif
    }

    /// Where saved events are kept for reading offline. Unsigned builds can't
    /// share it with the widgets, so there it's the app's own folder.
    static let savedFile: URL? = {
        if isStubbed { return nil }
        let own = URL.applicationSupportDirectory.appending(path: "saved.json")
        guard let shared = SavedFile.url else { return own }
        // Version 1.0 kept it in the app's own folder.
        try? FileManager.default.moveItem(at: own, to: shared)
        try? FileManager.default.removeItem(at: own)
        return shared
    }()

    static var apiClient: APIClient {
        #if DEBUG
        if let stub = stubbedClient { return stub }
        #endif
        guard let url = string("APIBaseURL").flatMap(URL.init(string:)) else {
            fatalError("API_BASE_URL is missing or invalid. See Config/App.xcconfig.")
        }
        guard clerkPublishableKey != nil else { return APIClient(baseURL: url) }
        return APIClient(baseURL: url, token: { @MainActor in try await Clerk.shared.auth.getToken() })
    }

    /// UI tests can't sign in through Clerk, so they pass a user instead.
    static var stubUserID: String? {
        #if DEBUG
        ProcessInfo.processInfo.environment["STUB_USER"]
        #else
        nil
        #endif
    }

    #if DEBUG
    /// UI tests pass responses in the launch environment, as JSON that maps
    /// each path to its body, so they don't depend on the live server.
    private static var stubbedClient: APIClient? {
        guard let json = ProcessInfo.processInfo.environment["STUB_API"],
              let responses = try? JSONDecoder().decode([String: String].self, from: Data(json.utf8))
        else { return nil }
        return APIClient(baseURL: URL(string: "https://stub.test")!, transport: { request in
            let url = request.url!
            let body = responses[url.path()]
            let response = HTTPURLResponse(
                url: url, statusCode: body == nil ? 404 : 200, httpVersion: nil, headerFields: nil)!
            return (Data((body ?? "{}").utf8), response)
        })
    }
    #endif

    private static func string(_ key: String) -> String? {
        let value = Bundle.main.object(forInfoDictionaryKey: key) as? String
        return value?.isEmpty == false ? value : nil
    }
}
