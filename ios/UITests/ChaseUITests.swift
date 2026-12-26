import XCTest

/// Chases, against the demo and from the planner.
final class ChaseUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    /// A chase: the first obstacle overcome in two taps opens the second, Pass takes a point, an early round end
    /// offers to pass for those left, and the GM can move the party and skip an obstacle.
    func testChase() {
        launch("chase")
        tap(app.buttons["outcome.Crowded Pier.criticalSuccess"])
        tap(app.buttons["outcome.Crowded Pier.success"])
        XCTAssertTrue(app.staticTexts["Crowded Pier overcome"].appears(within: 5))
        app.buttons["Got It"].tap()

        tap(app.buttons["outcome.Fish Market.criticalSuccess"])
        XCTAssertTrue(app.staticTexts["The smuggler: 1 ahead"].exists)
        app.buttons["Next Round"].tap()
        XCTAssertTrue(app.buttons["Pass for Them (−1 each)"].appears(within: 5))
        XCTAssertTrue(app.buttons["Next Round Anyway"].exists)
        app.buttons["Go Back"].tap()

        tap(app.buttons["outcome.Fish Market.pass"])
        XCTAssertTrue(app.buttons["Fish Market 1/3"].appears(within: 5))

        // The smuggler moves on to Warehouse Maze, so moving the party doesn't catch him.
        tap(app.buttons["Move On"])
        tap(app.buttons["Move On"])
        XCTAssertTrue(app.staticTexts["The smuggler: 3 ahead"].appears(within: 5))
        tap(app.buttons["chase.menu.Rope Bridge"])
        tap(app.buttons["Move the Party Here"])
        XCTAssertTrue(app.buttons["outcome.Rope Bridge.success"].appears(within: 5))

        // The other of two ways around: skipped, the party goes on to the next.
        tap(app.buttons["chase.skip.Rope Bridge"])
        XCTAssertTrue(app.buttons["outcome.Tar Pots.success"].appears(within: 5))
    }

    /// A chase planned from scratch: its rules, two obstacles, then Run and Begin put the party at the first.
    func testPlanAndRunAChase() {
        launch("planner")
        app.showCampaignList()
        app.openAddEncounter()
        tap(app.buttons["Chase"])
        XCTAssertTrue(app.navigationBars["Chase B"].appears(within: 5))
        tap(app.buttons["Rules"].firstMatch)
        XCTAssertTrue(app.staticTexts["Shortcuts and Split Paths"].appears(within: 5))
        tap(app.buttons["Done"].firstMatch)
        addObstacle(named: "Locked Gate", overcome: "DC 15 Athletics to climb over, DC 17 Thievery")
        addObstacle(named: "Rooftops", overcome: "DC 15 Acrobatics to cross, DC 17 Thievery")
        // In the Chase section, above the obstacles.
        let warning = app.staticTexts
            .containing(NSPredicate(format: "label BEGINSWITH 'The quarry moves at'")).firstMatch
        if TestDevice.isPhone { warning.bringIntoView { app.swipeDown() } }
        XCTAssertTrue(warning.appears(within: 5))
        addObstacle(named: "Canal", overcome: "DC 15 Athletics to swim, DC 17 Thievery")

        tap(app.buttons["Run"])
        tap(app.buttons["Begin"])
        XCTAssertTrue(app.staticTexts["Quarry: 2 ahead"].appears(within: 5))
        XCTAssertTrue(app.buttons["outcome.Locked Gate.success"].isEnabled)
        XCTAssertFalse(app.buttons["Keep Going"].exists)
    }

    private func launch(_ demo: String) {
        app.launchArguments = ["--demo", demo]
        app.launch()
    }

    private func addObstacle(named name: String, overcome: String) {
        let add = app.buttons["Add Obstacle…"]
        app.scrollEncounterForm(to: add)
        tap(add)
        type(name, into: "Crowded Pier")
        type(overcome, into: "DC 15 Athletics to climb over, DC 17 Society")
        XCTAssertTrue(app.staticTexts["Thievery"].appears(within: 5))
        tap(app.buttons["Save"])
        app.scrollEncounterForm(to: add)
        XCTAssertTrue(add.appears(within: 5))
    }

    /// Types into the field that shows a prompt while it is empty.
    private func type(_ text: String, into prompt: String) {
        let field = app.descendants(matching: .any)
            .matching(NSPredicate(format: "placeholderValue == %@", prompt)).firstMatch
        tap(field)
        field.typeText(text)
    }

    private func tap(_ element: XCUIElement) {
        XCTAssertTrue(element.appears(within: 10), "Nothing to tap: \(element)")
        element.tap()
    }
}
