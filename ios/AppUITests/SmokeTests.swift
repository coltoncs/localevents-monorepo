import XCTest

@MainActor
final class SmokeTests: XCTestCase {
    func testTabsOpen() {
        let app = XCUIApplication()
        app.launch()
        for name in ["Map", "Saved", "Profile", "Discover"] {
            let tab = app.tabBars.buttons[name]
            XCTAssertTrue(tab.waitForExistence(timeout: 15), name)
            tab.tap()
            XCTAssertTrue(tab.isSelected, name)

            let screenshot = XCTAttachment(screenshot: app.screenshot())
            screenshot.name = name
            screenshot.lifetime = .keepAlways
            add(screenshot)
        }
    }
}
