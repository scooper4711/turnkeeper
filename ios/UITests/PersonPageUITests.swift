import XCTest

/// A person's page in People (R14.13.6): naming an unnamed player, a character's level and faction from their
/// menus, an Org Play ID, adding a character and removing one, and Delete Person…. What is typed is saved when
/// its field is left or the page shows someone else, so each test looks for it in the list or on the page again.
final class PersonPageUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["--demo", "planner", "--demo-report"]
        app.launch()
    }

    /// Kyra's player has no name: the GM types one and picks Kyra's level and faction. Showing another person
    /// saves the name, which the list then shows, and the page has it all when it is shown again.
    func testNamingAnUnnamedPlayerAndPickingALevelAndAFaction() {
        app.openPeopleFromTheEvent()
        app.showPage(ofPersonContaining: "200002 · Kyra")
        app.enter("C. Player", into: app.textFields["personName"].firstMatch)
        app.scrollOnPhone(to: levelMenu("Kyra"))
        app.pickLevel(7, from: levelMenu("Kyra"))
        pickFaction("Radiant Oath", for: "Kyra")

        showAnotherPerson("200003 · Merisiel")
        XCTAssertTrue(app.person(containing: "C. Player · 200002").appears(within: 5),
                      "The list doesn't show the typed name: \(app.debugDescription)")
        XCTAssertFalse(app.person(containing: "200002 · Kyra").exists,
                       "Kyra's player is still listed as unnamed: \(app.debugDescription)")

        app.showPage(ofPersonContaining: "C. Player · 200002")
        let name = app.textFields["personName"].firstMatch
        XCTAssertTrue(waitUntil { name.value as? String == "C. Player" },
                      "The page doesn't have the name: \(String(describing: name.value))")
        app.scrollOnPhone(to: levelMenu("Kyra"))
        XCTAssertEqual(levelMenu("Kyra").value as? String, "7", "The level wasn't saved")
        XCTAssertEqual(factionMenu("Kyra").value as? String, "Radiant Oath", "The faction wasn't saved")
    }

    /// A name typed and the page left at once, with the keyboard still in the field, is in the list and on the page
    /// when it is opened again (#419): on an iPhone by going back, on an iPad by picking another person.
    func testANameIsKeptWhenThePageIsLeftWhileTyping() {
        app.openPeopleFromTheEvent()
        app.showPage(ofPersonContaining: "200002 · Kyra")
        app.enter("C. Player", into: app.textFields["personName"].firstMatch)

        if TestDevice.isPhone { app.goBack() } else { app.showPage(ofPersonContaining: "200003 · Merisiel") }
        XCTAssertTrue(app.person(containing: "C. Player · 200002").appears(within: 5),
                      "The list doesn't show the typed name: \(app.debugDescription)")
        app.showPage(ofPersonContaining: "C. Player · 200002")
        let name = app.textFields["personName"].firstMatch
        XCTAssertTrue(waitUntil { name.value as? String == "C. Player" },
                      "The page doesn't have the name: \(String(describing: name.value))")
    }

    /// A new person's page takes an Org Play ID, which the list shows, a second character, which is theirs once it
    /// has a name, and loses the first one after the confirmation (R14.13.3). Delete Person… leaves the page.
    func testEditingAPersonsOrgPlayIDAndCharacters() {
        app.openPeopleFromTheEvent()
        app.addPerson(NewTestPerson(name: "B. Player", character: "Lini", characterNumber: "2005", level: 4))
        XCTAssertTrue(waitUntil { levelMenu("Lini").exists && levelMenu("Lini").value as? String == "4" },
                      "The first character's level isn't the one picked: \(app.debugDescription)")

        addCharacter("Harsk")
        app.enter("345678", into: app.textFields["personSocietyID"].firstMatch)
        // Leaving the page, as an iPhone does to see the list, or the field, saves the ID.
        if TestDevice.isPhone { app.showPeopleList() } else { leaveTheNumberField() }
        XCTAssertTrue(app.person(containing: "B. Player · 345678").appears(within: 5),
                      "The list doesn't show the typed Org Play ID: \(app.debugDescription)")
        if TestDevice.isPhone { app.showPage(ofPersonContaining: "B. Player · 345678") }

        removeCharacter("Lini")
        XCTAssertTrue(characterName("Harsk").exists, "Removing Lini took Harsk too: \(app.debugDescription)")
        deleteThePerson("B. Player")
    }

    // MARK: Steps

    /// Add Character puts the keyboard in a new row's name; the character is the person's, and its fields are
    /// named after it, once the name field is left.
    private func addCharacter(_ name: String) {
        let add = app.buttons["addCharacter"].firstMatch
        app.scrollOnPhone(to: add)
        tap(add)
        let field = characterName("")
        XCTAssertTrue(field.appears(within: 5), "No row for the new character: \(app.debugDescription)")
        app.scrollOnPhone(to: field)
        app.enter(name, into: field)
        // An iPhone's page has scrolled down to the new row, and the name field above it is off screen.
        let personName = app.textFields["personName"].firstMatch
        if TestDevice.isPhone { personName.bringIntoView { app.swipeDown() } }
        tap(personName)
        XCTAssertTrue(characterName(name).appears(within: 5),
                      "\(name) wasn't saved as a character: \(app.debugDescription)")
    }

    /// Leaves a number field for the name field. With a hardware keyboard the number pad is a popover, which the
    /// first tap outside only closes.
    private func leaveTheNumberField() {
        let name = app.textFields["personName"].firstMatch
        tap(name)
        if !waitUntil(timeout: 2, { name.hasKeyboardFocus }) { name.tap() }
    }

    private func removeCharacter(_ name: String) {
        let remove = app.buttons["Remove \(name)…"].firstMatch
        app.scrollOnPhone(to: remove)
        tap(remove)
        // After a number field the first tap may only have closed its pad.
        let confirm = app.buttons["Remove \(name)"].firstMatch
        if !confirm.appears(within: 2) { remove.tap() }
        tap(confirm)
        XCTAssertTrue(waitUntil { !characterName(name).exists }, "\(name) wasn't removed: \(app.debugDescription)")
    }

    private func deleteThePerson(_ name: String) {
        let delete = app.buttons["deletePerson"].firstMatch
        app.scrollOnPhone(to: delete)
        tap(delete)
        tap(app.buttons["Delete \(name)"].firstMatch)
        XCTAssertTrue(waitUntil { !app.textFields["personName"].firstMatch.exists },
                      "The deleted person's page stayed: \(app.debugDescription)")
        XCTAssertTrue(waitUntil { app.peopleSearch.exists && !app.person(containing: name).exists },
                      "\(name) is still in People: \(app.debugDescription)")
    }

    /// Shows another person's page, which saves what was typed for the one before: beside the list on an iPad,
    /// and by way of the list on an iPhone.
    private func showAnotherPerson(_ text: String) {
        app.showPeopleList()
        app.showPage(ofPersonContaining: text)
        app.showPeopleList()
    }

    private func pickFaction(_ faction: String, for character: String) {
        let menu = factionMenu(character)
        tap(menu)
        tap(app.buttons[faction].firstMatch)
        XCTAssertTrue(waitUntil { menu.value as? String == faction },
                      "\(character)'s faction isn't \(faction): \(String(describing: menu.value))")
    }

    // MARK: Helpers

    /// A character's name field, by the name it is stored under; a character just added has none yet.
    private func characterName(_ name: String) -> XCUIElement {
        app.textFields["personCharacterName.\(name)"].firstMatch
    }

    private func levelMenu(_ character: String) -> XCUIElement {
        app.buttons["personLevel.\(character)"].firstMatch
    }

    private func factionMenu(_ character: String) -> XCUIElement {
        app.buttons["personFaction.\(character)"].firstMatch
    }

    private func tap(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.appears(within: 10), "No \(element): \(app.debugDescription)",
                      file: file, line: line)
        element.tap()
    }
}

private extension XCUIElement {
    var hasKeyboardFocus: Bool { (value(forKey: "hasKeyboardFocus") as? Bool) ?? false }
}
