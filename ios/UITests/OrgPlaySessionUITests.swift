import XCTest

/// Runs an Org Play session in a Society event from start to report (R14): Start Session on the scenario's page,
/// Who's here? for a new player and one from People, a fight from the session's grid, Wrap Up, and Report to Paizo.
/// `--demo-report` gives the event an Event ID, moves the demo's table into People, and reports on a stand-in for
/// paizo.com, so nothing leaves the simulator.
final class OrgPlaySessionUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["--demo", "planner", "--demo-report"]
        app.launch()
    }

    func testASessionFromStartToReport() {
        assertTheEventListsSessionsAndPeople()
        startSession()
        seatANewPlayerAndOneFromPeople()
        runAndEndAFight()
        wrapUp()
        reportToPaizo()
    }

    /// A credit character # typed on the session's page reaches Report to Paizo without Return, which the number
    /// pad doesn't have (#301): the page once kept it only on Return or when the page went away.
    func testACreditNumberTypedOnThePageReachesTheReport() {
        startSession()
        let credit = placeholder("Char #")
        scrollSession(to: credit)
        type("2077", into: credit)
        let report = app.buttons["sessionReportToPaizo"]
        scrollSession(to: report)
        // With a hardware keyboard, as the CI Macs' simulators have, the number pad is a popover and the first tap
        // only closes it; with the keyboard on screen, the first tap opens the sheet.
        report.tap()
        let submit = app.buttons["reportSubmit"]
        if !submit.waitForExistence(timeout: 2) && report.exists { report.tap() }
        XCTAssertTrue(submit.waitForExistence(timeout: 5), "The report sheet didn't open: \(app.debugDescription)")
        // The sheet's form, not the page under it, whose GM section has a Char # field too.
        let sheet = app.collectionViews.containing(.staticText, identifier: "Game Master").firstMatch
        let sheetCredit = sheet.textFields.matching(NSPredicate(format: "placeholderValue == 'Char #'")).firstMatch
        XCTAssertTrue(waitUntil { sheetCredit.value as? String == "2077" },
                      "The sheet doesn't have the typed credit #: \(String(describing: sheetCredit.value))")
    }

    /// A Society event's list has Sessions and People in place of its tables (R14).
    private func assertTheEventListsSessionsAndPeople() {
        let scenario = app.staticTexts["#7-99: The Goblin Docks"].firstMatch
        XCTAssertTrue(scenario.waitForExistence(timeout: 10), "No scenario in the list: \(app.debugDescription)")
        // The event's list, not the encounter's page beside it.
        let list = app.collectionViews.containing(NSPredicate(format: "label == 'All People…'")).firstMatch
        XCTAssertTrue(list.exists, "No People section: \(app.debugDescription)")
        for title in ["Sessions", "People"] {
            XCTAssertTrue(list.staticTexts[title].exists, "No \(title) section: \(app.debugDescription)")
        }
        for title in ["Parties", "Party", "Tables"] {
            XCTAssertFalse(list.staticTexts[title].exists, "The event lists \(title): \(app.debugDescription)")
        }
        XCTAssertFalse(list.buttons["Add Party"].exists, "The event offers Add Party")
        let tableRow = list.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Friday table ·'")).firstMatch
        XCTAssertFalse(tableRow.exists, "The event lists its table")
    }

    private func startSession() {
        tap(app.staticTexts["#7-99: The Goblin Docks"].firstMatch)
        let start = app.buttons["startSession"]
        XCTAssertTrue(start.waitForExistence(timeout: 5), "No Start Session: \(app.debugDescription)")
        start.tap()
        XCTAssertTrue(app.buttons["whosHere"].waitForExistence(timeout: 5),
                      "Start Session didn't open the session: \(app.debugDescription)")
        XCTAssertEqual(app.staticTexts["sessionRowStep"].firstMatch.label, "Playing")
    }

    /// New player makes a person from a name, a character and a level (R14.12.2); a tap seats someone from People,
    /// who is then no longer offered.
    private func seatANewPlayerAndOneFromPeople() {
        tap(app.buttons["whosHere"])
        type("Anna", into: placeholder("Player name"))
        type("Amiri", into: placeholder("Character name"))
        let stepper = app.steppers.matching(NSPredicate(format: "label BEGINSWITH 'Level '")).firstMatch
        XCTAssertTrue(stepper.waitForExistence(timeout: 5), "No level for the new player: \(app.debugDescription)")
        let level = (Int(stepper.label.dropFirst("Level ".count)) ?? 0) + 1
        stepper.buttons["Increment"].tap()
        XCTAssertTrue(waitUntil { stepper.label == "Level \(level)" }, "The level didn't go up: \(stepper.label)")
        tap(app.buttons["seatNewPlayer"])

        let kyra = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Kyra'")).firstMatch
        // Who's here? holds only the rows in view, and People come after New player and Table Buddy.
        app.scroll(to: kyra)
        XCTAssertTrue(kyra.waitForExistence(timeout: 5), "People doesn't offer Kyra: \(app.debugDescription)")
        kyra.tap()
        XCTAssertTrue(waitUntil { !kyra.exists }, "Kyra is still offered once seated")
        app.navigationBars["Who's here?"].buttons["Done"].tap()

        for name in ["Anna", "Amiri", "Kyra"] {
            XCTAssertTrue(app.staticTexts[name].firstMatch.waitForExistence(timeout: 5),
                          "\(name) isn't seated: \(app.debugDescription)")
        }
        XCTAssertTrue(app.steppers["Level \(level)"].exists, "Anna's seat isn't at level \(level)")
    }

    /// A fight started from the session's grid is recorded on it, and is over once ended (R14.22).
    private func runAndEndAFight() {
        let cell = app.buttons["runFight.A: Ambush on the Docks.16–18 CP"]
        scrollSession(to: cell)
        tap(cell)
        let begin = app.buttons["Begin Combat"]
        XCTAssertTrue(begin.waitForExistence(timeout: 15), "The fight didn't open: \(app.debugDescription)")
        begin.tap()
        let anyway = app.alerts.buttons["Begin Anyway"]
        if anyway.waitForExistence(timeout: 5) { anyway.tap() }
        if app.buttons["Got It"].waitForExistence(timeout: 3) { app.buttons["Got It"].tap() }
        tap(app.buttons["Fight"])
        tap(app.buttons["End Combat"])
        // Wrap Up is offered only after the scenario's last encounter (R14.7.1), which this one may not be in the
        // demo; the test wraps up from the page either way.
        let notNow = app.alerts.buttons["Not Now"]
        if notNow.waitForExistence(timeout: 3) { notNow.tap() }

        XCTAssertTrue(app.buttons["whosHere"].waitForExistence(timeout: 10),
                      "End Combat didn't go back to the session: \(app.debugDescription)")
        // The row reads as one: "A: Ambush on the Docks · 16–18 CP, over".
        let over = app.staticTexts.matching(NSPredicate(format: "label ENDSWITH ', over'")).firstMatch
        scrollSession(to: over)
        XCTAssertTrue(over.exists, "The session doesn't list its finished fight: \(app.debugDescription)")
    }

    /// Wrap Up keeps a box and makes the session To report (R14.7).
    private func wrapUp() {
        let wrapUp = app.buttons["wrapUpSession"]
        scrollSession(to: wrapUp)
        tap(wrapUp)
        let boxA = app.switches["A"].firstMatch
        XCTAssertTrue(boxA.waitForExistence(timeout: 5), "Wrap Up didn't open: \(app.debugDescription)")
        // The toggle's middle is the gap between its letter and its switch: tap the switch itself.
        boxA.switches.firstMatch.tap()
        XCTAssertTrue(waitUntil { boxA.value as? String == "1" }, "Box A didn't turn on: \(app.debugDescription)")
        app.navigationBars["Wrap Up Session"].buttons["Done"].tap()
        XCTAssertTrue(waitUntil { self.app.staticTexts["sessionRowStep"].firstMatch.label == "To report" },
                      "The session isn't To report: \(app.debugDescription)")
    }

    /// The report sheet starts from the session; the new player's numbers are typed there, and Submit reports it
    /// (R14.24, R14.9).
    private func reportToPaizo() {
        let report = app.buttons["sessionReportToPaizo"]
        scrollSession(to: report)
        tap(report)
        let submit = app.buttons["reportSubmit"]
        XCTAssertTrue(submit.waitForExistence(timeout: 5), "The report sheet didn't open: \(app.debugDescription)")
        XCTAssertFalse(submit.isEnabled, "Submit is on without the new player's numbers")

        let societyID = app.textFields["reportSocietyID.Amiri"]
        app.scroll(to: societyID)
        type("234567", into: societyID)
        type("2001", into: app.textFields["reportCharacterNumber.Amiri"])
        XCTAssertTrue(waitUntil { submit.isEnabled }, "Submit is still off: \(app.debugDescription)")
        // With a hardware keyboard, as the CI Macs' simulators have, the number pad is a popover and the first tap
        // only closes it; with the keyboard on screen, the first tap submits.
        submit.tap()
        if !waitUntil(timeout: 2, { !submit.exists }) && submit.exists { submit.tap() }

        XCTAssertTrue(waitUntil(timeout: 10) { !submit.exists }, "The sheet stayed open: \(app.debugDescription)")
        XCTAssertTrue(waitUntil { self.app.staticTexts["sessionRowStep"].firstMatch.label == "Reported" },
                      "The session's row doesn't read Reported: \(app.debugDescription)")
    }

    // MARK: Helpers

    /// Swipes the session's page, not the event's list beside it, until the element is on screen.
    private func scrollSession(to element: XCUIElement) {
        let page = app.collectionViews.containing(.button, identifier: "whosHere").firstMatch
        for _ in 0..<8 where !(element.exists && element.isHittable) { page.swipeUp() }
    }

    /// A Form field with a title shows it only as its placeholder.
    private func placeholder(_ text: String) -> XCUIElement {
        app.textFields.matching(NSPredicate(format: "placeholderValue == %@", text)).firstMatch
    }

    private func tap(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.waitForExistence(timeout: 10), "No \(element): \(app.debugDescription)",
                      file: file, line: line)
        element.tap()
    }

    /// Types into a field. With a hardware keyboard an iPad shows a number field's pad in a popover, and the first
    /// tap outside it only closes the popover: the field is tapped again until it has the keyboard.
    private func type(_ text: String, into field: XCUIElement) {
        tap(field)
        if !waitUntil(timeout: 2, { field.hasFocus }) { field.tap() }
        field.typeText(text)
        XCTAssertTrue(waitUntil { (field.value as? String)?.contains(text) == true },
                      "The field didn't take “\(text)”: \(app.debugDescription)")
    }
}

private extension XCUIElement {
    var hasFocus: Bool { (value(forKey: "hasKeyboardFocus") as? Bool) ?? false }
}
