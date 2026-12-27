import ClerkKit
import EventsCore
import Foundation

/// Build settings from Config/App.xcconfig, passed through Info.plist.
enum AppEnvironment {
    static let version = string("CFBundleShortVersionString") ?? "0"
    static let clerkPublishableKey = string("ClerkPublishableKey")

    static var apiClient: APIClient {
        guard let url = string("APIBaseURL").flatMap(URL.init(string:)) else {
            fatalError("API_BASE_URL is missing or invalid. See Config/App.xcconfig.")
        }
        guard clerkPublishableKey != nil else { return APIClient(baseURL: url) }
        return APIClient(baseURL: url, token: { @MainActor in try await Clerk.shared.auth.getToken() })
    }

    private static func string(_ key: String) -> String? {
        let value = Bundle.main.object(forInfoDictionaryKey: key) as? String
        return value?.isEmpty == false ? value : nil
    }
}
