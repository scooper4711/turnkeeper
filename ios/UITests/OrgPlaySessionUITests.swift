import XCTest

/// Runs an Org Play session in a Society event from start to report (R14): Start Session on the scenario's page,
/// Who's here? for a new player and one from People, a fight from the session's grid, Done Playing and Save, and
/// Report to Paizo.
/// What Who's here? itself does is in `WhosHereUITests`.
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
        donePlayingAndSave()
        reportToPaizo()
    }

    /// A credit character # typed on the session's page reaches Report to Paizo without Return, which the number
    /// pad doesn't have (#301): the page once kept it only on Return or when the page went away.
    func testACreditNumberTypedOnThePageReachesTheReport() {
        startSession()
        // Me as GM, whose demo self has no characters to pick: the number is typed.
        let credit = app.textFields["sessionGMCredit"]
        scrollSession(to: credit)
        XCTAssertEqual(credit.placeholderValue, "Char #")
        type("2077", into: credit)
        openReportFromThePage()
        let sheetCredit = app.textFields["reportGMCredit"]
        XCTAssertTrue(waitUntil { sheetCredit.value as? String == "2077" },
                      "The sheet doesn't have the typed credit #: \(String(describing: sheetCredit.value))")
    }

    /// Another GM chosen on the session's page, with their Org Play ID and character number, is the sheet's GM
    /// (R14.8); choosing Me in the sheet takes the other GM's ID away.
    func testAnotherGMChosenOnThePageReachesTheReport() {
        startSession()
        let pageChoice = app.segmentedControls["sessionGMChoice"]
        scrollSession(to: pageChoice)
        tap(pageChoice.buttons["Another GM"])
        type("234567", into: app.textFields["sessionGMSocietyID"])
        type("2003", into: app.textFields["sessionGMCredit"])
        openReportFromThePage()
        let sheetChoice = app.segmentedControls["reportGMChoice"]
        XCTAssertTrue(sheetChoice.waitForExistence(timeout: 5), "No GM choice in the sheet")
        XCTAssertTrue(sheetChoice.buttons["Another GM"].isSelected, "The sheet isn't Another GM")
        let sheetID = app.textFields["reportGMSocietyID"]
        XCTAssertEqual(sheetID.value as? String, "234567", "The sheet lacks the other GM's Org Play ID")
        XCTAssertEqual(app.textFields["reportGMCredit"].value as? String, "2003",
                       "The sheet lacks the other GM's character number")
        sheetChoice.buttons["Me"].tap()
        XCTAssertTrue(waitUntil { !sheetID.exists }, "Me still shows the other GM's ID: \(app.debugDescription)")
        XCTAssertTrue(waitUntil { self.app.staticTexts["reportGMNote"].label == "Me as GM." },
                      "The sheet doesn't say Me as GM: \(app.debugDescription)")
    }

    /// Another GM picked from People on the session's page (R14.8.2): Kyra's player (200002 in the demo) fills in
    /// the Org Play ID, and the credit is a menu of their characters, where Kyra (2003) is picked. Report to Paizo
    /// shows the same person and character.
    func testAnotherGMPickedFromPeopleReachesTheReport() {
        startSession()
        let pageChoice = app.segmentedControls["sessionGMChoice"]
        scrollSession(to: pageChoice)
        tap(pageChoice.buttons["Another GM"])
        let person = app.buttons["sessionGMPerson"]
        scrollSession(to: person)
        tap(person)
        tap(app.buttons.matching(NSPredicate(format: "label CONTAINS '200002'")).firstMatch)
        assertMenu(person, shows: "200002")
        // The read-only ID is one element with its label: "Org Play ID, 200002".
        let shownID = app.staticTexts.matching(NSPredicate(format: "label == 'Org Play ID, 200002'")).firstMatch
        XCTAssertTrue(shownID.waitForExistence(timeout: 5),
                      "The page doesn't show the picked GM's Org Play ID: \(app.debugDescription)")
        let credit = app.buttons["sessionGMCredit"]
        scrollSession(to: credit)
        tap(credit)
        tap(app.buttons["Kyra · 2003"].firstMatch)
        assertMenu(credit, shows: "Kyra · 2003")

        openReportFromThePage()
        let sheetChoice = app.segmentedControls["reportGMChoice"]
        XCTAssertTrue(sheetChoice.waitForExistence(timeout: 5), "No GM choice in the sheet")
        XCTAssertTrue(sheetChoice.buttons["Another GM"].isSelected, "The sheet isn't Another GM")
        assertMenu(app.buttons["reportGMPerson"], shows: "200002")
        assertMenu(app.buttons["reportGMCredit"], shows: "Kyra · 2003")
        XCTAssertFalse(app.textFields["reportGMSocietyID"].exists, "The sheet types the ID of a GM from People")
    }

    /// Without an Org Play ID on My Card, an empty GM ID reads as Me: the report sheet still lets Another GM be
    /// chosen and their ID typed, and Save keeps it on the session (#333). `--demo planner` alone has no Me.
    func testAnotherGMIsTypedInTheReportWithoutMyCardsID() {
        app.terminate()
        app.launchArguments = ["--demo", "planner"]
        app.launch()
        startSession()
        openReportFromThePage()
        let sheetChoice = app.segmentedControls["reportGMChoice"]
        app.scroll(to: sheetChoice)
        sheetChoice.buttons["Another GM"].tap()
        XCTAssertTrue(sheetChoice.buttons["Another GM"].isSelected, "Another GM snapped back to Me")
        let sheetID = app.textFields["reportGMSocietyID"]
        XCTAssertTrue(sheetID.waitForExistence(timeout: 5), "The sheet has no field for the GM's ID")
        type("234567", into: sheetID)
        pressUntilClosed(app.buttons["saveReport"])

        let pageChoice = app.segmentedControls["sessionGMChoice"]
        scrollSession(to: pageChoice)
        XCTAssertTrue(pageChoice.buttons["Another GM"].isSelected, "The page doesn't read Another GM")
        let pageID = app.textFields["sessionGMSocietyID"]
        XCTAssertEqual(pageID.value as? String, "234567", "The page lost the ID typed in the sheet")
    }

    /// Presses the session page's Report to Paizo and waits for the sheet. With a hardware keyboard, as the CI
    /// Macs' simulators have, the number pad is a popover and the first tap only closes it; with the keyboard on
    /// screen, the first tap opens the sheet.
    private func openReportFromThePage() {
        let report = app.buttons["sessionReportToPaizo"]
        scrollSession(to: report)
        report.tap()
        let submit = app.buttons["reportSubmit"]
        if !submit.waitForExistence(timeout: 2) && report.exists { report.tap() }
        XCTAssertTrue(submit.waitForExistence(timeout: 5), "The report sheet didn't open: \(app.debugDescription)")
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

    /// New player makes a person from a name, a character and a level picked from a menu (R14.12.2); a tap seats
    /// someone from People, who stays listed, marked seated (R14.12).
    private func seatANewPlayerAndOneFromPeople() {
        tap(app.buttons["whosHere"])
        type("Anna", into: placeholder("Player name"))
        type("Amiri", into: placeholder("Character name"))
        let menu = app.buttons["newPlayerLevel"]
        XCTAssertTrue(menu.waitForExistence(timeout: 5), "No level for the new player: \(app.debugDescription)")
        let level = (Int(menu.value as? String ?? "") ?? 0) + 1
        app.pickLevel(level, from: menu)
        tap(app.buttons["seatNewPlayer"])
        app.seatInWhosHere("Kyra")
        app.closeWhosHere()

        // On the page a seat's character is a menu, and its player the text under it.
        XCTAssertTrue(app.staticTexts["Anna"].firstMatch.waitForExistence(timeout: 5),
                      "Anna isn't seated: \(app.debugDescription)")
        for name in ["Amiri", "Kyra"] {
            XCTAssertTrue(app.seatCharacter(name).waitForExistence(timeout: 5),
                          "\(name) isn't seated: \(app.debugDescription)")
        }
        XCTAssertEqual(app.buttons["seatLevel.Amiri"].value as? String, "\(level)", "Anna's seat has another level")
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
        // Done Playing is offered only after the scenario's last encounter (R14.7.1), which this one may not be in
        // the demo; the test says so from the page either way.
        let notNow = app.alerts.buttons["Not Now"]
        if notNow.waitForExistence(timeout: 3) { notNow.tap() }

        XCTAssertTrue(app.buttons["whosHere"].waitForExistence(timeout: 10),
                      "End Combat didn't go back to the session: \(app.debugDescription)")
        // The row reads as one: "A: Ambush on the Docks · 16–18 CP, over".
        let over = app.staticTexts.matching(NSPredicate(format: "label ENDSWITH ', over'")).firstMatch
        scrollSession(to: over)
        XCTAssertTrue(over.exists, "The session doesn't list its finished fight: \(app.debugDescription)")
    }

    /// Done Playing opens Report to Paizo (R14.7). Save needs nothing filled in, keeps the new player's numbers
    /// typed there, and makes the session To report.
    private func donePlayingAndSave() {
        let done = app.buttons["donePlaying"]
        scrollSession(to: done)
        tap(done)
        let save = app.buttons["saveReport"]
        XCTAssertTrue(save.waitForExistence(timeout: 5), "Done Playing didn't open the report: \(app.debugDescription)")
        XCTAssertTrue(save.isEnabled, "Save is off: \(app.debugDescription)")
        XCTAssertFalse(app.buttons["reportSubmit"].isEnabled, "Report to Paizo is on without the new player's numbers")

        let societyID = app.textFields["reportSocietyID.Amiri"]
        app.scroll(to: societyID)
        type("234567", into: societyID)
        type("2001", into: app.textFields["reportCharacterNumber.Amiri"])
        pressUntilClosed(save)
        XCTAssertTrue(waitUntil { self.app.staticTexts["sessionRowStep"].firstMatch.label == "To report" },
                      "The session isn't To report: \(app.debugDescription)")
        XCTAssertFalse(app.buttons["donePlaying"].exists, "A session To report still offers Done Playing")
    }

    /// Report to Paizo opens the same sheet with what Save kept, and sends it (R14.24, R14.9). A reported session's
    /// Who's here? is off.
    private func reportToPaizo() {
        let report = app.buttons["sessionReportToPaizo"]
        scrollSession(to: report)
        tap(report)
        let submit = app.buttons["reportSubmit"]
        XCTAssertTrue(submit.waitForExistence(timeout: 5), "The report sheet didn't open: \(app.debugDescription)")
        XCTAssertTrue(waitUntil { submit.isEnabled }, "Save didn't keep the numbers: \(app.debugDescription)")
        let societyID = app.textFields["reportSocietyID.Amiri"]
        app.scroll(to: societyID)
        XCTAssertEqual(societyID.value as? String, "234567", "The sheet lost the Org Play ID Save kept")
        pressUntilClosed(submit)
        XCTAssertTrue(waitUntil { self.app.staticTexts["sessionRowStep"].firstMatch.label == "Reported" },
                      "The session's row doesn't read Reported: \(app.debugDescription)")
        let whosHere = app.buttons["whosHere"]
        XCTAssertTrue(whosHere.waitForExistence(timeout: 5), "The reported session's page is gone")
        XCTAssertFalse(whosHere.isEnabled, "A reported session's Who's here? is on")
    }

    // MARK: Helpers

    /// Swipes the session's page, not the event's list beside it, until the element is on screen.
    private func scrollSession(to element: XCUIElement) {
        let page = app.collectionViews.containing(.button, identifier: "whosHere").firstMatch
        for _ in 0..<8 where !(element.exists && element.isHittable) { page.swipeUp() }
    }

    /// Presses one of the report sheet's buttons and waits for the sheet to close. With a hardware keyboard, as the
    /// CI Macs' simulators have, the number pad is a popover and the first tap only closes it; with the keyboard on
    /// screen, the first tap presses the button.
    private func pressUntilClosed(_ button: XCUIElement) {
        button.tap()
        if !waitUntil(timeout: 2, { !button.exists }) && button.exists { button.tap() }
        XCTAssertTrue(waitUntil(timeout: 10) { !button.exists }, "The sheet stayed open: \(app.debugDescription)")
    }

    /// A Form field with a title shows it only as its placeholder.
    private func placeholder(_ text: String) -> XCUIElement {
        app.textFields.matching(NSPredicate(format: "placeholderValue == %@", text)).firstMatch
    }

    /// Asserts that a form's picker menu shows an entry, in its label or its value.
    private func assertMenu(_ menu: XCUIElement, shows entry: String, file: StaticString = #filePath,
                            line: UInt = #line) {
        let shows = { menu.label.contains(entry) || (menu.value as? String)?.contains(entry) == true }
        XCTAssertTrue(waitUntil { menu.exists && shows() },
                      "The menu doesn't show “\(entry)”: \(menu.exists ? menu.debugDescription : "no menu")",
                      file: file, line: line)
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
