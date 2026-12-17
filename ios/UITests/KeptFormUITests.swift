import XCTest

/// Keeps a session's paper reporting form (R14.28): Scan Form on the session's page, the form mark on its row, the
/// form beside Report to Paizo's fields, the form on the whole screen, and Remove. `--demo-form` adds Demo Form to
/// Scan Form, a drawn page that comes in as a scan does: the simulator has no camera, and the system's pickers
/// can't be driven. `--demo-report` gives the demo's event sessions to keep a form with. For an iPad, as the other
/// session tests: the session's row and its page are side by side.
final class KeptFormUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["--demo", "planner", "--demo-report", "--demo-form"]
        app.launch()
    }

    override func tearDownWithError() throws {
        XCUIDevice.shared.orientation = .portrait
    }

    func testAFormIsKeptShownBesideTheReportAndRemoved() {
        startSession()
        scanTheFirstPage()
        addAPage()
        seeTheFormBesideTheReport()
        openTheFormAndRemoveIt()
    }

    private func startSession() {
        tap(app.staticTexts["#7-99: The Goblin Docks"].firstMatch)
        tap(app.buttons["startSession"])
        XCTAssertTrue(app.buttons["whosHere"].waitForExistence(timeout: 5),
                      "Start Session didn't open the session: \(app.debugDescription)")
        XCTAssertFalse(rowMark.exists, "A session without a form has the form mark")
    }

    /// The first scan is kept without a question, and the session's row gets its form mark (R14.28.3).
    private func scanTheFirstPage() {
        scanTheDemoForm()
        XCTAssertTrue(waitUntil { self.keptPages.exists && self.keptPages.label.hasPrefix("1 page ·") },
                      "The page doesn't say one page is kept: \(app.debugDescription)")
        XCTAssertTrue(rowMark.waitForExistence(timeout: 5), "The row has no form mark: \(app.debugDescription)")
    }

    /// A second scan, from the kept form's ⋯ menu, asks Replace or Add Pages; Add Pages puts the new page after
    /// the kept one (R14.28.2).
    private func addAPage() {
        let actions = app.buttons["formActions"]
        scrollSession(to: actions)
        tap(actions)
        XCTAssertTrue(app.buttons["removeForm"].waitForExistence(timeout: 5),
                      "The form's menu has no Remove Form…: \(app.debugDescription)")
        tap(app.buttons["Demo Form"])
        let question = app.alerts["This session already has a form"]
        XCTAssertTrue(question.waitForExistence(timeout: 5), "The second scan didn't ask: \(app.debugDescription)")
        XCTAssertTrue(question.buttons["Replace"].exists, "The question doesn't offer Replace")
        attachScreenshot("Replace or Add Pages")
        question.buttons["Add Pages"].tap()
        XCTAssertTrue(waitUntil { self.keptPages.exists && self.keptPages.label.hasPrefix("2 pages ·") },
                      "The page doesn't say two pages are kept: \(app.debugDescription)")
    }

    /// Report to Paizo shows the kept form beside its fields on an iPad on its side, and Hide Form puts it away
    /// (R14.28.4).
    private func seeTheFormBesideTheReport() {
        XCUIDevice.shared.orientation = .landscapeLeft
        XCTAssertTrue(waitUntil { self.app.frame.width > self.app.frame.height }, "The iPad didn't turn")
        let report = app.buttons["sessionReportToPaizo"]
        scrollSession(to: report)
        tap(report)
        let submit = app.buttons["reportSubmit"]
        XCTAssertTrue(submit.waitForExistence(timeout: 5), "The report sheet didn't open: \(app.debugDescription)")
        let pages = app.descendants(matching: .any)["reportFormPages"]
        XCTAssertTrue(pages.waitForExistence(timeout: 5), "The report doesn't show the form: \(app.debugDescription)")
        let gm = app.staticTexts["reportGMNote"]
        XCTAssertTrue(gm.exists, "The report's fields are gone: \(app.debugDescription)")
        XCTAssertLessThanOrEqual(pages.frame.maxX, gm.frame.minX, "The form isn't beside the fields")
        attachScreenshot("The form beside the report")

        let menu = app.buttons["reportFormMenu"]
        XCTAssertTrue(menu.waitForExistence(timeout: 5), "No Form menu: \(app.debugDescription)")
        let cancel = app.navigationBars["Report to Paizo"].buttons["Cancel"]
        // Without its icon and title the plate shrinks to less than Cancel's (#366).
        XCTAssertGreaterThan(menu.frame.width, cancel.frame.width, "The Form menu's plate is empty")
        tap(menu)
        tap(app.buttons["Hide Form"])
        XCTAssertTrue(waitUntil { !pages.exists }, "Hide Form left the form showing: \(app.debugDescription)")
        tap(app.buttons["reportFormMenu"])
        tap(app.buttons["Show Form"])
        XCTAssertTrue(pages.waitForExistence(timeout: 5), "Show Form didn't bring the form back")

        app.navigationBars["Report to Paizo"].buttons["Cancel"].tap()
        XCTAssertTrue(waitUntil { !submit.exists }, "Cancel didn't close the report: \(app.debugDescription)")
        XCUIDevice.shared.orientation = .portrait
    }

    /// Open Form shows the pages on the whole screen with Share; Remove asks first, then the form, its mark and
    /// the viewer are gone and the session offers Scan Form again (R14.28.5).
    private func openTheFormAndRemoveIt() {
        let open = app.buttons["openForm"]
        scrollSession(to: open)
        tap(open)
        let pages = app.descendants(matching: .any)["keptFormPages"]
        XCTAssertTrue(pages.waitForExistence(timeout: 5), "Open Form didn't show the form: \(app.debugDescription)")
        XCTAssertTrue(app.buttons["shareForm"].exists, "The form can't be shared: \(app.debugDescription)")
        attachScreenshot("The form on the whole screen")
        tap(app.buttons["removeFormFromViewer"])
        let question = app.alerts["Remove this session's form?"]
        XCTAssertTrue(question.waitForExistence(timeout: 5), "Removing didn't ask first: \(app.debugDescription)")
        question.buttons["Remove Form"].tap()

        XCTAssertTrue(waitUntil { !pages.exists && !self.keptPages.exists },
                      "The form is still there: \(app.debugDescription)")
        XCTAssertFalse(rowMark.exists, "The row still has its form mark")
        let scan = app.buttons["scanForm"]
        scrollSession(to: scan)
        XCTAssertEqual(scan.label, "Scan Form")
    }

    // MARK: Helpers

    /// The form mark on the session's row in the event's list.
    private var rowMark: XCUIElement { app.images["sessionRowForm"] }

    /// "2 pages · Dec 12, 2026 at 2:05 PM" on the session's page.
    private var keptPages: XCUIElement { app.staticTexts["sessionFormPages"] }

    /// Scan Form on the session's page, then Demo Form.
    private func scanTheDemoForm() {
        let scan = app.buttons["scanForm"]
        scrollSession(to: scan)
        tap(scan)
        tap(app.buttons["Demo Form"])
    }

    /// Swipes the session's page, not the event's list beside it, until the element is on screen.
    private func scrollSession(to element: XCUIElement) {
        let page = app.collectionViews.containing(.button, identifier: "whosHere").firstMatch
        for _ in 0..<8 where !(element.exists && element.isHittable) { page.swipeUp() }
    }

    /// Kept with the run's result, to look at the layout after a run.
    private func attachScreenshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func tap(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.waitForExistence(timeout: 10), "No \(element): \(app.debugDescription)",
                      file: file, line: line)
        element.tap()
    }
}
