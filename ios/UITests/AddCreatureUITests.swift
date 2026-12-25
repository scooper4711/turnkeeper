import XCTest

/// Adding creatures from the bestiary to an encounter: weak, normal or elite, and again to the same stack (#55). The
/// demo's encounter has a stack of three Goblin Warriors. `PlanDuringFightUITests` adds one during a fight.
final class AddCreatureUITests: XCTestCase {
    func testAddingAgainRaisesTheCountAndEliteIsAStackOfItsOwn() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--demo", "planner"]
        app.launch()
        let addButton = app.addButtonInBestiary(for: "Goblin Warrior")
        addButton.tap()
        addButton.tap()
        XCTAssertTrue(app.staticTexts["+2"].appears(within: 5))
        // The planner behind the sheet has a choice for each stack: the bestiary's is the one a tap reaches.
        let elite = app.buttons.matching(identifier: "Elite").allElementsBoundByIndex.last { $0.isHittable }
        elite?.tap()
        XCTAssertTrue(waitUntil { addButton.label == "Add Elite" }, "Add is still \(addButton.label)")
        addButton.tap()
        XCTAssertTrue(app.staticTexts["+2, +1 elite"].appears(within: 5))
        keepPicture(of: app, "Elite in the bestiary")
        app.buttons["Done"].tap()
        let raised = app.staticTexts["× 5"]
        app.scrollOnPhone(to: raised)
        XCTAssertTrue(raised.appears(within: 5), "Adding twice to a stack of 3 didn't make it 5")
        keepPicture(of: app, "The raised stack")
    }

    private func keepPicture(of app: XCUIApplication, _ name: String) {
        let picture = XCTAttachment(screenshot: app.screenshot())
        picture.name = name
        picture.lifetime = .keepAlways
        add(picture)
    }
}

extension XCUIApplication {
    /// Opens the bestiary from the encounter on screen and finds a creature: its Add button.
    @MainActor func addButtonInBestiary(for creature: String) -> XCUIElement {
        let open = buttons["Add Creature…"]
        XCTAssertTrue(open.appears(within: 10))
        scroll(to: open)
        open.tap()
        let search = textFields["Name or trait"]
        XCTAssertTrue(search.appears(within: 5))
        search.tap()
        // Return puts the keyboard away.
        search.typeText("\(creature)\n")
        let addButton = buttons["addCreature.\(creature)"].firstMatch
        scroll(to: addButton)
        XCTAssertTrue(addButton.isHittable, "No \(creature) to add")
        return addButton
    }
}
