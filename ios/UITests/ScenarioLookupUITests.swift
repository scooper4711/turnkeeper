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

    func testPickingAMatchSetsTheNameAndLevels() {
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
        // By its prompt: on iOS a field with a prompt has no "Levels" label (#202), only the placeholder.
        let levels = app.textFields.matching(NSPredicate(format: "placeholderValue == '1–4'")).firstMatch
        XCTAssertTrue(waitUntil { levels.value as? String == "3–6" },
                      "The pick didn't fill in the levels: \(app.debugDescription)")
        XCTAssertFalse(waitUntil(timeout: 2) { suggestion.exists }, "The picked title searched again")
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "Looked up"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
