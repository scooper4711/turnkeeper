import XCTest

/// Research, against the demo archive: no rounds, a topic's points and what they uncover.
final class ResearchUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = UITestLaunch.arguments + ["--demo", "research"]
        app.launch()
    }

    func testStudyTopics() {
        let study = app.buttons["outcome.Old Sea Charts.criticalSuccess"]
        XCTAssertTrue(study.waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["Next Round"].exists)
        XCTAssertFalse(app.buttons["Begin"].exists)

        study.tap()
        // Reaching a finding tells the GM what the players learn.
        XCTAssertTrue(app.staticTexts["Old Sea Charts: 2"].waitForExistence(timeout: 5))
        app.buttons["Got It"].tap()
        XCTAssertTrue(app.buttons["Old Sea Charts 2/6"].waitForExistence(timeout: 5))
        let finding = app.staticTexts["2 RP: The smugglers use the old north channel."]
        XCTAssertEqual(finding.value as? String, "Uncovered")
        XCTAssertEqual(app.staticTexts["5 RP: A sea cave opens under the lighthouse at low tide."].value as? String,
                       "Not yet")

        // The same player studies again: research has no rounds.
        study.tap()
        XCTAssertTrue(app.buttons["Old Sea Charts 4/6"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["4 Research Points · 1 hour a check"].exists)
    }
}
