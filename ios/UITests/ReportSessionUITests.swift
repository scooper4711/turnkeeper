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

    func testReportingATableMarksItReported() {
        let submit = openReportSheet()
        submit.tap()
        assertReported(submit)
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

    /// Opens the demo scenario's report sheet and returns its Submit button, ready to press.
    private func openReportSheet(_ arguments: [String] = []) -> XCUIElement {
        app.launchArguments = ["--demo", "planner", "--demo-report"] + arguments
        app.launch()
        let scenario = app.staticTexts["#7-99: The Goblin Docks"].firstMatch
        XCTAssertTrue(scenario.waitForExistence(timeout: 10))
        scenario.tap()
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
