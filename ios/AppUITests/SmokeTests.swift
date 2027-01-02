import XCTest

/// Runs against the server's contract files instead of the live API.
@MainActor
final class SmokeTests: XCTestCase {
    private func launch(signedInAs user: String? = nil, saved: String = "saved_empty", map: String = "events_map", textSize: String? = nil) throws -> XCUIApplication {
        continueAfterFailure = false
        var root = URL(filePath: #filePath)
        for _ in 0..<3 { root.deleteLastPathComponent() }
        func body(_ name: String) throws -> String {
            try String(contentsOf: root.appending(path: "contracts/api/\(name).json"), encoding: .utf8)
        }
        let event = "/api/events/00000000-0000-4000-8000-000000000004"
        var responses = [
            "/api/app-config": try body("app_config"),
            "/api/events": try body("events"),
            "/api/events/map": try body(map),
            "/api/events/featured": try body("events_featured"),
            event: try body("event_full"),
            "/api/events/series/00000000-0000-4000-8000-000000000003": try body("event_series"),
            "/api/venues/00000000-0000-4000-8000-000000000002": try body("venue"),
            "/api/venues": try body("venues"),
            "/api/suggestions": try body("suggestion_event"),
            "\(event)/save-count": #"{"count": 3}"#,
        ]
        let app = XCUIApplication()
        if let user {
            responses["/api/me"] = try body(user)
            responses["/api/me/saved"] = try body(saved)
            responses["/api/me/saved/00000000-0000-4000-8000-000000000004"] = try body("save")
            responses["/api/me/notifications"] = try body("notifications_default")
            responses["/api/me/events"] = try body("my_events")
            responses["/api/me/suggestions"] = try body("my_suggestions")
            responses["/api/events/series"] = try body("event_series")
            responses["/api/author-applications"] = try body("application")
            for id in 6...7 {
                for review in ["approve", "reject"] {
                    responses["/api/suggestions/00000000-0000-4000-8000-00000000000\(id)/\(review)"] = "{}"
                }
            }
            app.launchEnvironment["STUB_USER"] = "user_contract"
        }
        app.launchEnvironment["STUB_API"] = String(decoding: try JSONEncoder().encode(responses), as: UTF8.self)
        if let textSize { app.launchArguments += ["-UIPreferredContentSizeCategoryName", textSize] }
        app.launch()
        return app
    }

    private func keepScreenshot(of app: XCUIApplication, _ name: String) {
        // An app's own screenshot is cut off when an iPad is on its side.
        let screenshot = XCTAttachment(screenshot: isPad ? XCUIScreen.main.screenshot() : app.screenshot())
        screenshot.name = name
        screenshot.lifetime = .keepAlways
        add(screenshot)
    }

    /// iPhone Duo puts the tabs and the buttons in bars at the side, where they
    /// aren't part of a tab bar or navigation bar.
    private var hasBarsAtTheSide: Bool {
        #if compiler(>=6.4)  // Older versions of Xcode can't fold a device.
        return XCUIDevice.shared.hinge != nil
        #else
        return false
        #endif
    }

    private var isPad: Bool { UIDevice.current.userInterfaceIdiom == .pad }

    private func tab(_ app: XCUIApplication, _ name: String) -> XCUIElement {
        if isPad {
            // The tabs are in the middle of the top edge, but not a tab bar.
            let matches = app.buttons.matching(NSPredicate(format: "label == %@", name))
            _ = matches.firstMatch.waitForExistence(timeout: 15)
            let middle = app.windows.firstMatch.frame.midX
            return matches.allElementsBoundByIndex.first {
                $0.frame.midY < 70 && abs($0.frame.midX - middle) < 180
            } ?? matches.firstMatch
        }
        guard hasBarsAtTheSide else { return app.tabBars.buttons[name] }
        // The tabs come after everything else, such as an event's "Saved" button.
        _ = app.buttons[name].firstMatch.waitForExistence(timeout: 15)
        let matches = app.buttons.matching(NSPredicate(format: "label == %@", name))
        return matches.element(boundBy: max(matches.count - 1, 0))
    }

    private func barButton(_ app: XCUIApplication, _ name: String, in bar: String? = nil) -> XCUIElement {
        if hasBarsAtTheSide { return app.buttons[name].firstMatch }
        return bar.map { app.navigationBars[$0].buttons[name] } ?? app.navigationBars.buttons[name]
    }

    /// On iPad a form moves up when the keyboard appears, which can take
    /// seconds, and a tap meanwhile would miss.
    private func waitForKeyboard(_ app: XCUIApplication) {
        if isPad, app.keyboards.firstMatch.waitForExistence(timeout: 5) { sleep(2) }
    }

    /// The one for places. Discover's own can stay on screen behind the form.
    private func placeSearch(_ app: XCUIApplication) -> XCUIElement {
        app.searchFields.matching(
            NSPredicate(format: "placeholderValue != 'Search events and venues'")).firstMatch
    }

    /// Apple's own checks: labels, contrast, tap sizes and text that's cut off.
    func testAccessibility() throws {
        let app = try launch(signedInAs: "me_updated", saved: "saved")
        continueAfterFailure = true
        for name in ["Discover", "Saved", "Profile"] {
            let tab = self.tab(app, name)
            XCTAssertTrue(tab.waitForExistence(timeout: 15), name)
            tab.tap()
            XCTAssertTrue(app.navigationBars.firstMatch.waitForExistence(timeout: 10))
            try audit(app, name)
        }
        tab(app, "Discover").tap()
        let card = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Full Event'")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 10))
        card.tap()
        XCTAssertTrue(app.buttons["Add to calendar"].waitForExistence(timeout: 10))
        try audit(app, "Event")
    }

    private func audit(_ app: XCUIApplication, _ screen: String) throws {
        let tabBar = hasBarsAtTheSide || isPad ? tab(app, "Discover").frame : app.tabBars.firstMatch.frame
        // It reports text that does resize, and different text each run.
        // testLargestText measures it instead.
        try app.performAccessibilityAudit(for: .all.subtracting(.dynamicType)) { issue in
            let element = issue.element
            // Scrolled content shows faintly through the tab bar, which also
            // shades what's just above it. The audit names no element for some
            // of that text. ThemeTests checks the real colors.
            let isBehindTabBar = element.map {
                if self.isPad { return $0.frame.minY < tabBar.maxY + 40 }
                return self.hasBarsAtTheSide ? $0.frame.maxX > tabBar.minX - 40 : $0.frame.maxY > tabBar.minY - 40
            } ?? true
            // Apple's own gray for section headers, which is just under the limit.
            let isSystemGray = issue.compactDescription == "Contrast nearly passed"
            if issue.auditType == .contrast, isBehindTabBar || isSystemGray { return true }
            // On iOS 26 the audit misjudges pills, black on white included.
            // ThemeTests checks their real colors.
            if issue.auditType == .contrast, element?.identifier == "pill" { return true }
            // The system draws the search field.
            if issue.auditType == .textClipped, element?.elementType == .searchField { return true }
            self.keepScreenshot(of: app, "Audit failed: \(screen)")
            XCTFail("\(screen): \(issue.compactDescription) \(issue.element?.debugDescription.prefix(200) ?? "")")
            return true  // Already reported, with the screen's name.
        }
    }

    func testLargestText() throws {
        let largest = "UICTContentSizeCategoryAccessibilityXXXL"
        let app = try launch(textSize: largest)
        let card = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Full Event'")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 15))
        keepScreenshot(of: app, "Largest text: Discover")
        card.tap()
        XCTAssertTrue(app.buttons["Add to calendar"].waitForExistence(timeout: 10))
        // 36 points tall at the usual size.
        XCTAssertGreaterThan(app.staticTexts["Full Event"].firstMatch.frame.height, 50)
        keepScreenshot(of: app, "Largest text: Event")
        tab(app, "Map").tap()
        XCTAssertTrue(app.buttons["List 2 events"].waitForExistence(timeout: 15))
        keepScreenshot(of: app, "Largest text: Map")
        XCTAssertFalse(app.buttons["About this map"].frame.intersects(app.buttons["List 2 events"].frame))

        // The rows need an account.
        let signedIn = try launch(signedInAs: "me_updated", textSize: largest)
        tab(signedIn, "Profile").tap()
        XCTAssertTrue(signedIn.staticTexts["Username"].waitForExistence(timeout: 10))
        // 22 points tall at the usual size.
        XCTAssertGreaterThan(signedIn.staticTexts["Username"].frame.height, 40)
        keepScreenshot(of: signedIn, "Largest text: Profile")
        signedIn.swipeUp()
        keepScreenshot(of: signedIn, "Largest text: Profile, lower")
    }

    func testTabsOpen() throws {
        let app = try launch()
        for name in ["Map", "Saved", "Profile", "Discover"] {
            let tab = self.tab(app, name)
            XCTAssertTrue(tab.waitForExistence(timeout: 15), name)
            tab.tap()
            XCTAssertTrue(tab.isSelected, name)
            keepScreenshot(of: app, name)
        }
    }

    #if compiler(>=6.4)  // Older versions of Xcode can't fold a device.
    func testFolding() throws {
        guard let hinge = XCUIDevice.shared.hinge else { throw XCTSkip("Not a folding iPhone") }
        defer { hinge.angle = 0 }
        for (angle, name) in [(0, "Closed"), (CGFloat.pi, "Open")] {
            hinge.angle = angle
            let app = try launch(signedInAs: "me_updated", saved: "saved")
            continueAfterFailure = true
            let card = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Full Event'")).firstMatch
            XCTAssertTrue(card.waitForExistence(timeout: 15))
            keepScreenshot(of: app, "\(name) Discover")
            for tab in ["Map", "Saved", "Profile"] {
                self.tab(app, tab).tap()
                if tab == "Map" { XCTAssertTrue(app.buttons["List 2 events"].waitForExistence(timeout: 15)) }
                sleep(1)
                keepScreenshot(of: app, "\(name) \(tab)")
                if tab == "Map" {
                    XCTAssertFalse(app.buttons["Search this area"].exists, name)
                    if name == "Open" {
                        // Centered on the screen, not on the space beside the bars.
                        let middle = app.windows.firstMatch.frame.midX
                        let day = app.buttons["Previous day"].frame.union(app.buttons["Next day"].frame)
                        XCTAssertEqual(day.midX, middle, accuracy: 1)
                        XCTAssertEqual(app.buttons["List 2 events"].frame.midX, middle, accuracy: 1)
                    }
                    app.buttons["List 2 events"].tap()
                    sleep(1)
                    keepScreenshot(of: app, "\(name) Map list")
                    app.buttons["Close"].firstMatch.tap()
                    app.buttons["Filters"].firstMatch.tap()
                    sleep(1)
                    keepScreenshot(of: app, "\(name) Filters")
                    app.buttons["Cancel"].firstMatch.tap()
                }
            }
            tab(app, "Discover").tap()
            card.tap()
            XCTAssertTrue(app.buttons["Add to calendar"].waitForExistence(timeout: 10))
            keepScreenshot(of: app, "\(name) Event")
            // Folding keeps the event on screen.
            hinge.angle = angle == 0 ? .pi : 0
            sleep(2)
            XCTAssertTrue(app.buttons["Add to calendar"].waitForExistence(timeout: 10))
            keepScreenshot(of: app, "\(name) Event, then folded")
        }
    }
    #endif

    func testIPad() throws {
        guard UIDevice.current.userInterfaceIdiom == .pad else { throw XCTSkip("Not an iPad") }
        defer { XCUIDevice.shared.orientation = .portrait }
        for (orientation, name) in [(UIDeviceOrientation.landscapeLeft, "Landscape"), (.portrait, "Portrait")] {
            XCUIDevice.shared.orientation = orientation
            let app = try launch(signedInAs: "me_updated", saved: "saved")
            let card = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Full Event'")).firstMatch
            XCTAssertTrue(card.waitForExistence(timeout: 15))
            let screen = app.windows.firstMatch.frame
            XCTAssertEqual(screen.width > screen.height, name == "Landscape")
            keepScreenshot(of: app, "iPad \(name) Discover")
            tab(app, "Map").tap()
            XCTAssertTrue(app.buttons["List 2 events"].waitForExistence(timeout: 15))
            XCTAssertFalse(app.buttons["Search this area"].exists)
            XCTAssertEqual(app.buttons["List 2 events"].frame.midX, screen.midX, accuracy: 1)
            keepScreenshot(of: app, "iPad \(name) Map")
            tab(app, "Profile").tap()
            let username = app.staticTexts["Username"]
            XCTAssertTrue(username.waitForExistence(timeout: 10))
            keepScreenshot(of: app, "iPad \(name) Profile")
            tab(app, "Discover").tap()
            card.tap()
            XCTAssertTrue(app.buttons["Add to calendar"].waitForExistence(timeout: 10))
            sleep(1)
            keepScreenshot(of: app, "iPad \(name) Event")
            // A readable column in the middle.
            let tickets = app.descendants(matching: .any).matching(
                NSPredicate(format: "label == 'Get tickets'")).firstMatch.frame
            XCTAssertLessThanOrEqual(tickets.width, 701)
            XCTAssertEqual(tickets.midX, screen.midX, accuracy: 1)
            app.buttons["Contract Hall"].firstMatch.tap()
            XCTAssertTrue(app.staticTexts["Upcoming events"].waitForExistence(timeout: 10))
            keepScreenshot(of: app, "iPad \(name) Venue")
        }
    }

    func testFindAnEventAndItsVenue() throws {
        let app = try launch()
        let card = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Full Event'")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 15))
        XCTAssertTrue(card.label.contains("Featured"))
        card.tap()

        XCTAssertTrue(app.links["Get tickets"].waitForExistence(timeout: 10)
            || app.buttons["Get tickets"].exists)
        XCTAssertTrue(app.buttons["Add to calendar"].exists)
        XCTAssertTrue(app.staticTexts["Featured"].exists)
        XCTAssertTrue(app.staticTexts["Saved by 3 people"].waitForExistence(timeout: 10))
        keepScreenshot(of: app, "Event")

        app.buttons["Contract Hall"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Upcoming events"].waitForExistence(timeout: 10))
        keepScreenshot(of: app, "Venue")
    }

    func testShareAnEvent() throws {
        let app = try launch()
        let card = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Full Event'")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 15))
        card.tap()
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Share'")).firstMatch.tap()
        let title = app.descendants(matching: .any).matching(
            NSPredicate(format: "label CONTAINS 'Full Event'")).firstMatch
        XCTAssertTrue(app.otherElements["ActivityListView"].waitForExistence(timeout: 15))
        XCTAssertTrue(title.exists)
        keepScreenshot(of: app, "Share")
    }

    func testLinks() throws {
        let app = try launch()
        XCTAssertTrue(tab(app, "Map").waitForExistence(timeout: 15))
        tab(app, "Map").tap()
        app.buttons["List 2 events"].tap()
        // Opens over the sheet that's showing.
        app.open(URL(string: "https://919events.com/events/00000000-0000-4000-8000-000000000004")!)
        XCTAssertTrue(app.buttons["Add to calendar"].waitForExistence(timeout: 15))
        XCTAssertTrue(tab(app, "Discover").isSelected)
        keepScreenshot(of: app, "Event from a link")

        app.open(URL(string: "https://919events.com/venues/00000000-0000-4000-8000-000000000002")!)
        XCTAssertTrue(app.staticTexts["Contract Hall"].firstMatch.waitForExistence(timeout: 15))
        XCTAssertTrue(app.staticTexts["Upcoming events"].waitForExistence(timeout: 10))
    }

    func testSuggestAnEvent() throws {
        let app = try launch()
        let suggest = barButton(app, "Suggest an event")
        XCTAssertTrue(suggest.waitForExistence(timeout: 15))
        suggest.tap()
        let send = barButton(app, "Send")
        XCTAssertTrue(send.waitForExistence(timeout: 10))
        XCTAssertFalse(send.isEnabled)
        let title = app.descendants(matching: .any).matching(
            NSPredicate(format: "placeholderValue == 'Name of the event'")).firstMatch
        title.tap()
        title.typeText("New Show")
        waitForKeyboard(app)
        app.buttons["Find the place"].firstMatch.tap()
        let search = placeSearch(app)
        XCTAssertTrue(search.waitForExistence(timeout: 10))
        search.tap()
        search.typeText("contract")
        waitForKeyboard(app)
        let hall = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Contract Hall'")).firstMatch
        XCTAssertTrue(hall.waitForExistence(timeout: 10))
        keepScreenshot(of: app, "Find the place")
        hall.tap()
        XCTAssertTrue(send.waitForExistence(timeout: 10))
        keepScreenshot(of: app, "Suggest an event")
        XCTAssertTrue(send.isEnabled)
        send.tap()
        XCTAssertTrue(app.staticTexts["Thanks for the suggestion"].waitForExistence(timeout: 10))
        app.buttons["Done"].tap()
        XCTAssertTrue(suggest.waitForExistence(timeout: 10))
    }

    private func fillIn(_ app: XCUIApplication, _ placeholder: String, _ text: String) {
        let field = app.descendants(matching: .any).matching(
            NSPredicate(format: "placeholderValue == %@", placeholder)).firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10), placeholder)
        field.tap()
        field.typeText(text)
    }

    func testApplyToPostEvents() throws {
        let app = try launch(signedInAs: "me_updated")
        tab(app, "Profile").tap()
        let apply = app.buttons["Apply to post events"]
        XCTAssertTrue(apply.waitForExistence(timeout: 10))
        apply.tap()
        let send = barButton(app, "Send")
        XCTAssertTrue(send.waitForExistence(timeout: 10))
        // The account's address is already filled in.
        XCTAssertFalse(send.isEnabled)
        fillIn(app, "Full name", "Pat Lee")
        fillIn(app, "Your experience with local events", "I book shows")
        keepScreenshot(of: app, "Apply to post events")
        XCTAssertTrue(send.isEnabled)
        send.tap()
        XCTAssertTrue(app.staticTexts["We're reviewing your application"].waitForExistence(timeout: 10))
    }

    func testPostAnEvent() throws {
        let app = try launch(signedInAs: "me_author")
        let post = barButton(app, "Post an event")
        XCTAssertTrue(post.waitForExistence(timeout: 15))
        post.tap()
        fillIn(app, "Name of the event", "New Show")
        XCTAssertTrue(app.buttons["Choose a photo"].exists)
        waitForKeyboard(app)
        app.buttons["Find the place"].firstMatch.tap()
        let search = placeSearch(app)
        XCTAssertTrue(search.waitForExistence(timeout: 10))
        search.tap()
        search.typeText("contract")
        waitForKeyboard(app)
        let hall = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Contract Hall'")).firstMatch
        XCTAssertTrue(hall.waitForExistence(timeout: 10))
        hall.tap()
        let send = barButton(app, "Post")
        XCTAssertTrue(send.waitForExistence(timeout: 10))
        // The place picker is still sliding away until then.
        XCTAssertTrue(app.searchFields["Name or address"].waitForNonExistence(timeout: 10))
        // Mid-screen, clear of the title bar and the keyboard, which only
        // some versions of iOS bring back here.
        let anotherDate = app.buttons["Add another date"]
        let middle = app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: isPad ? 0.25 : 0.1, dy: 0.5))
        for _ in 0..<4 {
            let y = anotherDate.exists ? anotherDate.frame.midY : 600
            if (180...480).contains(y) { break }
            middle.press(
                forDuration: 0.05, thenDragTo: middle.withOffset(CGVector(dx: 0, dy: min(max(330 - y, -200), 200))),
                withVelocity: .slow, thenHoldForDuration: 0.5)
        }
        anotherDate.tap()
        let addedDate = app.descendants(matching: .any).matching(
            NSPredicate(format: "label BEGINSWITH 'Also on'")).firstMatch
        XCTAssertTrue(addedDate.waitForExistence(timeout: 10))
        keepScreenshot(of: app, "Post an event")
        XCTAssertTrue(send.isEnabled)
        send.tap()
        XCTAssertTrue(app.staticTexts["Your event is posted"].waitForExistence(timeout: 10))
    }

    func testMyEvents() throws {
        let app = try launch(signedInAs: "me_author")
        tab(app, "Profile").tap()
        let mine = app.buttons["My events"]
        XCTAssertTrue(mine.waitForExistence(timeout: 10))
        mine.tap()
        XCTAssertTrue(app.staticTexts["Suggested changes"].waitForExistence(timeout: 10))
        keepScreenshot(of: app, "My events")
        app.buttons["Approve"].firstMatch.tap()
        XCTAssertFalse(app.alerts.firstMatch.waitForExistence(timeout: 2))

        app.open(URL(string: "https://919events.com/events/00000000-0000-4000-8000-000000000004")!)
        let manage = app.buttons["Manage event"]
        XCTAssertTrue(manage.waitForExistence(timeout: 15))
        XCTAssertFalse(app.buttons["Suggest a change"].exists)
        keepScreenshot(of: app, "My event")
        manage.tap()
        app.buttons["Delete"].tap()
        XCTAssertTrue(app.buttons["Delete event"].waitForExistence(timeout: 10))
        keepScreenshot(of: app, "Delete an event")
        app.buttons["Cancel"].firstMatch.exists
            ? app.buttons["Cancel"].firstMatch.tap()
            : app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)).tap()

        XCTAssertTrue(manage.waitForExistence(timeout: 10))
        manage.tap()
        app.buttons["Edit"].tap()
        XCTAssertTrue(app.navigationBars["Edit event"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.switches["Change every date"].exists)
        XCTAssertFalse(barButton(app, "Save", in: "Edit event").isEnabled)
        let title = app.descendants(matching: .any).matching(NSPredicate(format: "value == 'Full Event'")).firstMatch
        title.tap()
        title.typeText(" Two")
        keepScreenshot(of: app, "Edit an event")
        barButton(app, "Save", in: "Edit event").tap()
        XCTAssertTrue(app.navigationBars["Edit event"].waitForNonExistence(timeout: 10))
    }

    func testMap() throws {
        let app = try launch()
        tab(app, "Map").tap()
        let list = app.buttons["List 2 events"]
        XCTAssertTrue(list.waitForExistence(timeout: 15))
        XCTAssertTrue(app.buttons["Today"].isSelected)
        XCTAssertFalse(app.buttons["Search this area"].exists)
        keepScreenshot(of: app, "Map with pins")

        // Mapbox's terms require its logo and this button to be visible.
        let about = app.buttons["About this map"]
        XCTAssertTrue(about.isHittable)
        XCTAssertFalse(about.frame.intersects(list.frame))
        let location = app.buttons["Show my location"]
        XCTAssertFalse(about.frame.intersects(location.frame))
        if !hasBarsAtTheSide { XCTAssertEqual(list.frame.midX, app.windows.firstMatch.frame.midX, accuracy: 1) }
        // In line with the other controls.
        XCTAssertEqual(about.frame.midY, location.frame.midY, accuracy: 6)

        // The day before today is over.
        let previousDay = app.buttons["Previous day"], nextDay = app.buttons["Next day"]
        XCTAssertFalse(previousDay.isEnabled)
        nextDay.tap()
        XCTAssertTrue(app.buttons["Tomorrow"].isSelected)
        nextDay.tap()
        XCTAssertFalse(app.buttons["Tomorrow"].isSelected)
        XCTAssertTrue(list.waitForExistence(timeout: 10))
        keepScreenshot(of: app, "Two days ahead")
        previousDay.tap()
        previousDay.tap()
        XCTAssertTrue(app.buttons["Today"].isSelected)
        XCTAssertFalse(previousDay.isEnabled)
        app.buttons["Any time"].tap()
        XCTAssertTrue(nextDay.waitForNonExistence(timeout: 10))
        app.buttons["Today"].tap()
        XCTAssertTrue(list.waitForExistence(timeout: 10))

        let screen = app.windows.firstMatch
        screen.swipeLeft()
        let search = app.buttons["Search this area"]
        XCTAssertTrue(search.waitForExistence(timeout: 10))
        app.buttons["Recenter map"].tap()
        XCTAssertTrue(search.waitForNonExistence(timeout: 10))

        // Pins aren't elements, so this is where the first event's is drawn.
        // The circle, and so the distance, grows with the screen: see MapViewport.
        let scale = max(366, min(screen.frame.width, screen.frame.height) * 0.82) / 366
        screen.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .withOffset(CGVector(dx: -20 * scale, dy: -57 * scale)).tap()
        XCTAssertTrue(app.buttons["Add to calendar"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["Full Event"].firstMatch.exists)
        keepScreenshot(of: app, "Tapped pin")
        app.buttons["Close"].firstMatch.tap()

        XCTAssertTrue(list.waitForExistence(timeout: 10))
        list.tap()
        let card = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Full Event'")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 10))
        card.tap()
        XCTAssertTrue(app.buttons["Add to calendar"].waitForExistence(timeout: 10))
        keepScreenshot(of: app, "Event from the map")
    }

    func testEmptyMapSearches() throws {
        let app = try launch(map: "events_empty")
        tab(app, "Map").tap()
        let empty = app.staticTexts["No events here"]
        let search = app.buttons["Search this area"]
        let raleigh = app.buttons["Go to Raleigh"]
        let screen = app.windows.firstMatch
        XCTAssertTrue(empty.waitForExistence(timeout: 15))
        XCTAssertFalse(raleigh.exists)

        // Nearby, it's only offered.
        screen.coordinate(withNormalizedOffset: CGVector(dx: 0.75, dy: 0.5))
            .press(forDuration: 0.1, thenDragTo: screen.coordinate(withNormalizedOffset: CGVector(dx: 0.35, dy: 0.5)),
                   withVelocity: .slow, thenHoldForDuration: 0.5)
        XCTAssertTrue(search.waitForExistence(timeout: 10))
        search.tap()
        XCTAssertTrue(raleigh.waitForExistence(timeout: 10))
        keepScreenshot(of: app, "Empty search nearby")
        XCTAssertFalse(app.buttons["About this map"].frame.intersects(empty.frame))
        raleigh.tap()
        XCTAssertTrue(raleigh.waitForNonExistence(timeout: 10))
        XCTAssertTrue(search.waitForNonExistence(timeout: 10))

        // Far away, it happens by itself.
        for _ in 0..<4 { screen.swipeLeft(velocity: .fast) }
        sleep(3)  // The map glides on, and a search now would be too close.
        XCTAssertTrue(search.waitForExistence(timeout: 10))
        search.tap()
        XCTAssertTrue(app.staticTexts["No events there. Showing Raleigh instead."].waitForExistence(timeout: 10))
        keepScreenshot(of: app, "Empty search far away")
        XCTAssertTrue(app.buttons["About this map"].isHittable)
        XCTAssertTrue(empty.exists)
        XCTAssertFalse(raleigh.exists)
    }

    func testSaveAnEvent() throws {
        let app = try launch(signedInAs: "me_updated")
        let card = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Full Event'")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 15))
        card.tap()
        let save = barButton(app, "Save")
        XCTAssertTrue(save.waitForExistence(timeout: 10))
        save.tap()
        XCTAssertTrue(barButton(app, "Saved").waitForExistence(timeout: 10))
    }

    func testSavedEvents() throws {
        let app = try launch(signedInAs: "me_updated", saved: "saved")
        tab(app, "Saved").tap()
        let card = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Full Event'")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 15))
        XCTAssertTrue(app.buttons["Saved"].firstMatch.exists)
        keepScreenshot(of: app, "Saved events")
    }

    func testSetup() throws {
        let app = try launch(signedInAs: "me_new")
        let choose = app.buttons["Choose area"]
        XCTAssertTrue(choose.waitForExistence(timeout: 15))
        choose.tap()
        let save = barButton(app, "Save")
        XCTAssertTrue(save.waitForExistence(timeout: 10))
        XCTAssertFalse(save.isEnabled)
        app.buttons["Durham"].firstMatch.tap()
        keepScreenshot(of: app, "Your area")
        save.tap()
        XCTAssertTrue(app.navigationBars["Weekly digest"].waitForExistence(timeout: 10))
        keepScreenshot(of: app, "Weekly digest")
        app.buttons["Skip"].tap()
        XCTAssertTrue(tab(app, "Profile").waitForExistence(timeout: 10))
        tab(app, "Profile").tap()
        let reminders = app.descendants(matching: .any).matching(
            NSPredicate(format: "label BEGINSWITH 'Remind me'")).firstMatch
        XCTAssertTrue(reminders.waitForExistence(timeout: 10))
        keepScreenshot(of: app, "Profile signed in")
        // Lists only create the rows near the screen.
        app.swipeUp()
        XCTAssertTrue(app.buttons["Delete account"].waitForExistence(timeout: 10))
    }

    func testSearch() throws {
        let app = try launch()
        let field = app.searchFields.firstMatch
        if hasBarsAtTheSide, tab(app, "Discover").exists, !field.exists {
            app.swipeDown()  // Hidden at first on its short outer screen.
        }
        // A button at first on an upright iPad mini.
        let button = app.buttons["Search"].firstMatch
        if !field.waitForExistence(timeout: 5), button.exists { button.tap() }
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
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Within'")).firstMatch.tap()
        XCTAssertTrue(app.buttons["100 miles"].waitForExistence(timeout: 10))
        keepScreenshot(of: app, "Distances")
        app.buttons["100 miles"].tap()
        app.buttons["Show events"].tap()
        XCTAssertTrue(app.staticTexts["Upcoming events"].waitForExistence(timeout: 10))
    }
}
