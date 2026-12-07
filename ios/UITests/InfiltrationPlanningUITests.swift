import XCTest

/// An infiltration planned from scratch: an objective and an obstacle, then Run and Begin put a player on it.
final class InfiltrationPlanningUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = UITestLaunch.arguments + ["--demo", "planner"]
        app.launch()
    }

    func testPlanAnInfiltration() {
        app.showCampaignList()
        tap(app.buttons["Add Encounter"].firstMatch)
        tap(app.buttons["Infiltration"])
        XCTAssertTrue(app.navigationBars["Infiltration B"].waitForExistence(timeout: 5))
        let addObjective = app.buttons["Add Objective"]
        app.scroll(to: addObjective)
        tap(addObjective)
        let add = app.buttons["Add Obstacle…"]
        app.scroll(to: add)
        tap(add)
        type("Back Gate", into: "Crowded Pier")
        type("DC 17 Thievery", into: "DC 15 Athletics to climb over, DC 17 Society")
        tap(app.buttons["Save"])
        tap(app.buttons["Run"])
        tap(app.buttons["Begin"])
        XCTAssertTrue(app.buttons["outcome.Back Gate.success"].waitForExistence(timeout: 10))
    }

    /// Types into the field that shows a prompt while it is empty.
    private func type(_ text: String, into prompt: String) {
        let field = app.descendants(matching: .any)
            .matching(NSPredicate(format: "placeholderValue == %@", prompt)).firstMatch
        app.scroll(to: field)
        tap(field)
        field.typeText(text)
    }

    private func tap(_ element: XCUIElement) {
        XCTAssertTrue(element.waitForExistence(timeout: 10), "Nothing to tap: \(element)")
        element.tap()
    }
}
