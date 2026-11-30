import XCTest

/// The tour's subsystem screens: planning one, running it, and what its players see.
extension ScreenshotTour {
    func testSubsystemPlanner() {
        launch("planner")
        if TestDevice.isPhone { back() }
        tap(app.buttons["Add Encounter"].firstMatch)
        save("subsystem-add-menu")
        tap(app.buttons["Victory Points"])
        save("subsystem-editor")
        tap(app.buttons["Rules"].firstMatch)
        save("subsystem-editor-rules")
        tap(app.buttons["Done"].firstMatch)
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
        tap(app.buttons["Rules"].firstMatch)
        save("victory-points-rules")
        XCUIDevice.shared.orientation = .landscapeLeft
        save("victory-points-rules-landscape")
        XCUIDevice.shared.orientation = .portrait
        let table = app.staticTexts["Adventure-wide, forefront"]
        for _ in 0..<40 where !table.isHittable { app.swipeUp() }
        save("victory-points-rules-table")
        tap(app.buttons["Done"].firstMatch)
        tap(app.switches["Player Screen"])
        save("victory-points-player-screen")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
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

    func testFollowingVictoryPoints() {
        launch("victory-points", "--share-table", "4321", "--follow-table", "self", "4321")
        save("following-victory-points")
        XCUIDevice.shared.orientation = .landscapeLeft
        save("following-victory-points-landscape")
    }
}
