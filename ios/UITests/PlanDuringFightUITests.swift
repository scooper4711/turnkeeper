import XCTest

/// During a fight, a change to its encounter waits for the GM to agree to reset it. A list row's swipe can't wait,
/// since SwiftUI takes the row away at once, and the planner crashed when the data still had it (#378).
final class PlanDuringFightUITests: XCTestCase {
    /// The encounter's first creature, in view without scrolling: on an iPad a swipe up scrolls the campaign's list.
    private let creature = "Goblin Warrior"

    func testSwipeOffersNoDeleteDuringAFight() {
        let app = planningDuringAFight()
        let row = creatureRow(in: app)
        row.swipeLeft()
        XCTAssertFalse(app.buttons["Delete"].waitForExistence(timeout: 2), "A swipe during a fight offers Delete")
        XCTAssertTrue(row.exists)
    }

    func testContextMenuStillRemovesAfterReset() {
        let app = planningDuringAFight()
        let row = creatureRow(in: app)
        row.press(forDuration: 1.2)
        let remove = app.buttons["Remove from Encounter"]
        XCTAssertTrue(remove.appears(within: 5))
        remove.tap()
        let reset = app.buttons["Change and Reset"]
        XCTAssertTrue(reset.appears(within: 5))
        reset.tap()
        XCTAssertTrue(row.waitForNonExistence(timeout: 5), "The creature is still there after Change and Reset")
    }

    /// Add raises the count of a stack that is already there (#55), which changes the plan as a new stack does.
    func testRaisingACountInTheBestiaryAsks() {
        let app = planningDuringAFight()
        app.addButtonInBestiary(for: creature).tap()
        let picture = XCTAttachment(screenshot: app.screenshot())
        picture.name = "Added during a fight"
        picture.lifetime = .keepAlways
        add(picture)
        if app.buttons["Done"].isHittable { app.buttons["Done"].tap() }
        let reset = app.buttons["Change and Reset"]
        XCTAssertTrue(reset.appears(within: 5), "Adding to a stack during a fight doesn't ask")
        reset.tap()
        let raised = app.staticTexts["× 4"]
        app.scrollOnPhone(to: raised)
        XCTAssertTrue(raised.appears(within: 5), "The count is the same after Change and Reset")
    }

    /// An infiltration's objective had only its swipe, which is off during a run (#380).
    func testContextMenuRemovesAnObjectiveDuringARun() {
        let app = planningDuringAnInfiltration()
        // Only the first objective needs 2 of its obstacles.
        let objective = app.staticTexts["Needs 2 of its obstacles"].firstMatch
        app.scroll(to: objective)
        XCTAssertTrue(objective.exists, "No objective row: \(app.debugDescription)")
        objective.press(forDuration: 1.2)
        let remove = app.buttons["Remove Objective"]
        XCTAssertTrue(remove.appears(within: 5))
        remove.tap()
        let reset = app.buttons["Change and Reset"]
        XCTAssertTrue(reset.appears(within: 5), "Removing an objective during a run doesn't ask first")
        reset.tap()
        XCTAssertTrue(objective.waitForNonExistence(timeout: 5), "The objective is still there after Change and Reset")
    }

    /// Renaming an objective asks once, when the GM is done with its field, and keeps every letter (#385).
    func testRenamingAnObjectiveDuringARunAsksOnce() {
        let app = planningDuringAnInfiltration()
        let field = app.textFields.matching(NSPredicate(format: "value == 'Into the vault'")).firstMatch
        app.scroll(to: field)
        field.tap()
        field.typeText(" at night")
        let reset = app.buttons["Change and Reset"]
        XCTAssertFalse(reset.exists, "Typing an objective's name asks before the GM is done")
        app.typeText("\n")
        XCTAssertTrue(reset.appears(within: 5), "Renaming an objective during a run doesn't ask")
        reset.tap()
        let renamed = app.textFields.matching(NSPredicate(format: "value CONTAINS ' at night'")).firstMatch
        XCTAssertTrue(renamed.appears(within: 5), "The new name is gone after Change and Reset")
        XCTAssertFalse(reset.exists, "It asks a second time")
    }

    /// A fight closed before any initiative asks at Run once its plan has changed. Keeping it opens the old setup,
    /// and settles the question until the next change (#156).
    func testKeepingAFightWhosePlanChanged() {
        let app = planChangedDuringSetup()
        app.buttons["Cancel"].tap()
        app.buttons["Run"].tap()
        let keep = app.buttons["Keep This Fight"]
        XCTAssertTrue(keep.appears(within: 5), "Run doesn't ask again after Cancel")
        keep.tap()
        XCTAssertTrue(strip(in: app).appears(within: 10), "The kept fight lost its creature")
        app.buttons["Close"].tap()
        XCTAssertTrue(app.buttons["Run"].appears(within: 5))
        app.buttons["Run"].tap()
        XCTAssertTrue(strip(in: app).appears(within: 10), "Run asks again about a kept fight")
    }

    func testUsingTheNewPlanOfAFight() {
        let app = planChangedDuringSetup()
        app.buttons["Use New Plan"].tap()
        XCTAssertTrue(app.buttons["Close"].appears(within: 10), "The board didn't open")
        XCTAssertFalse(strip(in: app).exists, "The new setup still has the removed creature")
    }

    /// The demo's fight run and closed in setup, its creature then removed from the plan, and Run pressed again.
    private func planChangedDuringSetup() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["--demo", "planner"]
        app.launch()
        let run = app.buttons["Run"]
        XCTAssertTrue(run.appears(within: 10))
        run.tap()
        XCTAssertTrue(strip(in: app).appears(within: 10))
        app.buttons["Close"].tap()
        XCTAssertTrue(run.appears(within: 5))
        let row = creatureRow(in: app)
        // Not the long press's menu: on an iPad Pro 13-inch XCTest then waited two minutes for the app to idle.
        row.swipeLeft()
        let delete = app.buttons["Delete"]
        XCTAssertTrue(delete.appears(within: 5))
        delete.tap()
        XCTAssertTrue(row.waitForNonExistence(timeout: 5), "A fight in setup kept its plan from changing")
        run.tap()
        XCTAssertTrue(app.buttons["Use New Plan"].appears(within: 5), "Run opens the old plan")
        let picture = XCTAttachment(screenshot: app.screenshot())
        picture.name = "A fight's changed plan"
        picture.lifetime = .keepAlways
        add(picture)
        return app
    }

    /// The creature on the board, however its strip is drawn.
    private func strip(in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", creature)).firstMatch
    }

    /// The creature's row: its name is part of the button that opens its card.
    private func creatureRow(in app: XCUIApplication) -> XCUIElement {
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", creature)).firstMatch
        app.scrollOnPhone(to: row)
        XCTAssertTrue(row.appears(within: 10), "No \(creature) row: \(app.debugDescription)")
        sleep(1)
        return row
    }

    /// The demo's fight on the board, past its first turn, closed back to its encounter in the planner.
    private func planningDuringAFight() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["--demo", "board"]
        app.launch()
        let next = app.buttons["Next"]
        XCTAssertTrue(next.appears(within: 10))
        next.tap()
        if app.buttons["Got It"].appears(within: 3) { app.buttons["Got It"].tap() }
        closeBoard(of: "A: Ambush on the Docks", in: app)
        return app
    }

    /// The demo's infiltration, one check made, closed back to its encounter in the planner.
    private func planningDuringAnInfiltration() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["--demo", "infiltration"]
        app.launch()
        let success = app.buttons["outcome.Locked Side Door.success"]
        XCTAssertTrue(success.appears(within: 10))
        success.tap()
        closeBoard(of: "E: The Counting House", in: app)
        return app
    }

    /// Closes the board back to its encounter in the planner, which then offers Resume.
    private func closeBoard(of encounter: String, in app: XCUIApplication) {
        app.buttons["Close"].tap()
        let row = app.buttons[encounter].firstMatch
        if row.appears(within: 5) {
            row.tap()
        } else {
            app.staticTexts[encounter].firstMatch.tap()
        }
        XCTAssertTrue(app.buttons["Resume"].appears(within: 5))
    }
}
