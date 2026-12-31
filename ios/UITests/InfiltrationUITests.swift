import XCTest

/// Infiltration, against the demo heist: points of one's own and the party's, moving on, and Awareness.
final class InfiltrationUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["--demo", "infiltration"]
        app.launch()
    }

    override func tearDown() {
        XCUIDevice.shared.orientation = .portrait
    }

    func testObjectivesAndAwareness() {
        // Valeros picks the side door on his own; then it's done for him alone.
        tap(app.buttons["outcome.Locked Side Door.success"])
        let mark = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label == 'Valeros' AND value == 'Overcome'")).firstMatch
        XCTAssertTrue(mark.appears(within: 5))

        // Ezren's critical failure raises Awareness by 2.
        let critical = app.buttons["outcome.Clerks at Work.criticalFailure"]
        app.scrollOnPhone(to: critical)
        tap(critical)
        XCTAssertTrue(app.buttons["Awareness Points 2/20"].appears(within: 5))

        // The clerks need 3 of the party's points; Kyra and Merisiel get them, and Valeros moves on.
        tap(app.buttons["outcome.Clerks at Work.criticalSuccess"])
        tap(app.buttons["outcome.Clerks at Work.success"])
        let onward = NSPredicate(format: "identifier == 'participant.Valeros' AND label CONTAINS 'Out unseen'")
        let valeros = app.buttons.matching(onward).firstMatch
        XCTAssertTrue(valeros.appears(within: 5))
    }

    func testEdgePoint() {
        // The party scouted the counting house: 2 Edge Points. Valeros spends one to get through the side door.
        XCTAssertTrue(app.buttons["Edge Points 2"].appears(within: 10))
        tap(app.buttons["outcome.Locked Side Door.edge"])
        XCTAssertTrue(app.buttons["Edge Points 1"].appears(within: 5))
        let mark = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label == 'Valeros' AND value == 'Overcome'")).firstMatch
        XCTAssertTrue(mark.appears(within: 5))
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
        failure.bringIntoView(tries: 10) { app.swipeDown() }
        tap(failure)
        XCTAssertTrue(app.buttons["Awareness Points 1/20"].appears(within: 5))
        XCTAssertFalse(app.buttons["outcome.Do I Know You?.failure"].exists)
    }

    func testTurningAPhoneKeepsANewComplication() throws {
        try typeAndTurn("New Complication…", title: "Complication")
    }

    func testTurningAPhoneKeepsANewOpportunity() throws {
        try typeAndTurn("New Opportunity…", title: "Opportunity")
    }

    /// Turning an iPhone gives the board its other layout, which once closed the sheet of a complication or opportunity
    /// being typed (#433). On a large iPhone the sheet gets another width class as well (#411).
    private func typeAndTurn(_ button: String, title: String) throws {
        try XCTSkipUnless(TestDevice.isPhone, "An iPad's board keeps its layout when it is turned: use an iPhone")
        let tray = app.descendants(matching: .any).matching(identifier: "events").firstMatch
        app.scroll(to: tray)
        tap(tray)
        app.scroll(to: app.buttons[button])
        tap(app.buttons[button])

        type("Old Rival", intoFieldPrompting: "Crowded Pier")
        // Loaded again from what was read out of it, the line would come back without "check".
        type("DC 15 Stealth check", intoFieldPrompting: "DC 15 Athletics")

        for orientation in [UIDeviceOrientation.landscapeLeft, .portrait] {
            XCUIDevice.shared.orientation = orientation
            let isUpright = orientation == .portrait
            XCTAssertTrue(waitUntil { (self.app.frame.height > self.app.frame.width) == isUpright },
                          "The iPhone didn't turn")
            // The sheet was gone only a moment after the turn.
            XCTAssertFalse(waitUntil(timeout: 2) { !self.app.navigationBars[title].exists },
                           "Turning the iPhone closed the sheet")
        }
        assertSheetHolds("DC 15 Stealth check")
        assertSheetHolds("Old Rival")
    }

    /// Types into an empty field found by its prompt, since a painted field's label is a text of its own. A field over
    /// several lines has no prompt anymore once it is filled, so from then on it is found by its text.
    private func type(_ text: String, intoFieldPrompting prompt: String) {
        let empty = app.textFields.matching(NSPredicate(format: "placeholderValue BEGINSWITH %@", prompt)).firstMatch
        tap(empty)
        empty.typeText(text)
        XCTAssertTrue(field(holding: text).appears(within: 10), "The field didn't take “\(text)”")
    }

    private func field(holding text: String) -> XCUIElement {
        app.textFields.matching(NSPredicate(format: "value == %@", text)).firstMatch
    }

    /// Asserts that a field of the sheet has the text, scrolling up to it if the turn left it out of sight.
    private func assertSheetHolds(_ text: String) {
        let field = field(holding: text)
        field.bringIntoView(tries: 3) { app.swipeDown() }
        XCTAssertTrue(field.exists, "Turning the iPhone lost “\(text)”: \(app.debugDescription)")
    }

    private func tap(_ element: XCUIElement) {
        XCTAssertTrue(element.appears(within: 10), "Nothing to tap: \(element)")
        element.tap()
    }
}
