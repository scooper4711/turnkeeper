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
        XCTAssertTrue(card.appears(within: 10))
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
        element.bringIntoView { swipeUp() }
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

    /// Goes back until a row of the sidebar can be tapped: the sidebar is behind the lists on an iPhone, and may
    /// be hidden on an upright iPad.
    func reveal(_ row: XCUIElement) {
        row.bringIntoView(tries: 3) { goBack() }
    }

    /// A choice among a few, such as the GM's Me or Another GM, whose buttons are named by their titles: a segmented
    /// control in Flat, a group of chips under the same identifier on a painted page (`paintedChoice`).
    func choice(_ identifier: String) -> XCUIElement {
        descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    /// Picks a level from a level menu (`LevelMenu`): a button labeled "Level" whose value is the number, which
    /// shows the buttons "Level 1" to "Level 20" when tapped. Several on one screen are told apart by identifier.
    func pickLevel(_ level: Int, from menu: XCUIElement) {
        XCTAssertTrue(menu.appears(within: 10), "No level menu: \(debugDescription)")
        menu.tap()
        let choice = buttons["Level \(level)"].firstMatch
        XCTAssertTrue(choice.appears(within: 5), "The level menu didn't open: \(debugDescription)")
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
        element.bringIntoView { low.press(forDuration: 0.05, thenDragTo: high) }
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

/// What Add Person's form is filled with in a test.
struct NewTestPerson {
    var name: String
    var societyID = ""
    var character = ""
    var characterNumber = ""
    var level = 1
}

/// People (R14.13): the list of everyone at the GM's Society tables, and a person's page beside it. The tests
/// launch with `--demo planner --demo-report`, which moves the demo's table into People with made-up Org Play IDs
/// 200000 to 200003 and no player names: they are listed as "Unnamed player · 200002 · Kyra".
extension XCUIApplication {
    var peopleSearch: XCUIElement { textFields["peopleSearch"].firstMatch }

    /// The list of People, not a person's page beside it.
    var peopleList: XCUIElement {
        collectionViews.containing(.textField, identifier: "peopleSearch").firstMatch
    }

    /// The event's list, not a page beside it.
    var eventList: XCUIElement {
        collectionViews.containing(NSPredicate(format: "label == 'All People…'")).firstMatch
    }

    /// The people in the list whose row has the text, such as an Org Play ID.
    func people(containing text: String) -> XCUIElementQuery {
        peopleList.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", text))
    }

    func person(containing text: String) -> XCUIElement {
        people(containing: text).firstMatch
    }

    /// Opens People with All People… in the demo event's list.
    func openPeopleFromTheEvent() {
        showCampaignList()
        XCTAssertTrue(eventList.appears(within: 10), "No People section: \(debugDescription)")
        let allPeople = eventList.buttons["All People…"]
        scrollOnPhone(to: allPeople)
        XCTAssertTrue(allPeople.appears(within: 5), "No All People…: \(debugDescription)")
        allPeople.tap()
        XCTAssertTrue(peopleSearch.appears(within: 5), "People didn't open: \(debugDescription)")
    }

    /// Shows a person's page with a tap on their row in People.
    func showPage(ofPersonContaining text: String) {
        let row = person(containing: text)
        scrollOnPhone(to: row)
        XCTAssertTrue(row.appears(within: 5), "No one with “\(text)” in People: \(debugDescription)")
        row.tap()
        XCTAssertTrue(textFields["personName"].firstMatch.appears(within: 5),
                      "The person's page didn't show: \(debugDescription)")
    }

    /// From a person's page back to the list of People: on an iPhone they are one behind the other, and leaving
    /// the page saves what was typed on it.
    func showPeopleList() {
        guard TestDevice.isPhone, !peopleSearch.exists else { return }
        goBack()
    }

    /// Swipes up to a row below the fold of an iPhone's one column. On an iPad the lists show whole, and a swipe
    /// on the app's middle would move the page beside them.
    func scrollOnPhone(to element: XCUIElement) {
        if TestDevice.isPhone { scroll(to: element) }
    }

    /// Types into a field at full speed, as a GM at the table does (#267), tapping it again until it has the
    /// keyboard: after a number field, whose pad is a popover with a hardware keyboard, the first tap only
    /// closes the popover.
    func enter(_ text: String, into field: XCUIElement) {
        XCTAssertTrue(field.appears(within: 10), "No \(field): \(debugDescription)")
        field.tap()
        if !holds(within: 2, { field.holdsKeyboard }) { field.tap() }
        field.typeText(text)
        XCTAssertTrue(holds(within: 5) { (field.value as? String)?.contains(text) == true },
                      "The field didn't take “\(text)”: \(String(describing: field.value))")
    }

    /// Add Person, filled in, then Add: the new person's page shows. The level is picked before the numbers are
    /// typed, and Add is tapped again while the form is still there, for the number pad's popover.
    func addPerson(_ person: NewTestPerson) {
        let open = buttons["Add Person"].firstMatch
        XCTAssertTrue(open.appears(within: 10), "No Add Person: \(debugDescription)")
        open.tap()
        enter(person.name, into: textFields["newPersonName"].firstMatch)
        if !person.character.isEmpty {
            enter(person.character, into: textFields["newPersonCharacter"].firstMatch)
            pickLevel(person.level, from: buttons["newPersonLevel"].firstMatch)
        }
        if !person.societyID.isEmpty { enter(person.societyID, into: textFields["newPersonSocietyID"].firstMatch) }
        if !person.characterNumber.isEmpty {
            enter(person.characterNumber, into: textFields["newPersonCharacterNumber"].firstMatch)
        }
        let add = navigationBars["Add Person"].buttons["Add"]
        add.tap()
        if !holds(within: 2, { !add.exists }), add.exists { add.tap() }
        XCTAssertTrue(navigationBars[person.name].appears(within: 5),
                      "\(person.name)'s page didn't show: \(debugDescription)")
    }
}

/// Waiting for an element. XCTest's `waitForExistence` sleeps a second before its first look, also for an element that
/// is already there, which cost the suite 12 minutes a run (#235).
extension XCUIElement {
    /// Whether the element is there within the timeout: looks at once, then every 0.2 seconds. To prove that an element
    /// does NOT appear, use `waitForExistence`: there the full wait is the test.
    func appears(within timeout: TimeInterval) -> Bool {
        holds(within: timeout) { exists }
    }

    /// Repeats a step, such as a swipe, until the element is on screen, and stops there. A `for … where` loop doesn't
    /// stop: it looks again in every round that is left.
    nonisolated func bringIntoView(tries: Int = 8, by step: () -> Void) {
        for _ in 0..<tries {
            if exists && isHittable { return }
            step()
        }
    }

    /// Whether the keyboard types into this field, for a test that taps again when a first tap only closed the
    /// number pad's popover (a hardware keyboard, as on CI).
    var holdsKeyboard: Bool { (value(forKey: "hasKeyboardFocus") as? Bool) ?? false }
}

extension XCTestCase {
    /// Whether the condition holds within the timeout, checked every 0.2 seconds.
    func waitUntil(timeout: TimeInterval = 5, _ condition: () -> Bool) -> Bool {
        holds(within: timeout, condition)
    }

    /// Asserts that what a session's seats come to (R14.4.2), the `seatsDifficulty` line in a container, ends with
    /// the text, such as "12 CP · 10–12 CP". Who's here?'s table and the session's page under it both have one: ask
    /// the one meant.
    func assertSeatsDifficulty(_ text: String, in container: XCUIElement,
                               file: StaticString = #filePath, line: UInt = #line) {
        let shown = container.staticTexts["seatsDifficulty"].firstMatch
        XCTAssertTrue(waitUntil { shown.exists && shown.label.hasSuffix(text) },
                      "The seats don't come to “\(text)”: \(shown.exists ? shown.label : "no line")",
                      file: file, line: line)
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

extension XCUIApplication {
    /// Closes a card of persistent damage and changes nothing: no damage, and the flat check failed.
    func keepPersistentDamage() {
        buttons["No Damage"].tap()
        let failed = buttons.matching(NSPredicate(format: "label BEGINSWITH 'Failed: Keep'")).firstMatch
        XCTAssertTrue(failed.appears(within: 5), debugDescription)
        failed.tap()
    }
}
