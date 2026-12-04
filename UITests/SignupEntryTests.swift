import XCTest

final class SignupEntryTests: XCTestCase {
    @MainActor
    func testWelcomeAndSignupFillStatusAndNavigationBackgrounds() {
        let app = XCUIApplication()
        app.launch()
        let join = app.buttons["Join or sign in"]
        XCTAssertTrue(join.waitForExistence(timeout: 10))
        assertContinuousBackground(app, name: "Welcome full-screen background")
        join.tap()
        XCTAssertTrue(app.textFields["signup.phone"].waitForExistence(timeout: 5))
        assertContinuousBackground(app, name: "Signup full-screen background")
    }

    @MainActor
    private func assertContinuousBackground(_ app: XCUIApplication, name: String) {
        let screenshot = app.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        guard let image = screenshot.image.cgImage else {
            XCTFail("Missing screenshot pixels")
            return
        }
        let width = image.width, height = image.height
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        guard let context = CGContext(data: &pixels, width: width, height: height,
            bitsPerComponent: 8, bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
            XCTFail("Unable to inspect screenshot")
            return
        }
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        let x = Int(Double(width) * 0.015)
        func pixel(_ y: Double) -> [Int] {
            let offset = (Int(Double(height) * y) * width + x) * 4
            return pixels[offset..<(offset + 3)].map(Int.init)
        }
        let body = pixel(0.5)
        for y in [0.01, 0.08, 0.99] {
            for (actual, expected) in zip(pixel(y), body) {
                XCTAssertLessThanOrEqual(abs(actual - expected), 5,
                    "Status/navigation area must match the page background at y=\(y)")
            }
        }
    }

    @MainActor
    func testSignupStartsWithPhoneAndRejectsInvalidNumber() {
        let app = XCUIApplication()
        app.launch()
        let join = app.buttons["Join or sign in"]
        XCTAssertTrue(join.waitForExistence(timeout: 10))
        join.tap()
        let phone = app.textFields["signup.phone"]
        XCTAssertTrue(phone.waitForExistence(timeout: 10))
        phone.tap()
        phone.typeText("480")
        app.buttons["signup.sendCode"].tap()
        XCTAssertTrue(app.staticTexts["signup.error"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.textFields["signup.code"].exists)
        XCTAssertFalse(app.textFields["signup.email"].exists)
    }

    @MainActor
    func testInvalidEmailDoesNotAdvanceToVerification() {
        let app = XCUIApplication()
        app.launch()
        let join = app.buttons["Join or sign in"]
        XCTAssertTrue(join.waitForExistence(timeout: 10))
        join.tap()
        app.buttons["signup.switchMethod"].tap()
        let email = app.textFields["signup.email"]
        XCTAssertTrue(email.waitForExistence(timeout: 10))
        email.tap()
        email.typeText("invalid-email")
        app.buttons["signup.sendCode"].tap()
        let error = app.staticTexts["signup.error"]
        XCTAssertTrue(error.waitForExistence(timeout: 5))
        XCTAssertEqual(error.label, "Enter a valid email address.")
        XCTAssertFalse(app.textFields["signup.code"].exists)
        // Signup is rooted in the window, rather than a partially raised sheet.
        XCTAssertFalse(app.sheets.firstMatch.exists)
        XCTAssertFalse(app.images["NewToTown"].exists)
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = "Signup validation"
        screenshot.lifetime = .keepAlways
        add(screenshot)

        // The app owns the model now; reopening must still start a fresh email form.
        app.buttons["Close"].tap()
        join.tap()
        app.buttons["signup.switchMethod"].tap()
        XCTAssertTrue(email.waitForExistence(timeout: 10))
        XCTAssertNotEqual(email.value as? String, "invalid-email")
        XCTAssertFalse(app.staticTexts["signup.error"].exists)
    }
}
