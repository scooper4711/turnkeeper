import XCTest

/// Runs the demo fight (`--demo board`) and renames the current strip from its menu (R4.8c).
final class RenameUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        // After a strip's context menu the test would wait two minutes for animations to end (#235).
        app.launchArguments = ["--demo", "board", "-UITestNoAnimations"]
        app.launch()
    }

    override func tearDownWithError() throws {
        XCUIDevice.shared.orientation = .portrait
    }

    func testRenamingAStripFromItsMenu() {
        typeNewName("Sneaky Archer")
        app.buttons["Rename"].tap()

        let renamed = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Sneaky Archer'"))
        XCTAssertTrue(renamed.firstMatch.waitForExistence(timeout: 5), "The strip kept its old name")
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "Renamed"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// Turning a large iPhone keeps a name that isn't saved yet (#411). On its side its sheets change from a compact
    /// width to a regular one, which once built them anew. A smaller iPhone's sheets stay compact, as an iPad's do.
    func testTurningALargePhoneKeepsTheTypedName() throws {
        let isLarge = TestDevice.isPhone && min(app.frame.width, app.frame.height) >= 428
        try XCTSkipUnless(isLarge, "Only a large iPhone's sheet changes its width class: use an iPhone 18 Pro Max")
        let field = typeNewName("Sneaky Archer")
        // A slow simulator is still typing when typeText is back. A tap can put the cursor before the old name, which
        // then stays behind the new one.
        XCTAssertTrue(waitUntil(timeout: 120) { (field.value as? String)?.contains("Sneaky Archer") == true },
                      "The field holds \(String(describing: field.value))")
        let typed = try XCTUnwrap(field.value as? String)
        for orientation in [UIDeviceOrientation.landscapeLeft, .portrait] {
            XCUIDevice.shared.orientation = orientation
            let isUpright = orientation == .portrait
            XCTAssertTrue(waitUntil { (self.app.frame.height > self.app.frame.width) == isUpright },
                          "The iPhone didn't turn")
            XCTAssertTrue(field.appears(within: 5), "The sheet has no name: \(app.debugDescription)")
            // The lost name was gone only a moment after the turn.
            XCTAssertFalse(waitUntil(timeout: 2) { field.value as? String != typed },
                           "Turning the iPhone changed the name to \(field.value ?? "nothing")")
        }
    }

    /// Opens Rename from the current strip's menu, types the name without saving it, and returns its field.
    @discardableResult
    private func typeNewName(_ name: String) -> XCUIElement {
        XCTAssertTrue(app.buttons["Next"].waitForExistence(timeout: 10))
        let current = app.descendants(matching: .any).matching(NSPredicate(format: "selected == true")).firstMatch
        XCTAssertTrue(current.waitForExistence(timeout: 5))
        current.press(forDuration: 1.2)
        let rename = app.buttons["Rename…"]
        XCTAssertTrue(rename.waitForExistence(timeout: 5), "The strip menu has no Rename…")
        rename.tap()

        let field = app.textFields["Name"]
        XCTAssertTrue(field.waitForExistence(timeout: 5), app.debugDescription)
        field.tap()
        field.clearAndType(name)
        return field
    }
}

private extension XCUIElement {
    /// Replaces the field's text: selects it all with as many deletes as it has characters, then types.
    func clearAndType(_ text: String) {
        let current = value as? String ?? ""
        typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: current.count) + text)
    }
}
