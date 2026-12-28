import EventsCore
import Foundation
import Testing
import UIKit
@testable import Events919

@MainActor
struct AppModelTests {
    private func api(status: Int = 200, _ body: String) -> APIClient {
        APIClient(baseURL: URL(string: "https://api.test")!, transport: { request in
            let response = HTTPURLResponse(
                url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!
            return (Data(body.utf8), response)
        })
    }

    @Test func brandFontsAreBundled() {
        for font in BrandFont.allCases {
            #expect(UIFont(name: font.rawValue, size: 12) != nil, "\(font.rawValue)")
        }
    }

    @Test func signingInAndOut() async {
        let app = AppModel(api: api(#"{"ID": "u1", "Username": "fan"}"#))
        await app.syncAccount(userID: "clerk1")
        guard case .signedIn(let user) = app.account else {
            Issue.record("Expected a signed-in account, got \(app.account)")
            return
        }
        #expect(user.username == "fan")

        await app.syncAccount(userID: nil)
        #expect(app.account == .signedOut)
    }

    @Test func rejectedSession() async {
        let app = AppModel(api: api(status: 401, #"{"error": "unauthorized"}"#))
        await app.syncAccount(userID: "clerk1")
        #expect(app.account == .failed("Your session has expired. Sign out, then sign in again."))
    }

    /// Answers by method and path. Anything else is a 404.
    private func api(_ responses: [String: String]) -> APIClient {
        APIClient(baseURL: URL(string: "https://api.test")!, transport: { request in
            let body = responses["\(request.httpMethod!) \(request.url!.path())"]
            let response = HTTPURLResponse(
                url: request.url!, statusCode: body == nil ? 404 : 200, httpVersion: nil, headerFields: nil)!
            return (Data((body ?? "").utf8), response)
        })
    }

    private func event() throws -> Event {
        try JSON.decoder.decode(Event.self, from: Data(#"""
            {"ID": "e1", "Title": "Show", "StartTime": "2099-01-01T00:00:00Z", "Latitude": 35, "Longitude": -78,
             "IsFree": false, "IsFeatured": false}
            """#.utf8))
    }

    @Test func savesTheEventThatStartedSignIn() async throws {
        let app = AppModel(api: api([
            "GET /api/me": #"{"ID": "u1"}"#, "GET /api/me/saved": "[]", "POST /api/me/saved/e1": "{}",
        ]))
        app.eventToSave = try event()
        await app.syncAccount(userID: "clerk1")
        #expect(app.saved.contains("e1") && app.eventToSave == nil && app.saveProblem == nil)
    }

    @Test func deletingTheAccount() async throws {
        let app = AppModel(api: api([
            "GET /api/me": #"{"ID": "u1"}"#, "GET /api/me/saved": "[]", "DELETE /api/me": "",
        ]))
        await app.syncAccount(userID: "clerk1")
        #expect(app.isSignedIn)
        try await app.deleteAccount()
        #expect(!app.isSignedIn && app.account == .signedOut && app.saved.phase == .signedOut)
    }

    @Test func failedDeletionKeepsTheAccount() async {
        let app = AppModel(api: api(["GET /api/me": #"{"ID": "u1"}"#, "GET /api/me/saved": "[]"]))
        await app.syncAccount(userID: "clerk1")
        await #expect(throws: APIError.self) { try await app.deleteAccount() }
        #expect(app.isSignedIn && app.user != nil)
    }

    @Test func versionCheck() async {
        let old = AppModel(api: api(#"{"ios": {"min_version": "999.0.0"}}"#))
        await old.checkVersion()
        #expect(old.needsUpdate)

        let unreachable = AppModel(api: api(status: 500, ""))
        await unreachable.checkVersion()
        #expect(!unreachable.needsUpdate)
    }
}
