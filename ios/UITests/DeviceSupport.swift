import XCTest

/// What differs between running the tests on an iPad and on an iPhone, where the board shows the ladder alone
/// and the planner one column at a time.
enum TestDevice {
    /// The model the tests run on, such as "iPhone18,1": the simulated one in a simulator.
    static var isPhone: Bool {
        if let simulated = ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"] {
            return simulated.hasPrefix("iPhone")
        }
        var system = utsname()
        uname(&system)
        let machine = withUnsafeBytes(of: &system.machine) { String(bytes: $0.prefix { $0 != 0 }, encoding: .utf8) }
        return machine?.hasPrefix("iPhone") ?? false
    }
}

extension XCUIApplication {
    /// The acting combatant's battle card: beside the ladder on an iPad, opened from the Card button on an iPhone.
    func showBoardCard() {
        guard TestDevice.isPhone else { return }
        let card = buttons["Card"]
        XCTAssertTrue(card.waitForExistence(timeout: 10))
        card.tap()
    }

    /// Back to the ladder: on an iPhone, closes the card's sheet.
    func closeBoardCard() {
        guard TestDevice.isPhone else { return }
        buttons["Done"].firstMatch.tap()
    }

    /// From the planner's detail page to the campaign's list: on an iPhone they are one behind the other.
    func showCampaignList() {
        guard TestDevice.isPhone else { return }
        goBack()
    }

    /// Swipes up until the element is on screen; a form makes its rows as they come into view.
    func scroll(to element: XCUIElement) {
        for _ in 0..<8 where !(element.exists && element.isHittable) { swipeUp() }
    }

    /// Back to the page before, or on an iPad to its hidden sidebar. The navigation bar's first button, except on an
    /// iPhone Duo, which puts the bar's buttons in a bar of its own along the side of the display.
    func goBack() {
        let back = buttons["BackButton"].firstMatch
        let first = navigationBars.buttons.element(boundBy: 0)
        let deadline = Date().addingTimeInterval(10)
        while !back.exists, !first.exists, Date() < deadline {
            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        }
        let button = back.exists && back.isHittable ? back : first
        XCTAssertTrue(button.exists, "Nothing to go back with")
        button.tap()
    }

    /// Picks a level from a level menu (`LevelMenu`): a button labeled "Level" whose value is the number, which
    /// shows the buttons "Level 1" to "Level 20" when tapped. Several on one screen are told apart by identifier.
    func pickLevel(_ level: Int, from menu: XCUIElement) {
        XCTAssertTrue(menu.waitForExistence(timeout: 10), "No level menu: \(debugDescription)")
        menu.tap()
        let choice = buttons["Level \(level)"].firstMatch
        XCTAssertTrue(choice.waitForExistence(timeout: 5), "The level menu didn't open: \(debugDescription)")
        choice.tap()
        XCTAssertTrue(holds(within: 5) { menu.value as? String == "\(level)" },
                      "The level isn't \(level): \(String(describing: menu.value))")
    }
}

/// Who's here? (R14.12), where the table being built and the people to seat are on one screen.
extension XCUIApplication {
    /// A person's row in Who's here?, whether they are still to seat or seated.
    func whosHerePerson(_ name: String) -> XCUIElement {
        buttons["whosHerePerson.\(name)"].firstMatch
    }

    /// Swipes up where Who's here? has its people until the element is on screen: they are the trailing half on an
    /// iPad, beside the table, and come under the table on an iPhone. A swipe on the app's middle, as `scroll(to:)`
    /// makes, would land between the two halves.
    func scrollWhosHerePeople(to element: XCUIElement) {
        let low = coordinate(withNormalizedOffset: CGVector(dx: 0.7, dy: 0.7))
        let high = coordinate(withNormalizedOffset: CGVector(dx: 0.7, dy: 0.35))
        for _ in 0..<8 where !(element.exists && element.isHittable) { low.press(forDuration: 0.05, thenDragTo: high) }
    }

    /// Seats a person from People with a tap on their row in Who's here?, which then says they are seated.
    func seatInWhosHere(_ name: String) {
        let person = whosHerePerson(name)
        scrollWhosHerePeople(to: person)
        XCTAssertTrue(person.waitForExistence(timeout: 5), "People doesn't offer \(name): \(debugDescription)")
        XCTAssertFalse(person.label.hasSuffix("seated"), "\(name) is seated already: \(person.label)")
        person.tap()
        XCTAssertTrue(holds(within: 5) { person.exists && person.label.hasSuffix("seated") },
                      "\(name)'s row doesn't say seated: \(debugDescription)")
    }

    /// Closes Who's here? with Done. After typing in a number field with a hardware keyboard, as the CI Macs'
    /// simulators have, the field's number pad is a popover and the first tap outside it only closes the popover.
    func closeWhosHere() {
        let done = navigationBars["Who's here?"].buttons["Done"]
        XCTAssertTrue(done.waitForExistence(timeout: 5), "Who's here? isn't open: \(debugDescription)")
        done.tap()
        if !holds(within: 2, { !done.exists }) && done.exists { done.tap() }
        XCTAssertTrue(holds(within: 5) { !done.exists }, "Who's here? stayed open: \(debugDescription)")
    }
}

extension XCUIElement {
    /// A seat's character, which is a menu, among what this element holds. While Who's here? is open, its table
    /// and the session's page under the sheet both have the seats: ask the table there, not the app.
    func seatCharacter(_ name: String) -> XCUIElement {
        buttons["seatCharacter.\(name)"].firstMatch
    }
}

extension XCTestCase {
    /// Whether the condition holds within the timeout, checked every 0.2 seconds.
    func waitUntil(timeout: TimeInterval = 5, _ condition: () -> Bool) -> Bool {
        holds(within: timeout, condition)
    }
}

/// Whether the condition holds within the timeout, checked every 0.2 seconds.
private func holds(within timeout: TimeInterval, _ condition: () -> Bool) -> Bool {
    let deadline = Date().addingTimeInterval(timeout)
    while Date() < deadline {
        if condition() { return true }
        RunLoop.current.run(until: Date().addingTimeInterval(0.2))
    }
    return condition()
}
