import XCTest

/// Research planned from scratch: a topic with a check and a finding, then Run opens its board without rounds.
final class ResearchPlanningUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = UITestLaunch.arguments + ["--demo", "planner"]
        app.launch()
    }

    func testPlanResearch() {
        app.showCampaignList()
        tap(app.buttons["Add Encounter"].firstMatch)
        tap(app.buttons["Research"])
        XCTAssertTrue(app.navigationBars["Research B"].waitForExistence(timeout: 5))
        let add = app.buttons["Add Topic…"]
        app.scroll(to: add)
        tap(add)
        type("Tide Tables", into: "Old Sea Charts")
        type("DC 15 Sailing Lore", into: "DC 17 Sailing Lore, DC 19 Society")
        XCTAssertTrue(app.staticTexts["DC 15 Sailing Lore"].waitForExistence(timeout: 5))
        tap(app.buttons["Save"])
        tap(app.buttons["Run"])
        XCTAssertTrue(app.buttons["outcome.Tide Tables.success"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["Begin"].exists)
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
