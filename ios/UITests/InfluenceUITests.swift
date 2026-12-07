import XCTest

/// Influence, against the demo dinner: Influence and Discover turns, revealing the best skill, the round limit.
final class InfluenceUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    private func launch(_ demo: String) {
        app.launchArguments = UITestLaunch.arguments + ["--demo", demo]
        app.launch()
    }

    func testInfluenceAndDiscover() {
        launch("influence")
        tap(app.buttons["outcome.Guildmistress Avra.success"])
        XCTAssertTrue(app.buttons["Guildmistress Avra 1/6"].waitForExistence(timeout: 5))

        // The second NPC's results are below the first card, in a grid drawn only once it is in view.
        let discover = app.buttons["discover.Brother Tomas.success"]
        app.scroll(to: discover)
        tap(discover)
        XCTAssertTrue(app.staticTexts["Reveal 1"].waitForExistence(timeout: 5))
        tap(app.buttons["discover.bestSkill"])
        let performance = app.buttons["DC 15 Performance"]
        XCTAssertTrue(performance.waitForExistence(timeout: 5))
        XCTAssertEqual(performance.value as? String, "Discovered")
        tap(app.buttons["Done"].firstMatch)
        XCTAssertTrue(app.staticTexts["Reveal 1"].waitForNonExistence(timeout: 5))
    }

    func testChangeRoundLimit() {
        launch("influence")
        tap(app.buttons["More"].firstMatch)
        tap(app.buttons["Change Round Limit…"])
        tap(app.steppers["roundLimit"].buttons.element(boundBy: 1))
        XCTAssertTrue(app.staticTexts["Rounds: 4"].waitForExistence(timeout: 5))
        tap(app.buttons["Done"].firstMatch)
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS 'of 4'")).firstMatch
            .waitForExistence(timeout: 5))
    }

    /// An influence encounter planned from scratch: an NPC from its stat block, then Run and Begin.
    func testPlanAnInfluence() {
        launch("planner")
        app.showCampaignList()
        tap(app.buttons["Add Encounter"].firstMatch)
        tap(app.buttons["Influence"])
        XCTAssertTrue(app.navigationBars["Influence B"].waitForExistence(timeout: 5))
        let add = app.buttons["Add NPC…"]
        app.scroll(to: add)
        tap(add)
        type("Harbormaster Lin", into: "Guildmistress Avra")
        type("DC 20 Diplomacy, DC 18 Performance", into: "DC 20 Diplomacy, DC 18 Performance")
        XCTAssertTrue(app.staticTexts["DC 18 Performance"].waitForExistence(timeout: 5))
        tap(app.buttons["Save"])
        tap(app.buttons["Run"])
        tap(app.buttons["Begin"])
        XCTAssertTrue(app.buttons["outcome.Harbormaster Lin.success"].waitForExistence(timeout: 5))
    }

    /// Types into the field that shows a prompt while it is empty.
    private func type(_ text: String, into prompt: String) {
        let field = app.descendants(matching: .any)
            .matching(NSPredicate(format: "placeholderValue == %@", prompt)).firstMatch
        // The NPC editor is long, and its rows are made only as they come into view.
        app.scroll(to: field)
        tap(field)
        field.typeText(text)
    }

    private func tap(_ element: XCUIElement) {
        XCTAssertTrue(element.waitForExistence(timeout: 10), "Nothing to tap: \(element)")
        element.tap()
    }
}
