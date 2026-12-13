import XCTest

/// People (R14.13), the list of everyone at the GM's Society tables: it opens from an event's All People… and
/// from the sidebar, adds a person with their first character and shows their page, deletes one after the
/// confirmation, merges a suggested twin, and merges two with different Org Play IDs, whose confirmation names
/// the ID dropped. `--demo-report` moves the demo's table into People, with made-up Org Play IDs 200000 to
/// 200003 and no player names: they are listed as "Unnamed player · 200002 · Kyra".
final class AllPeopleUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["--demo", "planner", "--demo-report"]
        app.launch()
    }

    /// All People… in an event's list goes to People; the sidebar leaves it for the event and comes back to it.
    func testPeopleOpensFromAnEventAndFromTheSidebar() {
        openPeopleFromTheEvent()
        let event = sidebar.staticTexts["Demo: PFS Season 7"].firstMatch
        reveal(event)
        tap(event)
        XCTAssertTrue(eventList.waitForExistence(timeout: 5), "The event didn't come back: \(app.debugDescription)")
        XCTAssertFalse(peopleSearch.exists, "People stayed over the event: \(app.debugDescription)")
        let people = app.descendants(matching: .any).matching(identifier: "sidebarPeople").firstMatch
        reveal(people)
        tap(people)
        XCTAssertTrue(peopleSearch.waitForExistence(timeout: 5), "The sidebar didn't open People")
        XCTAssertTrue(person(containing: "200002 · Kyra").waitForExistence(timeout: 5),
                      "People doesn't list the unnamed player with Kyra: \(app.debugDescription)")
    }

    func testAddDeleteAndMergePeople() {
        openPeopleFromTheEvent()
        addAndDeleteAPerson()
        mergeASuggestedTwin()
        mergeTwoWithDifferentIDs()
    }

    /// The search finds a person by a character's name and by their Org Play ID (R14.13.1).
    func testSearchFindsAPersonByCharacterAndOrgPlayID() {
        openPeopleFromTheEvent()
        type("Merisiel", into: peopleSearch)
        XCTAssertTrue(person(containing: "200003").waitForExistence(timeout: 5), "Merisiel's player isn't found")
        XCTAssertTrue(waitUntil { !person(containing: "200002").exists },
                      "The search left Kyra's player in: \(app.debugDescription)")
        tap(app.buttons["Clear Search"].firstMatch)
        type("200002", into: peopleSearch)
        XCTAssertTrue(person(containing: "Kyra").waitForExistence(timeout: 5), "Kyra's player isn't found by ID")
        XCTAssertTrue(waitUntil { !person(containing: "200003").exists },
                      "The search left Merisiel's player in: \(app.debugDescription)")
    }

    // MARK: Steps

    private func openPeopleFromTheEvent() {
        app.showCampaignList()
        XCTAssertTrue(eventList.waitForExistence(timeout: 10), "No People section: \(app.debugDescription)")
        let allPeople = eventList.buttons["All People…"]
        scrollOnPhone(to: allPeople)
        tap(allPeople)
        XCTAssertTrue(peopleSearch.waitForExistence(timeout: 5), "People didn't open: \(app.debugDescription)")
    }

    /// A person added with a first character has their page shown (R14.13.4), and is deleted after the
    /// confirmation (R14.13.3), which leaves the page.
    private func addAndDeleteAPerson() {
        addPerson(NewPerson(name: "B. Player", character: "Lini", characterNumber: "2005", level: 4))
        showPeopleList()
        let row = person(containing: "B. Player")
        XCTAssertTrue(row.waitForExistence(timeout: 5), "B. Player wasn't added: \(app.debugDescription)")
        scrollOnPhone(to: row)
        row.swipeLeft()
        tap(app.buttons["Delete…"].firstMatch)
        tap(app.buttons["Delete B. Player"].firstMatch)
        XCTAssertTrue(waitUntil { !row.exists }, "B. Player wasn't deleted: \(app.debugDescription)")
        XCTAssertFalse(app.navigationBars["B. Player"].exists, "The deleted person's page stayed")
    }

    /// A person with Ezren's player's Org Play ID is suggested as the same person, and merging leaves one with
    /// that ID, who has the name typed.
    private func mergeASuggestedTwin() {
        addPerson(NewPerson(name: "A. Player", societyID: "200001"))
        showPeopleList()
        let suggestions = app.staticTexts["These look like the same person"].firstMatch
        XCTAssertTrue(suggestions.waitForExistence(timeout: 5), "No suggested merge: \(app.debugDescription)")
        tap(app.buttons["mergeSuggestion"].firstMatch)
        tap(app.buttons["Merge People"].firstMatch)
        XCTAssertTrue(waitUntil { !suggestions.exists }, "The suggestion stayed: \(app.debugDescription)")
        XCTAssertEqual(people(containing: "200001").count, 1, "Not one person with the ID: \(app.debugDescription)")
        XCTAssertTrue(person(containing: "A. Player · 200001").exists,
                      "The one kept didn't take the name: \(app.debugDescription)")
    }

    /// Kyra's and Merisiel's players have different Org Play IDs: the confirmation says, before the merge, which
    /// one is dropped.
    private func mergeTwoWithDifferentIDs() {
        showPeopleList()
        tap(app.buttons["Merge Two…"].firstMatch)
        pick("Unnamed player · 200002 · Kyra", in: "Person")
        pick("Unnamed player · 200003 · Merisiel", in: "Same person as")
        tap(app.buttons["Merge…"].firstMatch)
        let dropped = app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'is dropped'")).firstMatch
        XCTAssertTrue(dropped.waitForExistence(timeout: 5), "The dropped ID isn't named: \(app.debugDescription)")
        XCTAssertTrue(dropped.label.contains("200002") || dropped.label.contains("200003"),
                      "The dropped number isn't named: \(dropped.label)")
        tap(app.buttons["Merge People"].firstMatch)
        XCTAssertTrue(waitUntil { !app.navigationBars["Merge Two People"].exists },
                      "Merging didn't close the form: \(app.debugDescription)")
        let kept = ["200002", "200003"].filter { person(containing: $0).exists }
        XCTAssertEqual(kept.count, 1, "Not one of the two is left: \(app.debugDescription)")
    }

    // MARK: Helpers

    /// What Add Person's form is filled with.
    private struct NewPerson {
        var name: String
        var societyID = ""
        var character = ""
        var characterNumber = ""
        var level = 1
    }

    /// Add Person, filled in, then Add: the new person's page shows. The level is picked before the numbers are
    /// typed, and Add is tapped again while the form is still there: with a hardware keyboard a number field's
    /// pad is a popover, which the first tap outside only closes.
    private func addPerson(_ person: NewPerson) {
        tap(app.buttons["Add Person"].firstMatch)
        type(person.name, into: app.textFields["newPersonName"].firstMatch)
        if !person.character.isEmpty {
            type(person.character, into: app.textFields["newPersonCharacter"].firstMatch)
            app.pickLevel(person.level, from: app.buttons["newPersonLevel"].firstMatch)
        }
        if !person.societyID.isEmpty {
            typeNumber(person.societyID, into: app.textFields["newPersonSocietyID"].firstMatch)
        }
        if !person.characterNumber.isEmpty {
            typeNumber(person.characterNumber, into: app.textFields["newPersonCharacterNumber"].firstMatch)
        }
        let add = app.navigationBars["Add Person"].buttons["Add"]
        tap(add)
        if !waitUntil(timeout: 2, { !add.exists }), add.exists { add.tap() }
        XCTAssertTrue(app.navigationBars[person.name].waitForExistence(timeout: 5),
                      "\(person.name)'s page didn't show: \(app.debugDescription)")
    }

    /// The event's list, not a page beside it.
    private var eventList: XCUIElement {
        app.collectionViews.containing(NSPredicate(format: "label == 'All People…'")).firstMatch
    }

    /// The list of People, not a person's page beside it.
    private var peopleList: XCUIElement {
        app.collectionViews.containing(.textField, identifier: "peopleSearch").firstMatch
    }

    private var peopleSearch: XCUIElement { app.textFields["peopleSearch"].firstMatch }

    private var sidebar: XCUIElement {
        app.collectionViews.containing(.any, identifier: "sidebarPeople").firstMatch
    }

    /// The people in the list whose row has the text, such as an Org Play ID.
    private func people(containing text: String) -> XCUIElementQuery {
        peopleList.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", text))
    }

    private func person(containing text: String) -> XCUIElement {
        people(containing: text).firstMatch
    }

    /// From a person's page back to the list of People: on an iPhone they are one behind the other.
    private func showPeopleList() {
        guard TestDevice.isPhone, !peopleSearch.exists else { return }
        app.goBack()
    }

    /// Swipes up to a row below the fold of an iPhone's one column. On an iPad the lists show whole, and a swipe
    /// on the app's middle would move the page beside them.
    private func scrollOnPhone(to element: XCUIElement) {
        if TestDevice.isPhone { app.scroll(to: element) }
    }

    /// Goes back until a row of the sidebar can be tapped: the sidebar is behind the lists on an iPhone, and may
    /// be hidden on an upright iPad.
    private func reveal(_ row: XCUIElement) {
        for _ in 0..<3 where !(row.exists && row.isHittable) { app.goBack() }
    }

    /// Types a number at full speed, as a GM at the table does (#267).
    private func typeNumber(_ number: String, into field: XCUIElement) {
        tap(field)
        if !waitUntil(timeout: 2, { field.hasKeyboardFocus }) { field.tap() }
        field.typeText(number)
        XCTAssertTrue(waitUntil { (field.value as? String) == number },
                      "The field didn't take “\(number)”: \(String(describing: field.value))")
    }

    /// Opens a form's picker menu and picks an entry.
    private func pick(_ entry: String, in title: String) {
        let picker = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", title)).firstMatch
        tap(picker)
        tap(app.buttons[entry].firstMatch)
        XCTAssertTrue(waitUntil { picker.label.contains(entry) || (picker.value as? String) == entry },
                      "\(title) didn't take \(entry): \(app.debugDescription)")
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
