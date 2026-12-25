import XCTest

/// A creature's name of its own (#73), from the planner to the board. The demo's encounter starts with a stack of three
/// Goblin Warriors.
final class CreatureNameUITests: XCTestCase {
    func testANameGivenInThePlannerIsOnTheBoard() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--demo", "planner"]
        app.launch()
        let naming = app.buttons["Name…"].firstMatch
        XCTAssertTrue(app.buttons["Add Creature…"].appears(within: 10))
        app.scrollOnPhone(to: naming)
        naming.tap()
        let field = app.textFields["Name"].firstMatch
        let note = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Your players see this name'"))
        XCTAssertTrue(note.firstMatch.appears(within: 5), "The sheet doesn't say that players see the name")
        // The encounter's own Name field is behind the sheet on an iPad.
        let typed = app.textFields.matching(identifier: "Name").allElementsBoundByIndex.last { $0.isHittable } ?? field
        typed.tap()
        typed.typeText("Grisk")
        keepPicture(of: app, "The name's sheet")
        app.buttons["Save"].tap()
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Grisk · Goblin Warrior'")).firstMatch
        XCTAssertTrue(row.appears(within: 5), "The row doesn't show both names: \(app.debugDescription)")
        keepPicture(of: app, "The named stack")

        app.buttons["Run"].tap()
        let strip = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Grisk 2'")).firstMatch
        XCTAssertTrue(strip.appears(within: 10), "The board doesn't number the creatures from the name")
        strip.tap()
        let bothNames = app.staticTexts["Grisk 2 · Goblin Warrior"]
        XCTAssertTrue(bothNames.appears(within: 5), "The card has no line with both names")
        keepPicture(of: app, "The board")
    }

    private func keepPicture(of app: XCUIApplication, _ name: String) {
        let picture = XCTAttachment(screenshot: app.screenshot())
        picture.name = name
        picture.lifetime = .keepAlways
        add(picture)
    }
}
