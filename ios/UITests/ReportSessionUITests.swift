import XCTest

/// Reports the demo scenario's session (R13). `--demo-report` gives the demo an Event ID and Org Play numbers; the
/// report runs on a stand-in for paizo.com, so nothing leaves the simulator. `signin` and `unknown` make the
/// stand-in ask to sign in and not know the first player.
final class ReportSessionUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    /// The line under Reported to Paizo names who was reported, in the stand-in's words for them (R13.12.2).
    func testReportingATableMarksItReported() {
        let submit = openReportSheet()
        submit.tap()
        assertReported(submit)
        for words in ["GM Demo GM (123456)", "Demo PC 1, Demo PC 2"] {
            let shown = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", words)).firstMatch
            XCTAssertTrue(shown.exists, "The line doesn't say “\(words)”: \(app.debugDescription)")
        }
    }

    /// The stand-in doesn't know the first player: the warning names them, and Submit Anyway reports the table.
    func testSendingAnUnknownCharacterAnyway() {
        let submit = openReportSheet(["unknown"])
        submit.tap()
        let anyway = app.buttons["Submit Anyway"]
        XCTAssertTrue(anyway.waitForExistence(timeout: 10), "No warning about the character: \(app.debugDescription)")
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
        let email = app.textFields.matching(NSPredicate(format: "placeholderValue == 'Paizo email'")).firstMatch
        XCTAssertTrue(email.waitForExistence(timeout: 10), "No sign-in sheet: \(app.debugDescription)")
        XCTAssertTrue(app.secureTextFields.firstMatch.exists, "No password field")
        let signIn = app.buttons["Sign In and Submit"]
        XCTAssertTrue(signIn.exists && !signIn.isEnabled, "Sign In is offered without an account")
        app.navigationBars["Sign In to Paizo"].buttons["Cancel"].tap()
        XCTAssertTrue(waitUntil { !email.exists && submit.isEnabled }, "Cancel didn't go back to the form")
        let reported = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Friday table, '")).firstMatch
        XCTAssertFalse(reported.exists, "A report was recorded without signing in")
    }

    /// What the GM enters is kept when the sheet closes without a report (R13.14): a changed GM is there when it
    /// opens again, the sheet says it isn't the event's default, and Start Over puts the default back.
    func testAChangedGMIsKeptWhenTheSheetCloses() {
        let submit = openReportSheet()
        XCTAssertEqual(app.staticTexts["reportGMNote"].label, "The event's default GM.")
        XCTAssertFalse(app.buttons["reportStartOver"].exists, "An untouched sheet says something is kept")
        gmField.tap()
        gmField.typeText("7")
        let changed = gmField.value as? String
        XCTAssertNotEqual(changed, "123456", "The GM's ID didn't take the digit")
        XCTAssertTrue(waitUntil { self.app.staticTexts["reportGMNote"].label.hasPrefix("Changed from the event's") },
                      "The sheet doesn't say the GM was changed: \(app.debugDescription)")
        cancelSheet(submit)

        pressReport()
        XCTAssertEqual(gmField.value as? String, changed, "The changed GM wasn't kept: \(app.debugDescription)")
        let startOver = app.buttons["reportStartOver"]
        XCTAssertTrue(startOver.exists, "Nothing says the entries are kept: \(app.debugDescription)")
        startOver.tap()
        XCTAssertTrue(waitUntil { self.gmField.value as? String == "123456" }, "Start Over kept the changed GM")
        XCTAssertTrue(waitUntil { !startOver.exists }, "Start Over is still offered")
    }

    /// An Org Play ID typed at full speed keeps every digit (#267): the field once put the echo of an earlier key
    /// back over the keys typed since, and "200001" became "2000".
    func testAnOrgPlayIDTypedQuicklyKeepsEveryDigit() {
        openReportSheet()
        // The deletes take out the default GM's whole ID; whatever they leave shows below.
        typeAtTheEnd(String(repeating: XCUIKeyboardKey.delete.rawValue, count: societyIDLength), into: gmField)
        gmField.typeText("200001")
        XCTAssertTrue(waitUntil { self.gmField.value as? String == "200001" },
                      "The GM's ID lost digits: \(String(describing: gmField.value))")
        XCTAssertFalse(waitUntil(timeout: 1) { self.gmField.value as? String != "200001" },
                       "A late echo changed the GM's ID: \(String(describing: gmField.value))")
    }

    /// Start Over pressed while the GM's ID still has the cursor shows the default GM there (#267): the field takes a
    /// change from outside even while it is being edited, so what is sent is what the form shows.
    func testStartOverWhileTypingShowsTheDefaultGM() {
        let submit = openReportSheet()
        typeAtTheEnd("7", into: gmField)
        XCTAssertTrue(waitUntil { self.gmField.value as? String == "1234567" }, "The GM's ID didn't take the digit")
        cancelSheet(submit)

        pressReport()
        typeAtTheEnd("8", into: gmField)
        XCTAssertTrue(waitUntil { self.gmField.value as? String == "12345678" }, "The GM's ID didn't take the digit")
        let startOver = app.buttons["reportStartOver"]
        startOver.tap()
        // With a hardware keyboard the first tap may only close the number pad's popover.
        if !waitUntil(timeout: 2, { !startOver.exists }) && startOver.exists { startOver.tap() }
        XCTAssertTrue(waitUntil { self.gmField.value as? String == "123456" },
                      "The field kept the typed ID: \(String(describing: gmField.value))")
    }

    /// A reported table's line can be removed (R13.12.1): the question says paizo.com keeps its session, and the
    /// table is then reported again without the question a second report gets.
    func testRemovingAReportedLineLetsTheTableBeReportedAgain() {
        let submit = openReportSheet()
        submit.tap()
        assertReported(submit)
        let line = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Friday table, '")).firstMatch
        line.swipeLeft()
        app.buttons["Remove"].firstMatch.tap()
        let question = app.alerts["Remove this line?"]
        XCTAssertTrue(question.waitForExistence(timeout: 5), "Removing didn't ask first: \(app.debugDescription)")
        let says = question.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "paizo.com isn't deleted"))
        XCTAssertTrue(says.firstMatch.exists, "The question doesn't say what stays on paizo.com")
        question.buttons["Remove"].tap()
        XCTAssertTrue(waitUntil { !line.exists }, "The line is still there: \(app.debugDescription)")

        pressReport().tap()
        assertReported(submit)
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

    /// The longest Org Play ID (SocietyNumber.organizedPlayIDLength).
    private let societyIDLength = 8

    /// The GM's Org Play ID in the sheet. A field with a prompt has only its placeholder to be found by.
    private var gmField: XCUIElement {
        app.textFields.matching(NSPredicate(format: "placeholderValue == 'Org Play ID'")).firstMatch
    }

    /// Opens the demo scenario's report sheet and returns its Submit button, ready to press.
    private func openReportSheet(_ arguments: [String] = []) -> XCUIElement {
        app.launchArguments = ["--demo", "planner", "--demo-report"] + arguments
        app.launch()
        let scenario = app.staticTexts["#7-99: The Goblin Docks"].firstMatch
        XCTAssertTrue(scenario.waitForExistence(timeout: 10))
        scenario.tap()
        return pressReport()
    }

    /// Presses Report to Paizo on the scenario's page and returns the sheet's Submit button, ready to press.
    @discardableResult
    private func pressReport() -> XCUIElement {
        let report = app.buttons["reportToPaizo"]
        XCTAssertTrue(report.waitForExistence(timeout: 5), "No Report to Paizo button: \(app.debugDescription)")
        report.tap()

        let submit = app.buttons["reportSubmit"]
        XCTAssertTrue(submit.waitForExistence(timeout: 5), "The report sheet didn't open: \(app.debugDescription)")
        // The players' rows are below the fold on an iPad, and a list only holds the rows in view.
        XCTAssertTrue(app.staticTexts["Game Master"].waitForExistence(timeout: 5),
                      "The form isn't shown: \(app.debugDescription)")
        XCTAssertTrue(waitUntil { submit.isEnabled }, "Submit is off: \(app.debugDescription)")
        return submit
    }

    private func assertReported(_ submit: XCUIElement) {
        XCTAssertTrue(waitUntil(timeout: 10) { !submit.exists }, "The sheet stayed open: \(app.debugDescription)")
        let reported = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Friday table, '")).firstMatch
        XCTAssertTrue(reported.waitForExistence(timeout: 5), "The table isn't marked reported: \(app.debugDescription)")
    }
}
