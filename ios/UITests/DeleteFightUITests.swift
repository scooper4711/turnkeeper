import XCTest

/// Deletes a fight started by mistake (R4.11d): from the board's menu, and from its row on the session's page. Each
/// asks first, and the encounter then starts again.
final class DeleteFightUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["--demo", "planner", "--demo-report"]
        app.launch()
    }

    func testARunningFightIsDeletedFromTheBoardAndFromTheSession() {
        tap(app.staticTexts["#7-99: The Goblin Docks"].firstMatch)
        tap(app.buttons["startSession"])
        startAFight()
        deleteFromTheBoard(answering: "Cancel")
        XCTAssertTrue(app.buttons["Next"].exists, "Cancel closed the board: \(app.debugDescription)")
        deleteFromTheBoard(answering: "Delete Fight")
        XCTAssertTrue(app.buttons["whosHere"].appears(within: 10), "The board stayed open: \(app.debugDescription)")
        XCTAssertFalse(app.buttons["Resume"].exists, "The deleted fight is still listed")

        startAFight()
        tap(app.buttons["Close"].firstMatch)
        let delete = app.buttons["Delete Fight"]
        scrollSession(to: delete)
        attachScreenshot("fight-row")
        tap(delete)
        answer("Delete Fight")
        XCTAssertTrue(waitUntil { !self.app.buttons["Resume"].exists }, "The row stayed: \(app.debugDescription)")
        XCTAssertFalse(app.buttons["Next"].exists, "The trash button resumed the fight")
    }

    /// Starts the first encounter from the session's grid and begins its combat.
    private func startAFight() {
        let cell = app.buttons["runFight.A: Ambush on the Docks.16–18 CP"]
        XCTAssertTrue(app.buttons["whosHere"].appears(within: 5), "No session: \(app.debugDescription)")
        scrollSession(to: cell)
        tap(cell)
        tap(app.buttons["Begin Combat"])
        let anyway = app.alerts.buttons["Begin Anyway"]
        if anyway.appears(within: 5) { anyway.tap() }
        if app.buttons["Got It"].appears(within: 3) { app.buttons["Got It"].tap() }
    }

    private func deleteFromTheBoard(answering title: String) {
        tap(app.buttons["Fight"])
        tap(app.buttons["Delete Fight…"])
        answer(title)
    }

    private func answer(_ title: String) {
        let alert = app.alerts["Delete this fight?"]
        XCTAssertTrue(alert.appears(within: 5), "Nothing asks first: \(app.debugDescription)")
        let running = NSPredicate(format: "label CONTAINS 'is still running'")
        XCTAssertTrue(alert.staticTexts.matching(running).firstMatch.exists,
                      "It doesn't say the fight is running: \(alert.debugDescription)")
        attachScreenshot("question-\(title)")
        alert.buttons[title].tap()
        XCTAssertTrue(waitUntil { !alert.exists }, "The question stayed open")
    }

    private func scrollSession(to element: XCUIElement) {
        let page = app.collectionViews.containing(.button, identifier: "whosHere").firstMatch
        element.bringIntoView { page.swipeUp() }
    }

    /// Kept with the run's result, to look at the layout after a run.
    private func attachScreenshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func tap(_ element: XCUIElement) {
        XCTAssertTrue(element.appears(within: 10), "Nothing to tap: \(element)")
        element.tap()
    }
}
