import XCTest

/// Looks a Society scenario up as its name is typed, in the demo's catalog, and picks the match (R12).
final class ScenarioLookupUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    func testPickingAMatchSetsTheNameAndLevels() {
        openScenario()
        XCTAssertFalse(app.otherElements["scenarioCoverBeside"].exists, "A scenario without a cover has plain rows")
        pickAMatch(keeping: "Looked up")
    }

    /// With a cover, on a page wide enough, the fields stand beside it (R12.4.1) and work as they do in rows: found
    /// by the same names, with the matches listed under the Name.
    func testTheFieldsBesideACoverLookUpTheSame() throws {
        try XCTSkipIf(TestDevice.isPhone, "An iPhone's page is too narrow for the cover beside the fields, on its side "
                      + "too: the cover is above them.")
        // An iPad on its side has the room; upright, its page is too narrow and the cover is above the fields.
        XCUIDevice.shared.orientation = .landscapeLeft
        openScenario(["--demo-cover"])
        let beside = app.otherElements["scenarioCoverBeside"]
        XCTAssertTrue(beside.appears(within: 5), "The cover isn't beside the fields: \(app.debugDescription)")
        let name = app.textFields["Name"]
        XCTAssertGreaterThan(name.frame.minX, beside.frame.minX + 150, "The Name isn't at the cover's right")
        keepScreenshot("Cover beside the fields")
        pickAMatch(keeping: "Looked up beside a cover")
    }

    private func openScenario(_ arguments: [String] = []) {
        app.launchArguments = ["--demo", "planner"] + arguments
        app.launch()
        app.openDemoScenario()
    }

    /// Types part of a title into the Name, picks the match offered under it, and checks what the pick filled in.
    private func pickAMatch(keeping screenshot: String) {
        let field = app.textFields["Name"]
        XCTAssertTrue(field.appears(within: 5), app.debugDescription)
        let suggestion = app.buttons["scenarioSuggestion"]
        XCTAssertFalse(suggestion.waitForExistence(timeout: 2), "Opening a scenario searched its name")

        field.tap()
        let current = field.value as? String ?? ""
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: current.count) + "Lantern")
        // A slow simulator is still at the deletes when typeText is back, at up to 3 seconds for each, and the search
        // starts after the last letter.
        XCTAssertTrue(waitUntil(timeout: 120) { field.value as? String == "Lantern" },
                      "The Name isn't what was typed: \(String(describing: field.value))")
        XCTAssertTrue(suggestion.appears(within: 20), "No match was offered")
        XCTAssertGreaterThan(suggestion.firstMatch.frame.minY, field.frame.minY, "The matches aren't under the Name")
        app.buttons.matching(NSPredicate(format: "label CONTAINS 'Ashes of the Lantern Fair'")).firstMatch.tap()

        XCTAssertTrue(waitUntil { field.value as? String == "#7-98: Ashes of the Lantern Fair" },
                      "The pick didn't set the name: \(String(describing: field.value))")
        // By its prompt: on iOS a field with a prompt has no "Levels" label (#202), only the placeholder.
        let levels = app.textFields.matching(NSPredicate(format: "placeholderValue == '1–4'")).firstMatch
        XCTAssertTrue(waitUntil { levels.value as? String == "3–6" },
                      "The pick didn't fill in the levels: \(app.debugDescription)")
        XCTAssertFalse(waitUntil(timeout: 2) { suggestion.exists }, "The picked title searched again")
        keepScreenshot(screenshot)
    }

    private func keepScreenshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    override func tearDown() {
        XCUIDevice.shared.orientation = .portrait
    }
}
