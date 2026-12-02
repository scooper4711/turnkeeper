import XCTest

/// Planning a Victory Points encounter and running it on its board, against the demo.
final class SubsystemUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    func testPlanAndRun() {
        planVictoryPoints()
        addObstacle(named: "Locked Gate", overcome: "DC 15 Athletics to climb over, DC 17 Thievery")

        tap(app.buttons["Run"])
        tap(app.buttons["Begin"])
        tap(app.buttons["outcome.Locked Gate.success"])
        XCTAssertTrue(app.buttons["Victory Points 1/6"].waitForExistence(timeout: 5))
        changeThePlanDuringTheRun()
        changeWhatPlayersSeeDuringTheRun()
        tap(app.buttons["Resume"])
        XCTAssertTrue(app.buttons["Victory Points 1/6"].waitForExistence(timeout: 5))
    }

    /// A board closed before Begin is built again from the plan as it is by then.
    func testPlanChangedBeforeBegin() {
        planVictoryPoints()
        tap(app.buttons["Run"])
        XCTAssertTrue(app.buttons["Victory Points 0/6"].waitForExistence(timeout: 5))
        tap(app.buttons["Close"])
        raiseGoal(to: 7)
        tap(app.buttons["Run"])
        XCTAssertTrue(app.buttons["Victory Points 0/7"].waitForExistence(timeout: 5))
    }

    /// Points changed by hand before Begin are the GM's, so a plan edit asks first and Resume keeps them.
    func testBoardChangedBeforeBegin() {
        planVictoryPoints()
        tap(app.buttons["Run"])
        tap(app.buttons["Victory Points 0/6"])
        tap(app.buttons["Add Point"])
        XCTAssertTrue(app.buttons["Victory Points 1/6"].waitForExistence(timeout: 5))
        changeThePlanDuringTheRun()
        tap(app.buttons["Resume"])
        XCTAssertTrue(app.buttons["Victory Points 1/6"].waitForExistence(timeout: 5))
    }

    /// While a run is in progress a field asks once the GM is done typing, not on the first key, and Cancel puts back
    /// what was there.
    func testTypingDuringTheRun() {
        planVictoryPoints()
        tap(app.buttons["Run"])
        tap(app.buttons["Begin"])
        tap(app.buttons["Close"])
        let field = app.textFields["Points' name"]
        scroll(to: field)
        tap(field)
        let alert = app.alerts["This encounter is being run."]
        field.typeText("XYZ")
        XCTAssertFalse(alert.waitForExistence(timeout: 2))
        field.typeText("\n")
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
        alert.buttons["Cancel"].tap()
        XCTAssertTrue(alert.waitForNonExistence(timeout: 5))
        XCTAssertEqual(field.value as? String, "Victory Points")
        tap(app.buttons["Resume"])
        XCTAssertTrue(app.buttons["Victory Points 0/6"].waitForExistence(timeout: 5))
    }

    /// Confirming ends the run and keeps what was typed.
    func testConfirmingWhatWasTyped() {
        planVictoryPoints()
        tap(app.buttons["Run"])
        tap(app.buttons["Begin"])
        tap(app.buttons["Close"])
        let field = app.textFields["Points' name"]
        scroll(to: field)
        tap(field)
        field.typeText("XYZ\n")
        let alert = app.alerts["This encounter is being run."]
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
        alert.buttons.matching(NSPredicate(format: "label != %@", "Cancel")).firstMatch.tap()
        XCTAssertTrue(app.buttons["Run"].waitForExistence(timeout: 5))
        XCTAssertTrue((field.value as? String)?.contains("XYZ") == true)
    }

    func testTurnsRoundsAndUndo() {
        launch("victory-points")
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
        launch("victory-points")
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

    func testPlayerScreen() {
        launch("victory-points")
        succeed(times: 1)
        tap(app.switches["Player Screen"])
        let valeros = app.descendants(matching: .any)["playerScreen.player.Valeros"]
        XCTAssertTrue(valeros.waitForExistence(timeout: 5))
        XCTAssertEqual(valeros.value as? String, "Has acted")
        // A tap on the screen held up to the table puts it away.
        valeros.tap()
        XCTAssertTrue(valeros.waitForNonExistence(timeout: 5))
    }

    /// A chase: the first obstacle overcome in two taps opens the second, Pass takes a point, an early round end
    /// offers to pass for those left, and the GM can move the party and skip an obstacle.
    func testChase() {
        launch("chase")
        tap(app.buttons["outcome.Crowded Pier.criticalSuccess"])
        tap(app.buttons["outcome.Crowded Pier.success"])
        XCTAssertTrue(app.staticTexts["Crowded Pier overcome"].waitForExistence(timeout: 5))
        app.buttons["Got It"].tap()

        tap(app.buttons["outcome.Fish Market.criticalSuccess"])
        XCTAssertTrue(app.staticTexts["The smuggler: 1 ahead"].exists)
        app.buttons["Next Round"].tap()
        XCTAssertTrue(app.buttons["Pass for Them (−1 each)"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Next Round Anyway"].exists)
        app.buttons["Go Back"].tap()

        tap(app.buttons["outcome.Fish Market.pass"])
        XCTAssertTrue(app.buttons["Fish Market 1/3"].waitForExistence(timeout: 5))

        // The smuggler moves on to Warehouse Maze, so moving the party doesn't catch him.
        tap(app.buttons["Move On"])
        tap(app.buttons["Move On"])
        XCTAssertTrue(app.staticTexts["The smuggler: 3 ahead"].waitForExistence(timeout: 5))
        tap(app.buttons["chase.menu.Rope Bridge"])
        tap(app.buttons["Move the Party Here"])
        XCTAssertTrue(app.buttons["outcome.Rope Bridge.success"].waitForExistence(timeout: 5))

        // The other of two ways around: skipped, the party goes on to the next.
        tap(app.buttons["chase.skip.Rope Bridge"])
        XCTAssertTrue(app.buttons["outcome.Tar Pots.success"].waitForExistence(timeout: 5))
    }

    /// The rules open over the board and close without changing the run.
    func testRulesOnTheBoard() {
        launch("victory-points")
        succeed(times: 1)
        openAndCloseRules()
        XCTAssertTrue(app.buttons["Victory Points 1/5"].waitForExistence(timeout: 5))
        XCTAssertTrue(round(1).exists)
        XCTAssertEqual(participant("Valeros").value as? String, "Has acted")
    }

    func testRulesInThePlanner() {
        planVictoryPoints()
        openAndCloseRules()
        XCTAssertTrue(app.navigationBars["Victory Points B"].waitForExistence(timeout: 5))
    }

    private func openAndCloseRules() {
        tap(app.buttons["Rules"].firstMatch)
        let title = app.staticTexts["How to run it"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["What Turnkeeper decides"].exists)
        XCTAssertTrue(app.staticTexts["Naming Your Victory Points"].exists)
        tap(app.buttons["Done"].firstMatch)
        XCTAssertTrue(title.waitForNonExistence(timeout: 5))
    }

    /// Changing the plan would end the run, so the planner asks first, and Cancel keeps both as they were.
    private func changeThePlanDuringTheRun() {
        tap(app.buttons["Close"])
        let goal = app.steppers["victoryPointGoal"]
        XCTAssertTrue(app.navigationBars["Victory Points B"].waitForExistence(timeout: 5))
        scroll(to: goal)
        tap(goal.buttons.element(boundBy: 1))
        let alert = app.alerts["This encounter is being run."]
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
        alert.buttons["Cancel"].tap()
        XCTAssertTrue(app.staticTexts["End point: 6"].waitForExistence(timeout: 5))
    }

    /// What the players see changes in the run too, without a question.
    private func changeWhatPlayersSeeDuringTheRun() {
        let toggle = app.switches["The checks' DCs"]
        scroll(to: toggle)
        XCTAssertEqual(toggle.value as? String, "1")
        // The row's own center doesn't switch it; its control is at the end.
        toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap()
        XCTAssertFalse(app.alerts["This encounter is being run."].waitForExistence(timeout: 2))
        XCTAssertEqual(toggle.value as? String, "0")
        XCTAssertFalse(app.switches["How far along each obstacle is"].exists)
    }

    /// A new Victory Points encounter that needs 6 points, open in the planner.
    private func planVictoryPoints() {
        launch("planner")
        app.showCampaignList()
        tap(app.buttons["Add Encounter"].firstMatch)
        tap(app.buttons["Victory Points"])
        raiseGoal(to: 6)
    }

    private func raiseGoal(to points: Int) {
        XCTAssertTrue(app.navigationBars["Victory Points B"].waitForExistence(timeout: 5))
        let goal = app.steppers["victoryPointGoal"]
        scroll(to: goal)
        tap(goal.buttons.element(boundBy: 1))
        XCTAssertTrue(app.staticTexts["End point: \(points)"].waitForExistence(timeout: 5))
    }

    private func launch(_ demo: String) {
        app.launchArguments = ["--demo", demo]
        app.launch()
    }

    private func addObstacle(named name: String, overcome: String) {
        let add = app.buttons["Add Obstacle…"]
        scroll(to: add)
        tap(add)
        type(name, into: "Crowded Pier")
        type(overcome, into: "DC 15 Athletics to climb over, DC 17 Society")
        XCTAssertTrue(app.staticTexts["DC 17 Thievery"].waitForExistence(timeout: 5))
        tap(app.buttons["Save"])
        scroll(to: add)
        XCTAssertTrue(add.waitForExistence(timeout: 5))
    }

    /// Types into the field that shows a prompt while it is empty.
    private func type(_ text: String, into prompt: String) {
        let field = app.descendants(matching: .any)
            .matching(NSPredicate(format: "placeholderValue == %@", prompt)).firstMatch
        tap(field)
        field.typeText(text)
    }

    private func tap(_ element: XCUIElement) {
        XCTAssertTrue(element.waitForExistence(timeout: 10), "Nothing to tap: \(element)")
        element.tap()
    }

    private func scroll(to element: XCUIElement) {
        app.scroll(to: element)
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
