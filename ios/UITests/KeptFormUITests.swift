import XCTest

/// Keeps a session's paper reporting form (R14.28): Scan Form on the session's page, the form mark on its row, the
/// form beside Report to Paizo's fields, the form on the whole screen, and Remove. `--demo-form` adds Demo Form to
/// Scan Form, a drawn page that comes in as a scan does: the simulator has no camera, and the system's pickers
/// can't be driven. `--demo-report` gives the demo's event sessions to keep a form with. On an iPad the
/// session's row and its page are side by side; on an iPhone the row is behind Back.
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
        app.startDemoSession()
        app.lookInTheEventList {
            XCTAssertFalse(rowMark.exists, "A session without a form has the form mark")
        }
    }

    /// The first scan is kept without a question, and the session's row gets its form mark (R14.28.3).
    private func scanTheFirstPage() {
        scanTheDemoForm()
        XCTAssertTrue(waitUntil { self.keptPages.exists && self.keptPages.label.hasPrefix("1 page ·") },
                      "The page doesn't say one page is kept: \(app.debugDescription)")
        app.lookInTheEventList {
            XCTAssertTrue(rowMark.appears(within: 5), "The row has no form mark: \(app.debugDescription)")
        }
    }

    /// A second scan, from the kept form's ⋯ menu, asks Replace or Add Pages; Add Pages puts the new page after
    /// the kept one (R14.28.2).
    private func addAPage() {
        let actions = app.buttons["formActions"]
        app.scrollSession(to: actions)
        tap(actions)
        XCTAssertTrue(app.buttons["removeForm"].appears(within: 5),
                      "The form's menu has no Remove Form…: \(app.debugDescription)")
        tap(app.buttons["Demo Form"])
        let question = app.alerts["This session already has a form"]
        XCTAssertTrue(question.appears(within: 5), "The second scan didn't ask: \(app.debugDescription)")
        XCTAssertTrue(question.buttons["Replace"].exists, "The question doesn't offer Replace")
        attachScreenshot("Replace or Add Pages")
        question.buttons["Add Pages"].tap()
        XCTAssertTrue(waitUntil { self.keptPages.exists && self.keptPages.label.hasPrefix("2 pages ·") },
                      "The page doesn't say two pages are kept: \(app.debugDescription)")
    }

    /// Report to Paizo shows the kept form beside its fields on an iPad on its side and above them on an iPhone, and
    /// Hide Form puts it away (R14.28.4).
    private func seeTheFormBesideTheReport() {
        if !TestDevice.isPhone {
            XCUIDevice.shared.orientation = .landscapeLeft
            XCTAssertTrue(waitUntil { self.app.frame.width > self.app.frame.height }, "The iPad didn't turn")
        }
        let report = app.buttons["sessionReportToPaizo"]
        app.scrollSession(to: report)
        tap(report)
        let submit = app.buttons["reportSubmit"]
        XCTAssertTrue(submit.appears(within: 5), "The report sheet didn't open: \(app.debugDescription)")
        let pages = app.descendants(matching: .any)["reportFormPages"]
        XCTAssertTrue(pages.appears(within: 5), "The report doesn't show the form: \(app.debugDescription)")
        let gm = app.staticTexts["reportGMNote"]
        XCTAssertTrue(gm.exists, "The report's fields are gone: \(app.debugDescription)")
        if TestDevice.isPhone {
            XCTAssertLessThanOrEqual(pages.frame.maxY, gm.frame.minY, "The form isn't above the fields")
        } else {
            XCTAssertLessThanOrEqual(pages.frame.maxX, gm.frame.minX, "The form isn't beside the fields")
        }
        attachScreenshot("The form beside the report")

        hideTheFormAndShowItAgain(pages)
        app.navigationBars["Report to Paizo"].buttons["Cancel"].tap()
        XCTAssertTrue(waitUntil { !submit.exists }, "Cancel didn't close the report: \(app.debugDescription)")
        XCUIDevice.shared.orientation = .portrait
    }

    /// Hide Form and Show Form in the report's Form menu.
    private func hideTheFormAndShowItAgain(_ pages: XCUIElement) {
        let menu = app.buttons["reportFormMenu"]
        XCTAssertTrue(menu.appears(within: 5), "No Form menu: \(app.debugDescription)")
        let cancel = app.navigationBars["Report to Paizo"].buttons["Cancel"]
        // Without its icon and title the plate shrinks to less than Cancel's (#366).
        XCTAssertGreaterThan(menu.frame.width, cancel.frame.width, "The Form menu's plate is empty")
        tap(menu)
        tap(app.buttons["Hide Form"])
        XCTAssertTrue(waitUntil { !pages.exists }, "Hide Form left the form showing: \(app.debugDescription)")
        tap(app.buttons["reportFormMenu"])
        tap(app.buttons["Show Form"])
        XCTAssertTrue(pages.appears(within: 5), "Show Form didn't bring the form back")
    }

    /// Open Form shows the pages on the whole screen with Share; Remove asks first, then the form, its mark and
    /// the viewer are gone and the session offers Scan Form again (R14.28.5).
    private func openTheFormAndRemoveIt() {
        let open = app.buttons["openForm"]
        app.scrollSession(to: open)
        tap(open)
        let pages = app.descendants(matching: .any)["keptFormPages"]
        XCTAssertTrue(pages.appears(within: 5), "Open Form didn't show the form: \(app.debugDescription)")
        XCTAssertTrue(app.buttons["shareForm"].exists, "The form can't be shared: \(app.debugDescription)")
        attachScreenshot("The form on the whole screen")
        tap(app.buttons["removeFormFromViewer"])
        let question = app.alerts["Remove this session's form?"]
        XCTAssertTrue(question.appears(within: 5), "Removing didn't ask first: \(app.debugDescription)")
        question.buttons["Remove Form"].tap()

        XCTAssertTrue(waitUntil { !pages.exists && !self.keptPages.exists },
                      "The form is still there: \(app.debugDescription)")
        app.lookInTheEventList {
            XCTAssertFalse(rowMark.exists, "The row still has its form mark")
        }
        let scan = app.buttons["scanForm"]
        app.scrollSession(to: scan)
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
        app.scrollSession(to: scan)
        tap(scan)
        tap(app.buttons["Demo Form"])
    }

    /// Kept with the run's result, to look at the layout after a run.
    private func attachScreenshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func tap(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.appears(within: 10), "No \(element): \(app.debugDescription)",
                      file: file, line: line)
        element.tap()
    }
}
