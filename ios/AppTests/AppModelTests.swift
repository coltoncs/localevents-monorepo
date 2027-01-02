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

    @Test func approvalArrivesWithoutSigningInAgain() async throws {
        actor Role {
            var name = "user"
            func approve() { name = "author" }
        }
        let role = Role()
        let app = AppModel(api: APIClient(baseURL: URL(string: "https://api.test")!, transport: { request in
            let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
            let body = request.url!.path() == "/api/me" ? #"{"ID": "u1", "Role": "\#(await role.name)"}"# : "[]"
            return (Data(body.utf8), response)
        }))
        await app.syncAccount(userID: "clerk1")
        #expect(app.user?.canPostEvents == false)
        await role.approve()
        try await app.refreshUser()
        #expect(app.user?.canPostEvents == true)
    }

    /// Browsers can't show the iPhone's own photo format.
    @Test func photosBecomeSmallerJPEGs() async throws {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let image = UIGraphicsImageRenderer(size: CGSize(width: 3000, height: 1500), format: format).image {
            UIColor.red.setFill()
            $0.fill(CGRect(x: 0, y: 0, width: 3000, height: 1500))
        }
        let png = try #require(image.pngData())
        let jpeg = try #require(await PhotoField.prepare(png))
        #expect(jpeg.prefix(3) == Data([0xFF, 0xD8, 0xFF]))
        #expect(UIImage(data: jpeg)?.size == CGSize(width: 2000, height: 1000))
        #expect(await PhotoField.prepare(Data("text".utf8)) == nil)
    }

    @Test func asksForARatingOncePerVersion() async throws {
        let defaults = try #require(UserDefaults(suiteName: UUID().uuidString))
        func app(saved count: Int) async -> AppModel {
            let events = (0..<count).map {
                #"{"ID": "e\#($0)", "Title": "Show", "StartTime": "2099-06-12T23:30:00Z", "#
                    + #""Latitude": 35.8, "Longitude": -78.6, "IsFree": true, "IsFeatured": false}"#
            }
            let app = AppModel(api: APIClient(baseURL: URL(string: "https://api.test")!, transport: { request in
                let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
                let body = request.url!.path() == "/api/me" ? #"{"ID": "u1"}"# : "[\(events.joined(separator: ","))]"
                return (Data(body.utf8), response)
            }), defaults: defaults)
            await app.syncAccount(userID: "clerk1")
            #expect(app.saved.events.count == count)
            return app
        }
        #expect(await app(saved: 2).shouldAskForRating(version: "1") == false)
        let keen = await app(saved: 3)
        #expect(keen.shouldAskForRating(version: "1"))
        #expect(!keen.shouldAskForRating(version: "1"))
        #expect(keen.shouldAskForRating(version: "2"))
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

    @Test func links() {
        let app = AppModel(api: api([:]))
        app.tab = .map
        app.open(.event(id: "e1"))
        #expect(app.tab == .discover && app.discoverPath == [.linkedEvent(id: "e1")])
        app.open(.venue(id: "v1"))
        #expect(app.discoverPath == [.venue(id: "v1")])
        app.open(.week)
        #expect(app.discoverPath.isEmpty && app.showsWeek && app.linkCount == 3)
    }

    /// Records what the app asks of iOS.
    @MainActor private final class Phone {
        var allows = true
        var scheduled: [[Reminder]] = []
        var isRegistered = false
        /// Sent to the server.
        var requests: [String] = []

        var notifications: Notifications {
            Notifications(
                isAllowed: { self.allows }, requestPermission: { self.allows },
                schedule: { self.scheduled.append($0) },
                registerForPush: { self.isRegistered = true }, unregisterForPush: { self.isRegistered = false })
        }
    }

    private func emptyDefaults() -> UserDefaults {
        let defaults = UserDefaults(suiteName: "AppModelTests")!
        defaults.removePersistentDomain(forName: "AppModelTests")
        return defaults
    }

    @Test func reminders() async throws {
        let phone = Phone()
        let defaults = emptyDefaults()
        let app = AppModel(api: api([
            "GET /api/me": #"{"ID": "u1"}"#, "GET /api/me/saved": "[]", "POST /api/me/saved/e1": "{}",
        ]), notifications: phone.notifications, defaults: defaults)
        await app.syncAccount(userID: "clerk1")
        try await app.saved.save(event())

        phone.allows = false
        #expect(await app.setReminders(.hour) == false)
        #expect(app.reminderLead == nil && phone.scheduled.isEmpty)

        phone.allows = true
        #expect(await app.setReminders(.hour))
        #expect(phone.scheduled.last?.map(\.eventID) == ["e1"])
        #expect(AppModel(api: api([:]), defaults: defaults).reminderLead == .hour)

        #expect(await app.setReminders(nil))
        #expect(phone.scheduled.last?.isEmpty == true)
    }

    /// Before saved events have loaded, an empty list must not cancel anything.
    @Test func remindersWaitForSavedEvents() {
        let phone = Phone()
        let app = AppModel(api: api([:]), notifications: phone.notifications, defaults: emptyDefaults())
        app.updateReminders()
        #expect(phone.scheduled.isEmpty)
    }

    @Test func pushFollowsTheAccount() async {
        let phone = Phone()
        let app = AppModel(api: APIClient(baseURL: URL(string: "https://api.test")!, transport: { @MainActor request in
            phone.requests.append("\(request.httpMethod!) \(request.url!.path())")
            let body = request.url!.path() == "/api/me" ? #"{"ID": "u1"}"# : "[]"
            return (Data(body.utf8), HTTPURLResponse(
                url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!)
        }), notifications: phone.notifications, defaults: emptyDefaults())

        // Nobody to link the phone to yet.
        await app.registerDevice(token: Data([0xAB, 0x01]))
        #expect(phone.requests.isEmpty)

        await app.syncAccount(userID: "clerk1")
        #expect(phone.isRegistered)
        await app.registerDevice(token: Data([0xAB, 0x01]))
        #expect(phone.requests.last == "POST /api/me/devices")

        await app.removeDevice()
        #expect(phone.requests.last == "DELETE /api/me/devices/ab01")
        app.forgetAccount()
        #expect(!phone.isRegistered && phone.scheduled.last?.isEmpty == true)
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
