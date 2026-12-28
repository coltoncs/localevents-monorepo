import XCTest

/// Runs against the server's contract files instead of the live API.
@MainActor
final class SmokeTests: XCTestCase {
    private func launch() throws -> XCUIApplication {
        continueAfterFailure = false
        var root = URL(filePath: #filePath)
        for _ in 0..<3 { root.deleteLastPathComponent() }
        func body(_ name: String) throws -> String {
            try String(contentsOf: root.appending(path: "contracts/api/\(name).json"), encoding: .utf8)
        }
        let event = "/api/events/00000000-0000-4000-8000-000000000004"
        let responses = [
            "/api/app-config": try body("app_config"),
            "/api/events": try body("events"),
            "/api/events/map": try body("events_map"),
            "/api/events/featured": try body("events_featured"),
            event: try body("event_full"),
            "/api/events/series/00000000-0000-4000-8000-000000000003": try body("event_series"),
            "/api/venues/00000000-0000-4000-8000-000000000002": try body("venue"),
        ]
        let app = XCUIApplication()
        app.launchEnvironment["STUB_API"] = String(decoding: try JSONEncoder().encode(responses), as: UTF8.self)
        app.launch()
        return app
    }

    private func keepScreenshot(of app: XCUIApplication, _ name: String) {
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = name
        screenshot.lifetime = .keepAlways
        add(screenshot)
    }

    func testTabsOpen() throws {
        let app = try launch()
        for name in ["Map", "Saved", "Profile", "Discover"] {
            let tab = app.tabBars.buttons[name]
            XCTAssertTrue(tab.waitForExistence(timeout: 15), name)
            tab.tap()
            XCTAssertTrue(tab.isSelected, name)
            keepScreenshot(of: app, name)
        }
    }

    func testFindAnEventAndItsVenue() throws {
        let app = try launch()
        let card = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Full Event'")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 15))
        card.tap()

        XCTAssertTrue(app.links["Get tickets"].waitForExistence(timeout: 10)
            || app.buttons["Get tickets"].exists)
        XCTAssertTrue(app.buttons["Add to calendar"].exists)
        keepScreenshot(of: app, "Event")

        app.buttons["Contract Hall"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Upcoming events"].waitForExistence(timeout: 10))
        keepScreenshot(of: app, "Venue")
    }

    func testMap() throws {
        let app = try launch()
        app.tabBars.buttons["Map"].tap()
        let list = app.buttons["List 2 events"]
        XCTAssertTrue(list.waitForExistence(timeout: 15))
        XCTAssertTrue(app.buttons["Today"].isSelected)
        XCTAssertFalse(app.buttons["Search this area"].exists)
        keepScreenshot(of: app, "Map with pins")

        list.tap()
        let card = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Full Event'")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 10))
        card.tap()
        XCTAssertTrue(app.buttons["Add to calendar"].waitForExistence(timeout: 10))
        keepScreenshot(of: app, "Event from the map")
    }

    func testSearch() throws {
        let app = try launch()
        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 15))
        field.tap()
        field.typeText("full")
        XCTAssertTrue(app.staticTexts["Best matches"].waitForExistence(timeout: 10))
    }

    func testFilters() throws {
        let app = try launch()
        let filters = app.buttons["Filters"]
        XCTAssertTrue(filters.waitForExistence(timeout: 15))
        filters.tap()
        XCTAssertTrue(app.buttons["Show events"].waitForExistence(timeout: 10))
        keepScreenshot(of: app, "Filters")
        app.buttons["Show events"].tap()
        XCTAssertTrue(app.staticTexts["Upcoming events"].waitForExistence(timeout: 10))
    }
}
