import XCTest

/// Running a Victory Points encounter on its board, against the demo.
final class SubsystemUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["--demo", "victory-points"]
        app.launch()
    }

    func testTurnsRoundsAndUndo() {
        succeed(times: 2)
        XCTAssertTrue(app.buttons["Victory Points 2/5"].waitForExistence(timeout: 5))
        XCTAssertEqual(participant("Valeros").value as? String, "Has acted")
        XCTAssertEqual(participant("Ezren").value as? String, "Has acted")
        XCTAssertEqual(participant("Kyra").value as? String, "Selected")

        endRoundEarly(expecting: "Kyra and Merisiel haven't acted yet.")
        XCTAssertTrue(round(2).waitForExistence(timeout: 5))
        app.buttons["Undo"].tap()
        XCTAssertTrue(round(1).waitForExistence(timeout: 5))
        XCTAssertEqual(participant("Ezren").value as? String, "Has acted")
    }

    func testThresholdAndEnding() {
        succeed(times: 2)
        endRoundEarly(expecting: "Kyra and Merisiel haven't acted yet.")
        XCTAssertTrue(round(2).waitForExistence(timeout: 5))

        succeed(times: 1)
        XCTAssertTrue(app.staticTexts["Victory Points: 3"].waitForExistence(timeout: 5))
        app.buttons["Got It"].tap()

        succeed(times: 2)
        XCTAssertTrue(app.staticTexts["The end point is reached"].waitForExistence(timeout: 5))
        app.buttons["End"].tap()
        // The scenario's page, which names the encounter in a cell on one device and in the sidebar too on another.
        let encounter = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS 'Harbormaster Round'")).firstMatch
        XCTAssertTrue(encounter.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Next Round"].waitForNonExistence(timeout: 5))
    }

    /// Successes against the first obstacle, each by the next player.
    private func succeed(times: Int) {
        let success = app.buttons["outcome.The Missing Ledger Page.success"]
        XCTAssertTrue(success.waitForExistence(timeout: 10))
        for _ in 0..<times { success.tap() }
    }

    private func endRoundEarly(expecting warning: String) {
        app.buttons["Next Round"].tap()
        XCTAssertTrue(app.staticTexts[warning].waitForExistence(timeout: 5))
        app.buttons["Next Round Anyway"].tap()
    }

    /// A player's button, in the column on an iPad or the row on a phone.
    private func participant(_ name: String) -> XCUIElement {
        app.buttons["participant.\(name)"]
    }

    private func round(_ number: Int) -> XCUIElement {
        app.staticTexts.containing(NSPredicate(format: "label BEGINSWITH %@", "Round \(number) of 3")).firstMatch
    }
}
