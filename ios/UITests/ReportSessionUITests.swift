import XCTest

/// Reports the demo scenario's session (R13). `--demo-report` gives the demo an Event ID and Org Play numbers; the
/// report runs on a stand-in for paizo.com, so nothing leaves the simulator.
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

    /// The stand-in asks to sign in and doesn't know the first player: both sheets come up in turn.
    func testSigningInAndSendingAnUnknownCharacterAnyway() {
        let submit = openReportSheet(["careful"])
        submit.tap()
        let email = app.textFields.matching(NSPredicate(format: "placeholderValue == 'Paizo email'")).firstMatch
        XCTAssertTrue(email.waitForExistence(timeout: 5), "No sign-in sheet: \(app.debugDescription)")
        email.tap()
        email.typeText("gm@example.com")
        let password = app.secureTextFields.firstMatch
        password.tap()
        password.typeText("not-a-real-password")
        app.buttons["Sign In and Submit"].tap()

        let anyway = app.buttons["Submit Anyway"]
        XCTAssertTrue(anyway.waitForExistence(timeout: 10), "No warning about the character: \(app.debugDescription)")
        XCTAssertTrue(app.staticTexts["Valeros"].exists, "The unknown character isn't named")
        anyway.tap()
        assertReported(submit)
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
        XCTAssertTrue(app.buttons["Slow track"].firstMatch.waitForExistence(timeout: 5),
                      "The players aren't listed: \(app.debugDescription)")
        XCTAssertTrue(waitUntil { submit.isEnabled }, "Submit is off: \(app.debugDescription)")
        return submit
    }

    private func assertReported(_ submit: XCUIElement) {
        XCTAssertTrue(waitUntil(timeout: 10) { !submit.exists }, "The sheet stayed open: \(app.debugDescription)")
        let reported = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Friday table, '")).firstMatch
        XCTAssertTrue(reported.waitForExistence(timeout: 5), "The table isn't marked reported: \(app.debugDescription)")
    }
}
