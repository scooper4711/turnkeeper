import XCTest

/// A session of the demo's scenario. An iPad shows the event's list beside the open page; on an iPhone the list is
/// behind Back, and a page's lower rows are made only once they scroll into view.
extension XCUIApplication {
    /// Opens the scenario from the event's list, not from the page beside it, which can name it too.
    func openDemoScenario() {
        showCampaignList()
        XCTAssertTrue(eventList.appears(within: 10), "The event's list isn't there: \(debugDescription)")
        let scenario = eventList.staticTexts["#7-99: The Goblin Docks"].firstMatch
        if TestDevice.isPhone { scenario.bringIntoView(tries: 3) { swipeDown() } }
        XCTAssertTrue(scenario.appears(within: 10), "No scenario in the list: \(debugDescription)")
        scenario.tap()
    }

    /// Presses Start Session on the scenario's page and waits for the session's page.
    func pressStartSession() {
        let start = buttons["startSession"]
        scrollOnPhone(to: start)
        XCTAssertTrue(start.appears(within: 10), "No Start Session: \(debugDescription)")
        start.tap()
        XCTAssertTrue(buttons["whosHere"].appears(within: 5),
                      "Start Session didn't open the session: \(debugDescription)")
    }

    /// From the start of the demo to a new session's page.
    func startDemoSession() {
        openDemoScenario()
        pressStartSession()
    }

    /// The session's page, not the event's list beside it. On an iPhone it is the only list on screen, and its
    /// Who's here? may be scrolled away.
    var sessionPage: XCUIElement {
        guard !TestDevice.isPhone else { return collectionViews.firstMatch }
        return collectionViews.containing(.button, identifier: "whosHere").firstMatch
    }

    /// Swipes the session's page until the element is on screen: down the page, and on an iPhone, whose page is
    /// longer than the screen, back up when it wasn't there.
    func scrollSession(to element: XCUIElement) {
        element.bringIntoView { sessionPage.swipeUp() }
        if TestDevice.isPhone { element.bringIntoView { sessionPage.swipeDown() } }
    }

    /// Whether the session's page is back within the timeout, after a fight started from its grid. An iPhone shows
    /// only a part of the page: its top, with the step, or the grid where it was left.
    func showsTheSession(within timeout: TimeInterval) -> Bool {
        let cell = buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'runFight.'")).firstMatch
        let step = otherElements["sessionStep"].firstMatch
        return holds(within: timeout) {
            buttons["whosHere"].exists || (TestDevice.isPhone && (step.exists || cell.exists))
        }
    }

    /// Checks something in the event's list while a session's page is open. On an iPhone that means going back to
    /// the list, and then to the session again by its row: the first one in the list, so the session has to be the
    /// newest there, as one just started is, also beside those `--demo-report` brings.
    nonisolated func lookInTheEventList(_ check: () -> Void) {
        showCampaignList()
        check()
        guard TestDevice.isPhone else { return }
        let row = staticTexts["sessionRowStep"].firstMatch
        XCTAssertTrue(row.appears(within: 5), "The session isn't in the list: \(debugDescription)")
        row.tap()
        XCTAssertTrue(showsTheSession(within: 5), "The session didn't open again: \(debugDescription)")
    }

    /// Asserts what the session's row in the event's list says of it, such as "To report".
    func assertSessionRow(says step: String) {
        lookInTheEventList {
            let shown = staticTexts["sessionRowStep"].firstMatch
            XCTAssertTrue(holds(within: 5) { shown.exists && shown.label == step },
                          "The session's row doesn't say “\(step)”: \(debugDescription)")
        }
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
    /// makes, would land between the two halves. On an iPhone it starts above the keyboard, which would take it.
    func scrollWhosHerePeople(to element: XCUIElement) {
        let start = TestDevice.isPhone ? 0.6 : 0.7
        let low = coordinate(withNormalizedOffset: CGVector(dx: 0.7, dy: start))
        let high = coordinate(withNormalizedOffset: CGVector(dx: 0.7, dy: start - 0.35))
        for _ in 0..<8 {
            if element.exists && element.isHittable && isClearOfTheSearch(element) { return }
            low.press(forDuration: 0.05, thenDragTo: high)
        }
    }

    /// On an iPhone Who's here? is one list with the table above the people: swipes back up to the table's title.
    func showWhosHereTable() {
        guard TestDevice.isPhone else { return }
        let high = coordinate(withNormalizedOffset: CGVector(dx: 0.7, dy: 0.25))
        let low = coordinate(withNormalizedOffset: CGVector(dx: 0.7, dy: 0.6))
        staticTexts["whosHereTableTitle"].firstMatch.bringIntoView { high.press(forDuration: 0.05, thenDragTo: low) }
    }

    /// Whether a row is above the search field that floats over the end of an iPhone's list. A row under it counts
    /// as hittable, but the field takes the tap, as does the glass around it.
    private func isClearOfTheSearch(_ element: XCUIElement) -> Bool {
        let search = searchFields["Player or character"].firstMatch
        guard TestDevice.isPhone, search.exists else { return true }
        return element.frame.maxY < search.frame.minY - 30
    }

    /// Seats a person from People with a tap on their row in Who's here?, which then says they are seated.
    func seatInWhosHere(_ name: String) {
        let person = whosHerePerson(name)
        scrollWhosHerePeople(to: person)
        XCTAssertTrue(person.appears(within: 5), "People doesn't offer \(name): \(debugDescription)")
        XCTAssertFalse(person.label.hasSuffix("seated"), "\(name) is seated already: \(person.label)")
        person.tap()
        XCTAssertTrue(holds(within: 5) { person.exists && person.label.hasSuffix("seated") },
                      "\(name)'s row doesn't say seated: \(debugDescription)")
    }

    /// Closes Who's here? with Done. After typing in a number field with a hardware keyboard, as the CI Macs'
    /// simulators have, the field's number pad is a popover and the first tap outside it only closes the popover.
    func closeWhosHere() {
        let done = navigationBars["Who's here?"].buttons["Done"]
        XCTAssertTrue(done.appears(within: 5), "Who's here? isn't open: \(debugDescription)")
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
