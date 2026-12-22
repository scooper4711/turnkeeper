import XCTest

/// During a fight, a change to its encounter waits for the GM to agree to reset it. A list row's swipe can't wait,
/// since SwiftUI takes the row away at once, and the planner crashed when the data still had it (#378).
final class PlanDuringFightUITests: XCTestCase {
    /// The encounter's first creature, in view without scrolling: on an iPad a swipe up scrolls the campaign's list.
    private let creature = "Goblin Warrior"

    func testSwipeOffersNoDeleteDuringAFight() {
        let app = planningDuringAFight()
        let row = creatureRow(in: app)
        row.swipeLeft()
        XCTAssertFalse(app.buttons["Delete"].waitForExistence(timeout: 2), "A swipe during a fight offers Delete")
        XCTAssertTrue(row.exists)
    }

    func testContextMenuStillRemovesAfterReset() {
        let app = planningDuringAFight()
        let row = creatureRow(in: app)
        row.press(forDuration: 1.2)
        let remove = app.buttons["Remove from Encounter"]
        XCTAssertTrue(remove.waitForExistence(timeout: 5))
        remove.tap()
        let reset = app.buttons["Change and Reset"]
        XCTAssertTrue(reset.waitForExistence(timeout: 5))
        reset.tap()
        XCTAssertTrue(row.waitForNonExistence(timeout: 5), "The creature is still there after Change and Reset")
    }

    /// The creature's row: its name is part of the button that opens its card.
    private func creatureRow(in app: XCUIApplication) -> XCUIElement {
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", creature)).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10), "No \(creature) row: \(app.debugDescription)")
        sleep(1)
        return row
    }

    /// The demo's fight on the board, past its first turn, closed back to its encounter in the planner.
    private func planningDuringAFight() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["--demo", "board"]
        app.launch()
        let next = app.buttons["Next"]
        XCTAssertTrue(next.waitForExistence(timeout: 10))
        next.tap()
        if app.buttons["Got It"].waitForExistence(timeout: 3) { app.buttons["Got It"].tap() }
        app.buttons["Close"].tap()
        let encounter = app.buttons["A: Ambush on the Docks"].firstMatch
        if encounter.waitForExistence(timeout: 5) {
            encounter.tap()
        } else {
            app.staticTexts["A: Ambush on the Docks"].firstMatch.tap()
        }
        XCTAssertTrue(app.buttons["Resume"].waitForExistence(timeout: 5))
        return app
    }
}
