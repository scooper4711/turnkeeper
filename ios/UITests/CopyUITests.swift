import XCTest

/// Copying prepared things to another place from the planner's menus (R3.5f, R3.5g).
final class CopyUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    /// Copy To in a handout's menu puts a copy under another scenario and leaves the original (R3.5f).
    func testHandoutCopiedToAnotherScenario() {
        app.launchArguments = ["--demo", "planner", "--demo-campaigns"]
        app.launch()
        app.showCampaignList()
        let add = app.buttons["Add Handout"].firstMatch
        XCTAssertTrue(add.waitForExistence(timeout: 10))
        add.tap()
        app.showCampaignList()
        let handouts = app.cells.staticTexts.matching(NSPredicate(format: "label == 'Handout 1'"))
        XCTAssertTrue(handouts.firstMatch.waitForExistence(timeout: 5))
        XCTAssertEqual(handouts.count, 1)

        handouts.firstMatch.press(forDuration: 1)
        let copyTo = app.buttons["Copy To"]
        XCTAssertTrue(copyTo.waitForExistence(timeout: 5), "A handout's menu doesn't offer Copy To")
        copyTo.tap()
        let lanterns = app.buttons["#7-98: Lanterns over Absalom"]
        XCTAssertTrue(lanterns.waitForExistence(timeout: 5), "The other scenario isn't offered")
        XCTAssertFalse(app.buttons["Thursday Crew"].exists, "A campaign of the other game is offered")
        XCTAssertFalse(app.buttons["#7-99: The Goblin Docks"].exists, "The handout's own scenario is offered")
        lanterns.tap()

        XCTAssertTrue(waitUntil(timeout: 5) { handouts.count == 2 }, "No copy under the other scenario")
    }

    /// Copy To in a scenario's menu offers the other campaigns of the same game, and the copy is there with its
    /// encounters (R3.5g).
    func testScenarioCopiedToAnotherCampaign() {
        app.launchArguments = ["--demo", "planner", "--demo-campaigns"]
        app.launch()
        app.showCampaignList()
        let scenario = app.cells.staticTexts["#7-98: Lanterns over Absalom"].firstMatch
        app.scroll(to: scenario)
        scenario.press(forDuration: 1)
        let copyTo = app.buttons["Copy To"]
        XCTAssertTrue(copyTo.waitForExistence(timeout: 5), "A scenario's menu doesn't offer Copy To")
        copyTo.tap()
        let home = app.buttons["Saturday Home Game"]
        XCTAssertTrue(home.waitForExistence(timeout: 5), "The other campaign isn't offered")
        XCTAssertFalse(app.buttons["Thursday Crew"].exists, "A campaign of the other game is offered")
        home.tap()

        let campaign = app.cells.staticTexts["Saturday Home Game"].firstMatch
        app.reveal(campaign)
        campaign.tap()
        // The original has an encounter of the same name, so its list has to be gone before the copy's counts.
        let original = app.cells.staticTexts["#7-99: The Goblin Docks"]
        XCTAssertTrue(waitUntil(timeout: 10) { !original.exists },
                      "The other campaign didn't open: \(app.debugDescription)")
        XCTAssertTrue(app.cells.staticTexts["A: The Lamplighters' Guild"].firstMatch.waitForExistence(timeout: 5),
                      "The copy or its encounter isn't in the other campaign")
    }
}
