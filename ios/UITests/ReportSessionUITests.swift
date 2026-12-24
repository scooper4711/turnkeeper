import XCTest

/// Reports a session of the demo scenario from the scenario's page (R13, R14.25). `--demo-report` gives the demo an
/// Event ID and Org Play numbers and moves its table into People; each test starts a session there, seats the
/// table's players from People, and reports the session Run for picks. The report runs on a stand-in for
/// paizo.com, so nothing leaves the simulator. `signin` and `unknown` make the stand-in ask to sign in and not know
/// the first player.
final class ReportSessionUITests: XCTestCase {
    private var app: XCUIApplication!

    private static let scenarioName = "#7-99: The Goblin Docks"
    /// The demo table's players, Valeros first, whom the `unknown` stand-in doesn't know.
    private static let players = ["Valeros", "Ezren", "Kyra", "Merisiel"]

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    /// The line under Reported to Paizo names who was reported, in the stand-in's words for them (R13.12.2), and
    /// the page then runs for no session, which offers no report.
    func testReportingASessionMarksItReported() {
        let submit = openReportSheet()
        submit.tap()
        assertReported(submit)
        for words in ["GM Demo GM (123456)", "Demo PC 1, Demo PC 2"] {
            let shown = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", words)).firstMatch
            XCTAssertTrue(shown.exists, "The line doesn't say “\(words)”: \(app.debugDescription)")
        }
        XCTAssertFalse(app.buttons["reportToPaizo"].exists, "A trial run offers Report to Paizo")
    }

    /// The stand-in doesn't know the first player: the warning names them, and Submit Anyway reports the session.
    func testSendingAnUnknownCharacterAnyway() {
        let submit = openReportSheet(["unknown"])
        submit.tap()
        let anyway = app.buttons["Submit Anyway"]
        XCTAssertTrue(anyway.appears(within: 10), "No warning about the character: \(app.debugDescription)")
        XCTAssertTrue(app.staticTexts["Valeros"].exists, "The unknown character isn't named")
        anyway.tap()
        assertReported(submit)
    }

    /// The stand-in asks to sign in: the sheet for the Paizo account comes up, and Cancel goes back to the form.
    /// Nothing is typed into the password field: once it has the keyboard, XCUITest waits a minute before each
    /// step, and iOS offers to save the password afterward.
    func testSubmittingAsksForThePaizoAccount() {
        let submit = openReportSheet(["signin"])
        submit.tap()
        let email = app.textFields.matching(NSPredicate(format: "placeholderValue == 'Email Address'")).firstMatch
        XCTAssertTrue(email.appears(within: 10), "No sign-in sheet: \(app.debugDescription)")
        XCTAssertTrue(app.secureTextFields.firstMatch.exists, "No password field")
        let signIn = app.buttons["Sign In and Submit"]
        XCTAssertTrue(signIn.exists && !signIn.isEnabled, "Sign In is offered without an account")
        app.navigationBars["Sign In to Paizo Organized Play"].buttons["Cancel"].tap()
        XCTAssertTrue(waitUntil { !email.exists && submit.isEnabled }, "Cancel didn't go back to the form")
        XCTAssertFalse(reportedLine.exists, "A report was recorded without signing in")
    }

    /// What the GM changes in a session's sheet is kept on the session when the sheet closes (R14.24): another GM
    /// is there when it opens again, and the sheet says it isn't Me as GM (R14.8). A session has no Start Over:
    /// that is for a table's kept entries (R13.14).
    func testAChangedGMIsKeptWhenTheSheetCloses() {
        let submit = openReportSheet()
        XCTAssertEqual(app.staticTexts["reportGMNote"].label, "Me as GM.")
        chooseAnotherGM()
        gmField.tap()
        gmField.typeText("234567")
        let changed = gmField.value as? String
        XCTAssertEqual(changed, "234567", "The other GM's ID didn't take the digits")
        XCTAssertTrue(waitUntil { self.app.staticTexts["reportGMNote"].label.hasPrefix("Changed from Me as GM") },
                      "The sheet doesn't say the GM was changed: \(app.debugDescription)")
        cancelSheet(submit)

        pressReport()
        XCTAssertTrue(gmChoice.buttons["Another GM"].isSelected, "The sheet isn't Another GM again")
        XCTAssertEqual(gmField.value as? String, changed, "The changed GM wasn't kept: \(app.debugDescription)")
        XCTAssertFalse(app.buttons["reportStartOver"].exists, "A session's sheet offers Start Over")
    }

    /// An Org Play ID typed at full speed keeps every digit (#267): the field once put the echo of an earlier key
    /// back over the keys typed since, and "200001" became "2000".
    func testAnOrgPlayIDTypedQuicklyKeepsEveryDigit() {
        openReportSheet()
        chooseAnotherGM()
        // The deletes take out whatever the field starts with; whatever they leave shows below.
        typeAtTheEnd(String(repeating: XCUIKeyboardKey.delete.rawValue, count: societyIDLength), into: gmField)
        gmField.typeText("200001")
        XCTAssertTrue(waitUntil { self.gmField.value as? String == "200001" },
                      "The GM's ID lost digits: \(String(describing: gmField.value))")
        XCTAssertFalse(waitUntil(timeout: 1) { self.gmField.value as? String != "200001" },
                       "A late echo changed the GM's ID: \(String(describing: gmField.value))")
    }

    /// A reported session's line can be removed (R13.12.1, R14.23): the question says paizo.com keeps its session,
    /// and the session, Playing again, is reported again without the question a second report gets.
    func testRemovingAReportedLineLetsTheSessionBeReportedAgain() {
        let submit = openReportSheet()
        submit.tap()
        assertReported(submit)
        let line = reportedLine
        line.swipeLeft()
        app.buttons["Remove"].firstMatch.tap()
        let question = app.alerts["Remove this line?"]
        XCTAssertTrue(question.appears(within: 5), "Removing didn't ask first: \(app.debugDescription)")
        let says = question.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "paizo.com isn't deleted"))
        XCTAssertTrue(says.firstMatch.exists, "The question doesn't say what stays on paizo.com")
        question.buttons["Remove"].tap()
        XCTAssertTrue(waitUntil { !line.exists }, "The line is still there: \(app.debugDescription)")

        // The page went to the trial run when the session was reported: Run for picks the session again.
        runForTheSession()
        pressReport().tap()
        assertReported(submit)
    }

    // MARK: Helpers

    /// Starts a session of the demo scenario with the demo table's players, then opens its report sheet from the
    /// scenario's page, and returns its Report to Paizo button, ready to press. Before the session the page runs a
    /// trial, which offers no report.
    private func openReportSheet(_ arguments: [String] = []) -> XCUIElement {
        app.launchArguments = ["--demo", "planner", "--demo-report"] + arguments
        app.launch()
        openScenario()
        // Report to Paizo would come right under Run for, with it.
        XCTAssertTrue(app.buttons["runFor"].appears(within: 5), "No Run for: \(app.debugDescription)")
        XCTAssertFalse(app.buttons["reportToPaizo"].exists,
                       "A trial run offers Report to Paizo: \(app.debugDescription)")
        startSessionWithTheDemoTable()
        openScenario()
        return pressReport()
    }

    /// Selects the scenario in the event's list, not the page beside it, which can name it too.
    private func openScenario() {
        let list = app.collectionViews.containing(NSPredicate(format: "label == 'All People…'")).firstMatch
        let scenario = list.staticTexts[Self.scenarioName].firstMatch
        XCTAssertTrue(scenario.appears(within: 10), "No scenario in the list: \(app.debugDescription)")
        scenario.tap()
    }

    /// Start Session on the scenario's page, then Who's here? seats the demo table's players from People.
    private func startSessionWithTheDemoTable() {
        let start = app.buttons["startSession"]
        XCTAssertTrue(start.appears(within: 5), "No Start Session: \(app.debugDescription)")
        start.tap()
        let whosHere = app.buttons["whosHere"]
        XCTAssertTrue(whosHere.appears(within: 5), "Start Session didn't open the session")
        whosHere.tap()
        // Who's here? holds only the rows in view, and People come after New player and Table Buddy: each person
        // is scrolled to, and stays listed, marked seated.
        for name in Self.players { app.seatInWhosHere(name) }
        app.closeWhosHere()
    }

    /// Picks the session in the scenario page's Run for. Once reported it is done playing, so it reads
    /// "· To report" after its line is removed; a session's option is the one with a step after " · ", unlike the
    /// trial run's.
    private func runForTheSession() {
        let runFor = app.buttons["runFor"]
        XCTAssertTrue(runFor.appears(within: 5), "No Run for: \(app.debugDescription)")
        runFor.tap()
        let session = app.buttons.matching(NSPredicate(format: "label CONTAINS ' · '")).firstMatch
        XCTAssertTrue(session.appears(within: 5), "Run for doesn't offer the session")
        session.tap()
    }

    /// Cancels the report sheet after typing in a number field. With a hardware keyboard, as the CI Macs' simulators
    /// have, an iPad shows that field's number pad in a popover, and the first tap outside it only closes the
    /// popover; with the keyboard on screen, the first tap is Cancel.
    private func cancelSheet(_ submit: XCUIElement) {
        let cancel = app.navigationBars["Report to Paizo"].buttons["Cancel"]
        cancel.tap()
        if !waitUntil(timeout: 2, { !submit.exists }) && cancel.exists { cancel.tap() }
        XCTAssertTrue(waitUntil { !submit.exists }, "Cancel didn't close the sheet: \(app.debugDescription)")
    }

    /// Types into a field with the cursor at the end of what it holds: tapped at its end, not wherever its middle is.
    private func typeAtTheEnd(_ keys: String, into field: XCUIElement) {
        field.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
        field.typeText(keys)
    }

    /// Return in a field saves the sheet with a hardware keyboard (R14.7): the sheet closes, the session is
    /// To report, and nothing went to paizo.com. With the screen's keyboard Return only leaves the field,
    /// so the test needs the hardware keyboard and is skipped without it.
    func testReturnSavesWithAKeyboard() throws {
        try skipWithTheScreensKeyboard()
        openReportSheet()
        let field = app.textFields["reportSocietyID.Kyra"]
        app.scroll(to: field)
        field.tap()
        field.typeText("\n")
        XCTAssertTrue(waitUntil(timeout: 10) { !self.app.buttons["saveReport"].exists },
                      "Return didn't save and close the sheet: \(app.debugDescription)")
        XCTAssertTrue(waitUntil { self.app.staticTexts["sessionRowStep"].firstMatch.label == "To report" },
                      "The session isn't To report: \(app.debugDescription)")
    }

    /// Skips the test when a number field brings up the screen's keyboard, on My Card in People, before the long way
    /// to the report sheet. With a hardware keyboard the number pad shows too, as a popover narrower than the screen.
    private func skipWithTheScreensKeyboard() throws {
        app.launchArguments = ["--demo", "planner"]
        app.launch()
        app.openPeopleFromTheEvent()
        let myCard = app.descendants(matching: .any).matching(identifier: "myCard").firstMatch
        XCTAssertTrue(myCard.appears(within: 5), "People has no My Card: \(app.debugDescription)")
        myCard.tap()
        let number = app.textFields["personSocietyID"].firstMatch
        XCTAssertTrue(number.appears(within: 5), "My Card has no Org Play ID: \(app.debugDescription)")
        number.tap()
        let keyboard = app.keyboards.firstMatch
        if keyboard.appears(within: 5), keyboard.frame.width > app.windows.firstMatch.frame.width * 0.8 {
            throw XCTSkip("Return saves only with a hardware keyboard, and this simulator shows the screen's. "
                          + "The CI Macs' do too, so CI doesn't prove that Return saves (#408).")
        }
    }

    /// The longest Org Play ID (SocietyNumber.organizedPlayIDLength).
    private let societyIDLength = 8

    /// The other GM's Org Play ID in the sheet, there once Another GM is chosen.
    private var gmField: XCUIElement { app.textFields["reportGMSocietyID"] }

    /// The sheet's choice of GM, Me or Another GM (R14.8).
    private var gmChoice: XCUIElement { app.choice("reportGMChoice") }

    /// Chooses Another GM in the sheet and waits for its Org Play ID field.
    private func chooseAnotherGM() {
        let another = gmChoice.buttons["Another GM"]
        XCTAssertTrue(another.appears(within: 5), "No GM choice in the sheet: \(app.debugDescription)")
        another.tap()
        XCTAssertTrue(gmField.appears(within: 5), "Another GM has no Org Play ID field")
    }

    /// The reported session's line under Reported to Paizo, found by its GM: its first line, the session's day and
    /// scenario, is also the session's row in the event's list.
    private var reportedLine: XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Demo GM (123456)'")).firstMatch
    }

    /// Presses Report to Paizo on the scenario's page and returns the sheet's Report to Paizo button, ready to press.
    @discardableResult
    private func pressReport() -> XCUIElement {
        let report = app.buttons["reportToPaizo"]
        XCTAssertTrue(report.appears(within: 5), "No Report to Paizo button: \(app.debugDescription)")
        report.tap()

        let submit = app.buttons["reportSubmit"]
        XCTAssertTrue(submit.appears(within: 5), "The report sheet didn't open: \(app.debugDescription)")
        // The players' rows are below the fold on an iPad, and a list only holds the rows in view.
        XCTAssertTrue(app.staticTexts["Game Master"].appears(within: 5),
                      "The form isn't shown: \(app.debugDescription)")
        XCTAssertTrue(waitUntil { submit.isEnabled }, "Submit is off: \(app.debugDescription)")
        return submit
    }

    private func assertReported(_ submit: XCUIElement) {
        XCTAssertTrue(waitUntil(timeout: 10) { !submit.exists }, "The sheet stayed open: \(app.debugDescription)")
        XCTAssertTrue(reportedLine.appears(within: 5),
                      "The session isn't marked reported: \(app.debugDescription)")
    }
}
