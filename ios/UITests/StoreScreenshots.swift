import XCTest

/// The App Store's pictures, ten a device, from the demo library with its Community Use art:
/// `scripts/store-screenshots.sh`. Skipped unless the script names the folder to save into.
final class StoreScreenshots: XCTestCase {
    private var app: XCUIApplication!
    private var folder: URL!
    private var art = ""

    override func setUpWithError() throws {
        let environment = ProcessInfo.processInfo.environment
        let path = environment["SCREENSHOT_DIR"] ?? ""
        try XCTSkipIf(path.isEmpty, "Set SCREENSHOT_DIR to make the store screenshots.")
        folder = URL(fileURLWithPath: path)
        art = environment["STORE_ART"] ?? ""
        continueAfterFailure = false
        app = XCUIApplication()
    }

    func testBoard() throws {
        launch("board")
        try save("01-board")
    }

    /// The players' view of the same fight, as a second screen or a device following the table shows it.
    func testPlayerScreen() throws {
        launch("board", "--share-table", "4321", "--follow-table", "self", "4321")
        try save("02-player-screen")
    }

    func testInfluence() throws {
        launch("influence")
        tapIfThere(app.buttons["outcome.Vali Cairne.success"])
        tapIfThere(app.buttons["Got It"])
        try save("03-influence")
    }

    func testChase() throws {
        launch("chase")
        try save("04-chase")
    }

    func testInfiltration() throws {
        launch("infiltration")
        let tray = app.descendants(matching: .any).matching(identifier: "events").firstMatch
        app.scroll(to: tray)
        tap(tray)
        let trigger = app.buttons["bringUp.Do I Know You?"]
        app.scroll(to: trigger)
        tap(trigger)
        for _ in 0..<10 { app.swipeDown() }
        try save("05-infiltration")
    }

    func testResearch() throws {
        launch("research")
        tap(app.buttons["outcome.Old Sea Charts.criticalSuccess"])
        tapIfThere(app.buttons["Got It"])
        try save("06-research")
    }

    func testStarfinder() throws {
        launch("starfinder")
        try save("07-starfinder")
    }

    /// Conditions in the Flat style, so both looks are shown.
    func testConditions() throws {
        launch("board", style: "flat")
        let strip = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS 'Goblin Warrior 3' AND NOT (label CONTAINS 'turn')"))
            .firstMatch
        XCTAssertTrue(strip.waitForExistence(timeout: 10))
        strip.press(forDuration: 1.2)
        tap(app.buttons["Conditions…"])
        try save("08-conditions")
    }

    func testPlanner() throws {
        launch("planner")
        try save("09-encounter")
    }

    func testScenario() throws {
        launch("scenario")
        try save("10-scenario")
    }

    // MARK: Steps

    /// Launches a demo in a style, Painted unless named.
    private func launch(_ demo: String, style: String = "painted", _ more: String...) {
        XCUIDevice.shared.orientation = .portrait
        app.launchArguments = UITestLaunch.arguments + ["--demo", demo, "-boardStyle", style] + more
            + (art.isEmpty ? [] : ["--store-art", art])
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 20))
        sleep(3)
    }

    private func tap(_ element: XCUIElement) {
        XCTAssertTrue(element.waitForExistence(timeout: 10), "Nothing to tap: \(element)")
        element.tap()
    }

    private func tapIfThere(_ element: XCUIElement) {
        if element.waitForExistence(timeout: 3) { element.tap() }
    }

    private func save(_ name: String) throws {
        sleep(1)
        let file = folder.appendingPathComponent("\(name).png")
        try XCUIScreen.main.screenshot().pngRepresentation.write(to: file)
    }
}
