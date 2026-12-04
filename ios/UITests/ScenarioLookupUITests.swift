import XCTest

/// Looks a Society scenario up as its name is typed, in the demo's catalog, and picks the match (R12).
final class ScenarioLookupUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["--demo", "planner"]
        app.launch()
    }

    func testPickingAMatchSetsTheNameAndCode() {
        let scenario = app.staticTexts["#7-99: The Goblin Docks"].firstMatch
        XCTAssertTrue(scenario.waitForExistence(timeout: 10))
        scenario.tap()
        let field = app.textFields["Name"]
        XCTAssertTrue(field.waitForExistence(timeout: 5), app.debugDescription)
        let suggestion = app.buttons["scenarioSuggestion"]
        XCTAssertFalse(suggestion.waitForExistence(timeout: 2), "Opening a scenario searched its name")

        field.tap()
        let current = field.value as? String ?? ""
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: current.count) + "Lantern")
        XCTAssertTrue(suggestion.waitForExistence(timeout: 5), "No match was offered")
        app.buttons.matching(NSPredicate(format: "label CONTAINS 'Ashes of the Lantern Fair'")).firstMatch.tap()

        XCTAssertTrue(waitUntil { field.value as? String == "#7-98: Ashes of the Lantern Fair" },
                      "The pick didn't set the name: \(String(describing: field.value))")
        // The Clear button exists only while the scenario has a code or cover, and the demo's adventures have no cover.
        // A labeled row puts its label before each item's: "Code, Clear the code and cover, Clear", "Code, #7-98".
        let clear = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Clear the code and cover'")).firstMatch
        XCTAssertTrue(clear.waitForExistence(timeout: 5), "No code was stored: \(app.debugDescription)")
        let code = app.descendants(matching: .any).matching(NSPredicate(
            format: "identifier == 'scenarioCode' AND label CONTAINS '#7-98'")).firstMatch
        XCTAssertTrue(code.waitForExistence(timeout: 5), "The code isn't shown: \(app.debugDescription)")
        XCTAssertFalse(suggestion.exists, "The picked title searched again")
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "Looked up"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
