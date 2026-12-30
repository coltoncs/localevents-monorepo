import XCTest

/// Runs against the server's contract files instead of the live API.
@MainActor
final class WatchTests: XCTestCase {
    private func launch(signedIn: Bool = true) throws -> XCUIApplication {
        continueAfterFailure = false
        var root = URL(filePath: #filePath)
        for _ in 0..<4 { root.deleteLastPathComponent() }
        func body(_ name: String) throws -> String {
            try String(contentsOf: root.appending(path: "contracts/api/\(name).json"), encoding: .utf8)
        }
        let id = "00000000-0000-4000-8000-000000000004"
        let responses = [
            "/api/events": try body("events"),
            "/api/events/\(id)": try body("event_full"),
            "/api/me": try body("me_updated"),
            "/api/me/saved": try body("saved"),
            "/api/me/saved/\(id)": try body("save"),
        ]
        let app = XCUIApplication()
        if signedIn { app.launchEnvironment["STUB_USER"] = "user_contract" }
        app.launchEnvironment["STUB_API"] = String(decoding: try JSONEncoder().encode(responses), as: UTF8.self)
        app.launch()
        return app
    }

    private func keepScreenshot(_ name: String) {
        let screenshot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        screenshot.name = name
        screenshot.lifetime = .keepAlways
        add(screenshot)
    }

    private func row(_ app: XCUIApplication, _ title: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", title)).firstMatch
    }

    private func scroll(_ app: XCUIApplication, to element: XCUIElement) {
        for _ in 0..<8 where !(element.exists && element.isHittable) { app.swipeUp(velocity: .slow) }
    }

    func testSavedEvent() throws {
        let app = try launch()
        let saved = row(app, "Full Event")
        XCTAssertTrue(saved.waitForExistence(timeout: 20))
        keepScreenshot("Saved")
        saved.tap()
        XCTAssertTrue(app.staticTexts["Contract Hall"].waitForExistence(timeout: 10))
        keepScreenshot("Event")
        let button = app.buttons["Saved"]
        scroll(app, to: button)
        keepScreenshot("Event buttons")
        XCTAssertTrue(app.buttons["Directions"].exists)
        button.tap()
        XCTAssertTrue(app.buttons["Save"].waitForExistence(timeout: 10))
    }

    func testToday() throws {
        let app = try launch()
        XCTAssertTrue(row(app, "Full Event").waitForExistence(timeout: 20))
        app.swipeLeft()
        XCTAssertTrue(app.staticTexts["Today"].firstMatch.waitForExistence(timeout: 10))
        XCTAssertTrue(row(app, "Minimal Event").waitForExistence(timeout: 10))
        keepScreenshot("Today")
    }

    func testSignedOut() throws {
        let app = try launch(signedIn: false)
        XCTAssertTrue(app.staticTexts["Not signed in"].waitForExistence(timeout: 20))
        keepScreenshot("Signed out")
    }
}
