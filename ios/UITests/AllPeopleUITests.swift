import XCTest

/// All People in a Society event (R14.13): adding a person, deleting one after the confirmation, a suggested merge,
/// and Merge Two… for two people with different Org Play IDs, whose confirmation names the ID dropped.
/// `--demo-report` moves the demo's table into People, with made-up Org Play IDs 200000 to 200003.
final class AllPeopleUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["--demo", "planner", "--demo-report"]
        app.launch()
    }

    func testAddDeleteAndMergePeople() {
        openAllPeople()
        addAndDeleteAPerson()
        mergeASuggestedTwin()
        mergeTwoWithDifferentIDs()
    }

    private func openAllPeople() {
        let list = app.collectionViews.containing(NSPredicate(format: "label == 'All People…'")).firstMatch
        XCTAssertTrue(list.waitForExistence(timeout: 10), "No People section: \(app.debugDescription)")
        tap(list.buttons["All People…"])
        XCTAssertTrue(app.navigationBars["All People"].waitForExistence(timeout: 5),
                      "All People didn't open: \(app.debugDescription)")
    }

    /// A person added without an Org Play ID, then deleted after the confirmation (R14.13.3, R14.13.4).
    private func addAndDeleteAPerson() {
        addPerson("B. Player", societyID: "")
        let row = app.cells.containing(.staticText, identifier: "B. Player").firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5), "B. Player wasn't added: \(app.debugDescription)")
        row.swipeLeft()
        tap(app.buttons["Delete…"].firstMatch)
        tap(app.buttons["Delete B. Player"].firstMatch)
        XCTAssertTrue(waitUntil { !row.exists }, "B. Player wasn't deleted: \(app.debugDescription)")
    }

    /// A person with Ezren's Org Play ID is suggested as the same person, and merging leaves one with that ID.
    private func mergeASuggestedTwin() {
        addPerson("A. Player", societyID: "200001")
        let suggestions = app.staticTexts["These look like the same person"].firstMatch
        XCTAssertTrue(suggestions.waitForExistence(timeout: 5), "No suggested merge: \(app.debugDescription)")
        tap(app.buttons["Merge"].firstMatch)
        tap(app.buttons["Merge People"].firstMatch)
        XCTAssertTrue(waitUntil { !suggestions.exists }, "The suggestion stayed: \(app.debugDescription)")
        let withID = app.staticTexts.matching(NSPredicate(format: "label ENDSWITH ', 200001'"))
        XCTAssertEqual(withID.count, 1, "Not one person with the ID: \(app.debugDescription)")
    }

    /// Kyra and Merisiel have different Org Play IDs: the confirmation says, before the merge, which one is dropped.
    private func mergeTwoWithDifferentIDs() {
        tap(app.buttons["Merge Two…"].firstMatch)
        pick("Kyra · 200002", in: "Person")
        pick("Merisiel · 200003", in: "Same person as")
        tap(app.buttons["Merge…"].firstMatch)
        let dropped = app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'is dropped'")).firstMatch
        XCTAssertTrue(dropped.waitForExistence(timeout: 5), "The dropped ID isn't named: \(app.debugDescription)")
        XCTAssertTrue(dropped.label.contains("200002") || dropped.label.contains("200003"),
                      "The dropped number isn't named: \(dropped.label)")
        tap(app.buttons["Merge People"].firstMatch)
        XCTAssertTrue(app.navigationBars["All People"].waitForExistence(timeout: 5),
                      "Merging didn't go back to All People: \(app.debugDescription)")
        // By Org Play ID, which only All People shows: the event's list behind the sheet names Kyra and Merisiel.
        let kept = ["200002", "200003"].filter { id in
            app.staticTexts.matching(NSPredicate(format: "label ENDSWITH %@", ", \(id)")).firstMatch.exists
        }
        XCTAssertEqual(kept.count, 1, "Not one of the two is left: \(app.debugDescription)")
    }

    // MARK: Helpers

    /// Add Person, a name and an Org Play ID, then Add. With a hardware keyboard the ID's number pad is a popover,
    /// which the first tap outside only closes: Add is tapped again while the form is still there.
    private func addPerson(_ name: String, societyID: String) {
        tap(app.buttons["Add Person"].firstMatch)
        type(name, into: placeholder("Name"))
        if !societyID.isEmpty { typeNumber(societyID, into: placeholder("Org Play ID")) }
        let add = app.navigationBars["Add Person"].buttons["Add"]
        tap(add)
        if !waitUntil(timeout: 2, { !add.exists }), add.exists { add.tap() }
        XCTAssertTrue(app.navigationBars["All People"].waitForExistence(timeout: 5),
                      "Add didn't go back to All People: \(app.debugDescription)")
    }

    /// Types a number one key at a time: the field puts each key back through its filter, and a fast run of keys
    /// from XCUITest loses some on the way.
    private func typeNumber(_ number: String, into field: XCUIElement) {
        tap(field)
        if !waitUntil(timeout: 2, { field.hasKeyboardFocus }) { field.tap() }
        for (count, key) in number.enumerated() {
            field.typeText(String(key))
            let typed = String(number.prefix(count + 1))
            XCTAssertTrue(waitUntil { (field.value as? String) == typed },
                          "The field didn't take “\(typed)”: \(app.debugDescription)")
        }
    }

    /// Opens a form's picker menu and picks an entry.
    private func pick(_ entry: String, in title: String) {
        let picker = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", title)).firstMatch
        tap(picker)
        tap(app.buttons[entry].firstMatch)
        XCTAssertTrue(waitUntil { picker.label.contains(entry) || (picker.value as? String) == entry },
                      "\(title) didn't take \(entry): \(app.debugDescription)")
    }

    private func placeholder(_ text: String) -> XCUIElement {
        app.textFields.matching(NSPredicate(format: "placeholderValue == %@", text)).firstMatch
    }

    private func tap(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.waitForExistence(timeout: 10), "No \(element): \(app.debugDescription)",
                      file: file, line: line)
        element.tap()
    }

    /// Types into a field, tapping it again until it has the keyboard.
    private func type(_ text: String, into field: XCUIElement) {
        tap(field)
        if !waitUntil(timeout: 2, { field.hasKeyboardFocus }) { field.tap() }
        field.typeText(text)
        XCTAssertTrue(waitUntil { (field.value as? String)?.contains(text) == true },
                      "The field didn't take “\(text)”: \(app.debugDescription)")
    }
}

private extension XCUIElement {
    var hasKeyboardFocus: Bool { (value(forKey: "hasKeyboardFocus") as? Bool) ?? false }
}
