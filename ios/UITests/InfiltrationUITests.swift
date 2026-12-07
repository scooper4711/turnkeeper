import XCTest

/// Infiltration, against the demo heist: points of one's own and the party's, moving on, and Awareness.
final class InfiltrationUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = UITestLaunch.arguments + ["--demo", "infiltration"]
        app.launch()
    }

    func testObjectivesAndAwareness() {
        // Valeros picks the side door on his own; then it's done for him alone.
        tap(app.buttons["outcome.Locked Side Door.success"])
        let mark = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label == 'Valeros' AND value == 'Overcome'")).firstMatch
        XCTAssertTrue(mark.waitForExistence(timeout: 5))

        // Ezren's critical failure raises Awareness by 2.
        tap(app.buttons["outcome.Clerks at Work.criticalFailure"])
        XCTAssertTrue(app.buttons["Awareness Points 2/20"].waitForExistence(timeout: 5))

        // The clerks need 3 of the party's points; Kyra and Merisiel get them, and Valeros moves on.
        tap(app.buttons["outcome.Clerks at Work.criticalSuccess"])
        tap(app.buttons["outcome.Clerks at Work.success"])
        let onward = NSPredicate(format: "identifier == 'participant.Valeros' AND label CONTAINS 'Out unseen'")
        let valeros = app.buttons.matching(onward).firstMatch
        XCTAssertTrue(valeros.waitForExistence(timeout: 5))
    }

    func testEdgePoint() {
        // The party scouted the counting house: 2 Edge Points. Valeros spends one to get through the side door.
        XCTAssertTrue(app.buttons["Edge Points 2"].waitForExistence(timeout: 10))
        tap(app.buttons["outcome.Locked Side Door.edge"])
        XCTAssertTrue(app.buttons["Edge Points 1"].waitForExistence(timeout: 5))
        let mark = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label == 'Valeros' AND value == 'Overcome'")).firstMatch
        XCTAssertTrue(mark.waitForExistence(timeout: 5))
    }

    func testComplication() {
        // Someone recognizes Valeros: the GM triggers the complication, and his failure raises Awareness and ends it.
        let tray = app.descendants(matching: .any).matching(identifier: "events").firstMatch
        app.scroll(to: tray)
        tap(tray)
        let trigger = app.buttons["bringUp.Do I Know You?"]
        app.scroll(to: trigger)
        tap(trigger)
        // In play, it shows above the obstacles, at the top of the board.
        let failure = app.buttons["outcome.Do I Know You?.failure"]
        for _ in 0..<10 where !(failure.exists && failure.isHittable) { app.swipeDown() }
        tap(failure)
        XCTAssertTrue(app.buttons["Awareness Points 1/20"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["outcome.Do I Know You?.failure"].exists)
    }

    private func tap(_ element: XCUIElement) {
        XCTAssertTrue(element.waitForExistence(timeout: 10), "Nothing to tap: \(element)")
        element.tap()
    }
}
