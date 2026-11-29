import XCTest

/// Walks the demo library and saves a picture of each screen, for checking layouts on a device size by eye:
/// `scripts/screenshot-tour.sh`. Skipped unless `SCREENSHOT_DIR` names the folder to save into.
final class ScreenshotTour: XCTestCase {
    private var app: XCUIApplication!
    private var folder: URL!

    override func setUpWithError() throws {
        let path = ProcessInfo.processInfo.environment["SCREENSHOT_DIR"] ?? ""
        try XCTSkipIf(path.isEmpty, "Set SCREENSHOT_DIR to run the screenshot tour.")
        folder = URL(fileURLWithPath: path)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        continueAfterFailure = true
        app = XCUIApplication()
    }

    override func tearDown() {
        XCUIDevice.shared.orientation = .portrait
    }

    func testBoard() {
        launch("board")
        save("board")
        tap(app.buttons["Fight"])
        save("board-fight-menu")
        dismissMenu()
        tapStrip("Goblin Warrior 1")
        save("board-strip-tapped")
        if app.buttons["Notes"].waitForExistence(timeout: 2) {
            app.buttons["Notes"].tap()
            save("board-card-notes")
        }
        tap(app.buttons["Done"])
        tap(app.buttons.matching(NSPredicate(format: "label CONTAINS '6/6'")).firstMatch)
        save("board-hit-points")
        closeSheet()
        openMenu(ofStrip: "Goblin Warrior 3")
        save("board-strip-menu")
        tap(app.buttons["Conditions…"])
        save("board-conditions")
        tap(app.buttons["Done"])
        tap(app.buttons["Next"])
        save("board-next")
        tap(app.buttons["Got It"])
        tap(app.switches["Player Screen"])
        save("board-player-screen")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCUIDevice.shared.orientation = .landscapeLeft
        save("board-landscape")
        tapStrip("Goblin Warrior 2")
        save("board-landscape-strip-tapped")
    }

    func testSetup() {
        launch("setup")
        save("setup")
        openMenu(ofStrip: "Goblin Warrior 1")
        tap(app.buttons["Initiative…"])
        save("setup-initiative-pad")
        closeSheet()
        tap(app.buttons["Voice Initiative"])
        save("setup-voice-help")
        tap(app.buttons["Start Listening"])
        sleep(1)
        save("setup-voice-initiative")
        tap(app.buttons["voiceDone"])
        save("setup-after-voice")
        tap(app.buttons["Begin Combat"])
        save("setup-begin-warning")
        tap(app.buttons["Go Back"])
        XCUIDevice.shared.orientation = .landscapeLeft
        save("setup-landscape")
    }

    func testSubsystemPlanner() {
        launch("planner")
        if TestDevice.isPhone { back() }
        tap(app.buttons["Add Encounter"].firstMatch)
        save("subsystem-add-menu")
        tap(app.buttons["Victory Points"])
        save("subsystem-editor")
        tap(app.buttons["Presets"])
        tap(app.buttons["Long encounter: 10"])
        let add = app.buttons["Add Obstacle…"]
        scroll(to: add)
        save("subsystem-editor-obstacles")
        tap(add)
        save("subsystem-target-editor")
        tap(app.buttons["Cancel"])
        XCUIDevice.shared.orientation = .landscapeLeft
        save("subsystem-editor-landscape")
        XCUIDevice.shared.orientation = .portrait
        if TestDevice.isPhone { back() }
        tap(app.staticTexts["#7-99: The Goblin Docks"])
        save("subsystem-scenario")
    }

    func testVictoryPoints() {
        launch("victory-points")
        save("victory-points")
        let success = app.buttons["outcome.The Missing Ledger Page.success"]
        tap(success)
        tap(success)
        tap(app.buttons["Victory Points 2/5"])
        save("victory-points-turns")
        tap(app.buttons["Next Round"])
        save("victory-points-unacted")
        tap(app.buttons["Next Round Anyway"])
        tap(success)
        save("victory-points-threshold")
        tap(app.buttons["Got It"])
        XCUIDevice.shared.orientation = .landscapeLeft
        save("victory-points-landscape")
        tap(success)
        tap(success)
        save("victory-points-end")
    }

    func testStarfinder() {
        launch("starfinder")
        save("starfinder-board")
        tapStrip("Akata")
        save("starfinder-card")
    }

    func testEncounter() {
        launch("planner")
        save("planner-encounter")
        scroll(to: app.buttons["Card"].firstMatch)
        save("planner-encounter-creatures")
        tap(app.buttons["Card"].firstMatch)
        save("planner-creature-card")
        tap(app.buttons["Done"])
        scroll(to: app.buttons["Add Creature…"])
        tap(app.buttons["Add Creature…"])
        save("planner-bestiary")
        tap(app.buttons["Done"])
        scroll(to: app.buttons["Add Custom Creature…"])
        tap(app.buttons["Add Custom Creature…"])
        save("planner-custom-creature")
        tap(app.buttons["Cancel"])
        scroll(to: app.buttons["Add Event…"])
        save("planner-encounter-events")
        tap(app.buttons["Add Event…"])
        save("planner-event-editor")
        tap(app.buttons["Cancel"])
    }

    func testLibrary() {
        launch("planner")
        back()
        save("planner-campaign")
        tap(app.staticTexts["#7-99: The Goblin Docks"])
        save("planner-scenario")
        back()
        tap(app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Friday table'")).firstMatch)
        save("planner-party")
        back()
        tap(app.buttons["Add Handout"].firstMatch)
        save("planner-handout")
        back()
        back()
        save("planner-campaigns")
        tap(app.buttons["More"])
        save("planner-more-menu")
        for (item, name) in [("Creature Art…", "creature-art"), ("About", "about")] {
            if !app.buttons[item].exists { tap(app.buttons["More"]) }
            tap(app.buttons[item])
            save("planner-\(name)")
            closeSheet()
        }
        tap(app.buttons["Add Campaign"])
        save("planner-new-campaign")
    }

    /// A device following its own shared player screen, with the demo's stand-in art.
    func testFollowing() {
        launch("board", "--demo-art", "--share-table", "4321", "--follow-table", "self", "4321")
        save("following")
        tapStrip("Goblin War Chanter")
        save("following-tapped-art")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCUIDevice.shared.orientation = .landscapeLeft
        save("following-landscape")
    }

    /// The sharing half of a two-device check (`scripts/sharing-check.sh`): shares the demo fight, then passes
    /// the turn and hurts a goblin, each when the script has pictured the following device and asks for the next.
    func testSharingHost() {
        launch("board", "--share-table", "4321")
        tap(app.buttons["Fight"])
        tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Shar'")).firstMatch)
        save("share-sheet")
        wait(forSignal: "followed")
        save("share-sheet-followed")
        tap(app.buttons["Done"])
        tap(app.buttons["Next"])
        tap(app.buttons["Got It"])
        save("share-host-next")
        wait(forSignal: "away")
        tap(app.buttons.matching(NSPredicate(format: "label CONTAINS '6/6'")).firstMatch)
        tap(app.buttons["5"])
        tap(app.buttons["Damage"])
        save("share-host-damage")
        wait(forSignal: "done")
    }

    // MARK: Steps

    /// Waits for the script driving a two-device check to make a file of this name in the pictures' folder.
    private func wait(forSignal name: String) {
        let file = folder.appendingPathComponent(name)
        for _ in 0..<240 where !FileManager.default.fileExists(atPath: file.path) {
            Thread.sleep(forTimeInterval: 0.5)
        }
    }

    private func launch(_ demo: String, _ more: String...) {
        app.launchArguments = ["--demo", demo, "--fake-voice", "17,nineteen"] + more
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 20))
        sleep(2)
    }

    private func save(_ name: String) {
        sleep(1)
        let file = folder.appendingPathComponent("\(name).png")
        XCTAssertNoThrow(try XCUIScreen.main.screenshot().pngRepresentation.write(to: file))
    }

    private func tap(_ element: XCUIElement) {
        guard element.waitForExistence(timeout: 4) else {
            XCTFail("Nothing to tap: \(element)")
            return
        }
        element.tap()
    }

    private func tapStrip(_ name: String) {
        tap(strip(name))
    }

    private func strip(_ name: String) -> XCUIElement {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS %@ AND NOT (label CONTAINS 'turn')", name)).firstMatch
    }

    private func openMenu(ofStrip name: String) {
        let strip = strip(name)
        if strip.waitForExistence(timeout: 4) { strip.press(forDuration: 1.2) }
    }

    private func scroll(to element: XCUIElement) {
        for _ in 0..<10 where !(element.exists && element.isHittable) {
            app.swipeUp()
        }
    }

    private func back() {
        let button = app.navigationBars.buttons.element(boundBy: 0)
        if button.waitForExistence(timeout: 3) { button.tap() }
    }

    private func dismissMenu() {
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6)).tap()
    }

    /// Closes a sheet by its Done, Cancel or Close button, else by swiping it down.
    private func closeSheet() {
        for title in ["Done", "Cancel", "Close"] where app.buttons[title].exists {
            app.buttons[title].firstMatch.tap()
            return
        }
        app.swipeDown(velocity: .fast)
        if app.buttons["Set"].exists || app.buttons["Damage"].exists {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.08)).tap()
        }
    }
}
