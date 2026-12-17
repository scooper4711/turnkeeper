import XCTest

/// The date chip opens a whole calendar, on a session's page and in the report sheet (#364): the popover once shrank
/// it to one weekday's column, so most days couldn't be picked.
final class SessionDateUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["--demo", "planner", "--demo-report"]
        app.launch()
    }

    func testTheDateChipOpensAWholeCalendar() {
        app.showCampaignList()
        tap(app.staticTexts["#7-99: The Goblin Docks"].firstMatch)
        let start = app.buttons["startSession"]
        app.scrollOnPhone(to: start)
        tap(start)
        assertAWholeCalendarOpens(from: app.buttons["sessionStartsAt"], named: "session")

        let report = app.buttons["sessionReportToPaizo"]
        app.scroll(to: report)
        tap(report)
        XCTAssertTrue(app.buttons["reportSubmit"].waitForExistence(timeout: 5),
                      "The report sheet didn't open: \(app.debugDescription)")
        // The session page's chip, behind the sheet on an iPad, is a Date too.
        let isTheReports = NSPredicate(format: "label == 'Date' AND identifier != 'sessionStartsAt'")
        assertAWholeCalendarOpens(from: app.buttons.matching(isTheReports).firstMatch, named: "report")
    }

    // MARK: Helpers

    private func assertAWholeCalendarOpens(from chip: XCUIElement, named name: String,
                                           file: StaticString = #filePath, line: UInt = #line) {
        tap(chip, file: file, line: line)
        let calendar = app.datePickers.firstMatch
        XCTAssertTrue(calendar.waitForExistence(timeout: 5), "No calendar for the \(name)", file: file, line: line)
        let picture = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        picture.name = "calendar-\(name)"
        picture.lifetime = .keepAlways
        add(picture)
        XCTAssertGreaterThan(calendar.frame.width, 250, "The \(name)'s calendar is cut short", file: file, line: line)
        // A tap outside closes the popover.
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.98)).tap()
        XCTAssertTrue(waitUntil { !calendar.exists }, "The \(name)'s calendar stays open", file: file, line: line)
    }

    private func tap(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.waitForExistence(timeout: 10), "Not found: \(element)", file: file, line: line)
        element.tap()
    }
}
