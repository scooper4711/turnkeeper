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
        let seen = showPersistentDamage("Persistent 1d6 bleed", watchingFor: "Frightened 2")
        XCTAssertTrue(seen, "Frightened didn't come before the persistent damage")
        app.keepPersistentDamage()
        assertTheFightGoesOn()
    }

    func testRolledDamageIsTypedOnThePad() {
        showPersistentDamage("Persistent 1d6 bleed")
        XCTAssertFalse(app.buttons["Take Damage"].isEnabled, "There is nothing to take before the roll")
        attachScreenshot("Dice, before the roll")
        app.buttons["1"].tap()
        let take = app.buttons["Take 1 Damage"]
        XCTAssertTrue(take.appears(within: 5), app.debugDescription)
        XCTAssertGreaterThanOrEqual(take.frame.height, 44)
        attachScreenshot("Dice, rolled")
        take.tap()
        XCTAssertTrue(app.staticTexts["Took 1 damage"].appears(within: 5), app.debugDescription)
        attachScreenshot("Dice, the flat check")
        app.buttons["Succeeded: End Bleed"].tap()
        assertTheFightGoesOn()
    }

    /// The goblin has 2 HP left, so the damage kills it and there is no check.
    func testAFixedAmountTakesOneTapAndNoCheckWhenItKills() {
        app.terminate()
        app.launchArguments.append("--demo-fixed-damage")
        app.launch()
        showPersistentDamage("Persistent 1 fire")
        XCTAssertFalse(app.buttons["No Damage"].exists, "Players keep their own HP, so the check is all there is")
        attachScreenshot("Fixed, a character")
        app.buttons["Failed: Keep Fire"].tap()
        showPersistentDamage("Persistent 2 bleed")
        XCTAssertFalse(app.buttons["Succeeded: End Bleed"].isEnabled, "The damage comes before the check")
        attachScreenshot("Fixed, before")
        app.buttons["Take 2 Damage"].tap()
        XCTAssertTrue(app.staticTexts["Took 2 damage and died"].appears(within: 5), app.debugDescription)
        XCTAssertFalse(app.buttons["Succeeded: End Bleed"].exists, "The dead make no flat check")
        attachScreenshot("Fixed, died")
        app.buttons["Done"].tap()
        assertTheFightGoesOn()
    }

    /// The goblin acts last, so its turn ends the round, and the demo's event at the start of round 2 comes after its
    /// own reminders. The event is told by its text, which only the card shows: its name is also in the turn order.
    private func assertTheFightGoesOn() {
        let event = app.staticTexts["DC 18 Reflex or take 2d6 bludgeoning."]
        XCTAssertTrue(event.appears(within: 5), "Crates topple didn't come: \(app.debugDescription)")
        app.buttons["Got It"].tap()
        XCTAssertTrue(waitUntil { app.buttons["Next"].exists && app.buttons["Next"].isEnabled }, app.debugDescription)
    }

    /// Goes from turn to turn, past the other reminders, until the persistent damage is up. True when the other
    /// reminder came on the way.
    @discardableResult
    private func showPersistentDamage(_ title: String, watchingFor other: String = "") -> Bool {
        var isOtherSeen = false
        XCTAssertTrue(app.buttons["Next"].appears(within: 10))
        for _ in 0..<40 {
            if app.staticTexts[title].exists { return isOtherSeen }
            isOtherSeen = isOtherSeen || (!other.isEmpty && app.staticTexts[other].exists)
            if app.buttons["Got It"].exists { app.buttons["Got It"].tap() } else { app.buttons["Next"].tap() }
            // The full second: a reminder that was just dismissed has to be gone before the next look.
            _ = app.staticTexts[title].waitForExistence(timeout: 1)
        }
        XCTFail("\(title) never came\n\(app.debugDescription)")
        return isOtherSeen
    }

    private func attachScreenshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
