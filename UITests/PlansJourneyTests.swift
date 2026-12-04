import XCTest

final class PlansJourneyTests: XCTestCase {
    @MainActor func testEmptyMessagesKeepsPlanAvatarCompactAndAligned() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-messaging", "--ui-test-plans", "--ui-test-women",
            "--ui-test-profile-images", "--ui-test-empty-chat", "--ui-test-empty-plans"]
        app.launch()
        app.tabBars.buttons["Messages"].tap()
        let edit = app.buttons["plans.edit"]
        let empty = app.staticTexts["messages.empty"]
        XCTAssertTrue(edit.waitForExistence(timeout: 10))
        XCTAssertTrue(empty.waitForExistence(timeout: 10))
        XCTAssertEqual(empty.label, "No messages yet.")
        XCTAssertFalse(app.staticTexts["Plans"].exists)
        XCTAssertFalse(app.staticTexts["Start with hello."].exists)
        XCTAssertFalse(app.staticTexts["Open a mutual connection in Connections to start a conversation."].exists)
        let content = app.scrollViews["messages.content"]
        XCTAssertTrue(content.waitForExistence(timeout: 5))
        // Scroll-view bounds extend under the navigation bar; measure visible headroom.
        let navigationBottom = app.navigationBars.firstMatch.frame.maxY
        XCTAssertLessThan(edit.frame.maxY - navigationBottom, 180)
        XCTAssertEqual(empty.frame.minX - content.frame.minX, 28, accuracy: 1)
        attach(app, name: "Compact Plans and empty messages")
    }

    @MainActor func testWomenPlansCanBeSharedRemovedAndOpenChat() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-messaging", "--ui-test-plans", "--ui-test-women", "--ui-test-profile-images"]
        app.launch()
        app.tabBars.buttons["Messages"].tap()
        let edit = app.buttons["plans.edit"]
        XCTAssertTrue(edit.waitForExistence(timeout: 10))
        XCTAssertEqual(edit.label, "Add a plan")
        let alex = app.buttons["plans.peer.00000000-0000-0000-0000-000000000042"]
        XCTAssertTrue(alex.label.contains("Golf tourney this Sat"))
        XCTAssertFalse(app.buttons["plans.peer.00000000-0000-0000-0000-000000000088"].exists)
        attach(app, name: "Rose and Linen Plans")
        edit.tap()
        let body = app.textFields["plans.body"]
        XCTAssertTrue(body.waitForExistence(timeout: 5))
        body.tap()
        body.typeText("Drinks at the Beverly")
        app.buttons["plans.save"].tap()
        XCTAssertTrue(edit.waitForExistence(timeout: 5))
        XCTAssertTrue(edit.label.contains("Drinks at the Beverly"))
        attach(app, name: "Shared plan")
        edit.tap()
        app.buttons["Remove plan"].tap()
        XCTAssertTrue(edit.waitForExistence(timeout: 5))
        XCTAssertEqual(edit.label, "Add a plan")
        alex.tap()
        XCTAssertTrue(app.staticTexts["Golf tourney this Sat"].waitForExistence(timeout: 5))
        app.buttons["plans.message"].tap()
        XCTAssertTrue(app.buttons["chat.viewProfile"].waitForExistence(timeout: 10))
    }

    @MainActor func testPlansScrollHorizontallyInDefaultTheme() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-messaging", "--ui-test-plans", "--ui-test-profile-images"]
        app.launch()
        app.tabBars.buttons["Messages"].tap()
        XCTAssertTrue(app.buttons["plans.edit"].waitForExistence(timeout: 10))
        attach(app, name: "Forest and Sage Plans")
        let row = app.scrollViews["plans.collection"]
        let sam = app.buttons["plans.peer.00000000-0000-0000-0000-000000000051"]
        for _ in 0..<3 {
            // Offscreen, prefetched avatars can have no accessibility hit point.
            if sam.exists && row.frame.contains(sam.frame) { break }
            row.swipeLeft()
        }
        XCTAssertTrue(sam.exists && sam.isHittable)
        XCTAssertTrue(sam.label.contains("Wallen concert tonight"))
    }

    @MainActor func testRestoredFemaleBrandingHasNoProfileThemeOrGenderControl() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-messaging", "--ui-test-women"]
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["brand.women"].waitForExistence(timeout: 10))
        ProfileEditorNavigation.open(.aboutMe, in: app)
        XCTAssertFalse(app.buttons["profile.gender"].exists)
        XCTAssertFalse(app.staticTexts["Use default"].exists)
        attach(app, name: "Female account profile without branding controls")
    }

    @MainActor func testEligibilityGatesSlidesAndAppliesSavedFemaleBranding() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-messaging", "--ui-test-eligibility", "--ui-test-new-profile"]
        app.launch()
        let next = app.buttons["signup.eligibility.continue"]
        XCTAssertTrue(next.waitForExistence(timeout: 10))
        XCTAssertFalse(next.isEnabled)
        attach(app, name: "Initial eligibility questions")
        XCTAssertFalse(app.descendants(matching: .any)["brand.women"].exists)
        app.segmentedControls["signup.age"].buttons["No"].tap()
        XCTAssertTrue(app.staticTexts["You must be 18 or older to join."].exists)
        app.segmentedControls["signup.age"].buttons["Yes"].tap()
        app.segmentedControls["signup.gender"].buttons["Female"].tap()
        // Selecting an answer alone does not alter the theme before it is saved.
        XCTAssertFalse(app.descendants(matching: .any)["brand.women"].exists)
        app.buttons["signup.city"].tap()
        app.buttons["Somewhere else"].tap()
        XCTAssertFalse(next.isEnabled)
        app.buttons["signup.city"].tap()
        app.buttons["Scottsdale, Arizona"].tap()
        for _ in 0..<3 {
            if next.isHittable { break }
            app.swipeUp()
        }
        XCTAssertTrue(next.isEnabled)
        next.tap()
        XCTAssertTrue(app.descendants(matching: .any)["brand.women"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Friends. Simply."].waitForExistence(timeout: 5))
        XCTAssertFalse(app.segmentedControls["signup.gender"].exists)
        attach(app, name: "Rose and Linen introduction after saved signup answers")
    }

    @MainActor private func attach(_ app: XCUIApplication, name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name; attachment.lifetime = .keepAlways
        add(attachment)
    }
}
