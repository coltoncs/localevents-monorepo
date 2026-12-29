import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

extension Error {
    public var userMessage: String {
        switch self as any Error {
        case let error as URLError where error.code == .notConnectedToInternet:
            "You're offline. Check your connection and try again."
        case is URLError:
            "We couldn't reach 919events. Try again in a moment."
        case APIError.status(401, _):
            "Your session has expired. Sign out, then sign in again."
        case APIError.status(403, _):
            "Your account isn't allowed to do that."
        case APIError.status(429, _):
            "That's a lot at once. Try again in an hour."
        default:
            "Something went wrong. Try again in a moment."
        }
    }
}
