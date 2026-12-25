import XCTest

/// Runs the demo fight (`--demo board`) and checks that turn reminders appear and block Next until dismissed.
final class TurnReminderUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["--demo", "board"]
        app.launch()
    }

    func testSlowedRemindsAtTheStartOfTheTurnAndBlocksNext() {
        let next = app.buttons["Next"]
        XCTAssertTrue(next.appears(within: 10))
        next.tap()
        XCTAssertTrue(app.staticTexts["Slowed 1"].appears(within: 5))
        XCTAssertTrue(app.staticTexts["1 action fewer this turn."].exists)
        app.buttons["Got It"].tap()
        XCTAssertTrue(next.appears(within: 5))
        XCTAssertTrue(next.isEnabled)
    }

    func testPersistentDamageAndFrightenedRemindAtTheEndOfTheTurn() {
        showPersistentDamage("Persistent 1d6 bleed")
        XCTAssertTrue(app.buttons["No Damage"].exists)
        app.keepPersistentDamage()
        XCTAssertTrue(app.staticTexts["Frightened 2"].appears(within: 5), app.debugDescription)
        app.buttons["Got It"].tap()
        XCTAssertTrue(app.buttons["Next"].isEnabled)
    }

    func testRolledDamageIsTypedOnThePad() {
        showPersistentDamage("Persistent 1d6 bleed")
        XCTAssertFalse(app.buttons["Take Damage"].isEnabled, "There is nothing to take before the roll")
        attachScreenshot("Dice, before the roll")
        app.buttons["3"].tap()
        let take = app.buttons["Take 3 Damage"]
        XCTAssertTrue(take.appears(within: 5), app.debugDescription)
        XCTAssertGreaterThanOrEqual(take.frame.height, 44)
        attachScreenshot("Dice, rolled")
        take.tap()
        XCTAssertTrue(app.staticTexts["Took 3 damage"].appears(within: 5), app.debugDescription)
        attachScreenshot("Dice, the flat check")
        app.buttons["Succeeded: End Bleed"].tap()
        XCTAssertTrue(app.buttons["Got It"].appears(within: 5), "The next reminder didn't come")
    }

    func testAFixedAmountTakesOneTap() {
        app.terminate()
        app.launchArguments.append("--demo-fixed-damage")
        app.launch()
        showPersistentDamage("Persistent 2 bleed")
        XCTAssertFalse(app.buttons["Succeeded: End Bleed"].isEnabled, "The damage comes before the check")
        attachScreenshot("Fixed, before")
        app.buttons["Take 2 Damage"].tap()
        XCTAssertTrue(app.staticTexts["Took 2 damage"].appears(within: 5), app.debugDescription)
        attachScreenshot("Fixed, the flat check")
        app.buttons["Failed: Keep Bleed"].tap()
        XCTAssertTrue(app.buttons["Got It"].appears(within: 5), "The next reminder didn't come")
    }

    /// Goes from turn to turn, past the other reminders, until the persistent damage is up.
    private func showPersistentDamage(_ title: String) {
        XCTAssertTrue(app.buttons["Next"].appears(within: 10))
        for _ in 0..<40 {
            if app.staticTexts[title].exists { return }
            if app.buttons["Got It"].exists { app.buttons["Got It"].tap() } else { app.buttons["Next"].tap() }
            // The full second: a reminder that was just dismissed has to be gone before the next look.
            _ = app.staticTexts[title].waitForExistence(timeout: 1)
        }
        XCTFail("\(title) never came\n\(app.debugDescription)")
    }

    private func attachScreenshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
