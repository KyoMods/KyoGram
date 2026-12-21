import XCTest

final class LoggedOutUITests: XCTestCase {
    // No special app arguments. Exercise the same entry point and storage selection as a regular launch.
    func testWelcomePhoneEntryAndForegroundReturn() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        defer { app.terminate() }

        let start = app.buttons["Auth.Welcome.StartButton"]
        XCTAssertTrue(start.waitForExistence(timeout: 45), "Expected the actual welcome screen, not just a live process.")
        XCTAssertTrue(start.isHittable)
        record("01-welcome", app)
        start.tap()

        let number = app.textFields["Auth.PhoneEntry.PhoneNumberField"]
        let code = app.textFields["Auth.PhoneEntry.CountryCodeField"]
        XCTAssertTrue(number.waitForExistence(timeout: 20), "Start Messaging must open phone entry.")
        XCTAssertTrue(code.exists)
        XCTAssertTrue(number.isHittable)
        record("02-phone-entry", app)

        // Reopen without entering a number, submitting authentication, or copying any login state.
        XCUIDevice.shared.press(.home)
        let backgrounded = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            app.state == .runningBackground || app.state == .runningBackgroundSuspended
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [backgrounded], timeout: 10), .completed)
        app.activate()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 15))
        XCTAssertTrue(number.waitForExistence(timeout: 15), "Returning from the background lost the visible phone-entry screen.")
        XCTAssertTrue(code.exists)
        XCTAssertTrue(number.isHittable)
        record("03-foreground-return", app)
    }

    private func record(_ name: String, _ app: XCUIApplication) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
