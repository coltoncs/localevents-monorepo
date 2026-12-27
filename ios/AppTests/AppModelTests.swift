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
        await app.syncAccount(isSignedIn: true)
        guard case .signedIn(let user) = app.account else {
            Issue.record("Expected a signed-in account, got \(app.account)")
            return
        }
        #expect(user.username == "fan")

        await app.syncAccount(isSignedIn: false)
        #expect(app.account == .signedOut)
    }

    @Test func rejectedSession() async {
        let app = AppModel(api: api(status: 401, #"{"error": "unauthorized"}"#))
        await app.syncAccount(isSignedIn: true)
        #expect(app.account == .failed("Your session has expired. Sign out, then sign in again."))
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
