import XCTest

/// The GM's own order of the campaigns in the sidebar (R3.2c). The demo's library isn't saved, so that the order is
/// still there after a relaunch is a unit test's to show (`CampaignOrderTests`).
final class CampaignOrderUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        // After a row's context menu the test would wait two minutes for animations to end (#235).
        app.launchArguments = ["--demo", "planner", "--demo-campaigns", "-UITestNoAnimations"]
        app.launch()
        app.reveal(home)
        XCTAssertTrue(home.appears(within: 5), "The sidebar has no second campaign: \(app.debugDescription)")
        XCTAssertLessThan(society.frame.minY, home.frame.minY, "The campaigns aren't by name at first")
    }

    /// The menu offers only the ways a campaign can go, and what it does can be taken back the same way.
    func testMovingACampaignFromItsMenu() {
        society.press(forDuration: 1.2)
        XCTAssertTrue(moveDown.waitForExistence(timeout: 5), "No Move Down: \(app.debugDescription)")
        XCTAssertFalse(moveUp.exists, "The first campaign offers Move Up")
        moveDown.tap()
        XCTAssertTrue(waitUntil { self.home.frame.minY < self.society.frame.minY }, "Move Down moved nothing")
        XCTAssertLessThan(society.frame.minY, starfinder.frame.minY, "The campaign left its game's group")

        society.press(forDuration: 1.2)
        XCTAssertTrue(moveUp.waitForExistence(timeout: 5), "No Move Up: \(app.debugDescription)")
        XCTAssertFalse(moveDown.exists, "The last campaign of its game offers Move Down")
        moveUp.tap()
        XCTAssertTrue(waitUntil { self.society.frame.minY < self.home.frame.minY }, "Move Up moved nothing")
    }

    /// Slowly, and up onto the first row: a short quick drag lifts the row and drops it where it was, and below the
    /// last row is the gap before the next game, where the list takes nothing. Held longer, the row opens its menu.
    func testDraggingACampaign() {
        let top = society.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1))
        home.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 0.6, thenDragTo: top, withVelocity: XCUIGestureVelocity(40), thenHoldForDuration: 1)
        XCTAssertTrue(waitUntil { self.home.frame.minY < self.society.frame.minY }, "The drag moved nothing")
        XCTAssertLessThan(society.frame.minY, starfinder.frame.minY, "The campaign left its game's group")
    }

    /// Rows only: on an iPad the selected campaign's name is also the title beside the sidebar.
    private var society: XCUIElement { app.cells.staticTexts["Demo: PFS Season 7"].firstMatch }
    private var home: XCUIElement { app.cells.staticTexts["Saturday Home Game"].firstMatch }
    private var starfinder: XCUIElement { app.cells.staticTexts["Drift Run"].firstMatch }
    private var moveUp: XCUIElement { app.buttons["Move Up"].firstMatch }
    private var moveDown: XCUIElement { app.buttons["Move Down"].firstMatch }
}
