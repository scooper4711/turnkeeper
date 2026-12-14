import XCTest

/// People (R14.13), the list of everyone at the GM's Society tables: it opens from an event's All People… and
/// from the sidebar, finds a person by character or Org Play ID, adds a person with their first character and
/// shows their page, deletes one after the confirmation, merges a suggested twin, and merges two with different
/// Org Play IDs, whose confirmation names the ID dropped. The people of `--demo-report` have no player names:
/// they are listed as "Unnamed player · 200002 · Kyra". A person's page has `PersonPageUITests`.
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
        app.openPeopleFromTheEvent()
        let event = sidebar.staticTexts["Demo: PFS Season 7"].firstMatch
        reveal(event)
        tap(event)
        XCTAssertTrue(app.eventList.waitForExistence(timeout: 5),
                      "The event didn't come back: \(app.debugDescription)")
        XCTAssertFalse(app.peopleSearch.exists, "People stayed over the event: \(app.debugDescription)")
        let people = app.descendants(matching: .any).matching(identifier: "sidebarPeople").firstMatch
        reveal(people)
        tap(people)
        XCTAssertTrue(app.peopleSearch.waitForExistence(timeout: 5), "The sidebar didn't open People")
        let kyra = app.person(containing: "200002 · Kyra")
        XCTAssertTrue(kyra.waitForExistence(timeout: 5),
                      "People doesn't list the unnamed player with Kyra: \(app.debugDescription)")
        // My Card, the demo's Me (123456), comes first and isn't listed again (R14.13.1).
        XCTAssertTrue(myCard.waitForExistence(timeout: 5), "People has no My Card: \(app.debugDescription)")
        XCTAssertLessThan(myCard.frame.minY, kyra.frame.minY, "My Card isn't above everyone")
        XCTAssertFalse(app.person(containing: "Me as GM").exists, "Me is listed again under My Card")
    }

    /// My Card is in People before there is a Me (R14.13.1). An Org Play ID filled in on it makes Me (R14.3.1), and
    /// a session's GM rows show it under Me (R14.8). The demo without `--demo-report` has no Me and no one in People.
    func testMyCardMakesMeAndASessionReportsAsMe() {
        app.terminate()
        app.launchArguments = ["--demo", "planner"]
        app.launch()
        app.openPeopleFromTheEvent()
        tap(myCard)
        app.enter("123456", into: app.textFields["personSocietyID"].firstMatch)
        // Leaving the field saves it. With a hardware keyboard, as on CI, the number pad is a popover and the first
        // tap only closes it.
        let name = app.textFields["personName"].firstMatch
        name.tap()
        if !waitUntil(timeout: 2, { name.holdsKeyboard }) { name.tap() }
        app.showPeopleList()
        XCTAssertTrue(app.peopleList.staticTexts["Me · 123456"].waitForExistence(timeout: 5),
                      "My Card doesn't show the Org Play ID: \(app.debugDescription)")

        let event = sidebar.staticTexts["Demo: PFS Season 7"].firstMatch
        reveal(event)
        tap(event)
        tap(pastTheSidebar(app.staticTexts["#7-99: The Goblin Docks"].firstMatch))
        tap(app.buttons["startSession"])
        let me = app.segmentedControls["sessionGMChoice"].buttons["Me"]
        let page = app.collectionViews.containing(.button, identifier: "whosHere").firstMatch
        XCTAssertTrue(page.waitForExistence(timeout: 5), "No session page: \(app.debugDescription)")
        for _ in 0..<8 where !(me.exists && me.isHittable) { page.swipeUp() }
        XCTAssertTrue(me.exists && me.isSelected, "The session isn't Me's: \(app.debugDescription)")
        // The read-only ID is one element with its label: "Org Play ID, 123456".
        let shownID = page.staticTexts.matching(NSPredicate(format: "label == 'Org Play ID, 123456'")).firstMatch
        XCTAssertTrue(shownID.exists, "The GM rows lack My Card's ID: \(app.debugDescription)")
    }

    func testAddDeleteAndMergePeople() {
        app.openPeopleFromTheEvent()
        addAndDeleteAPerson()
        mergeASuggestedTwin()
        mergeTwoWithDifferentIDs()
    }

    /// The search finds a person by a character's name and by their Org Play ID (R14.13.1).
    func testSearchFindsAPersonByCharacterAndOrgPlayID() {
        app.openPeopleFromTheEvent()
        app.enter("Merisiel", into: app.peopleSearch)
        XCTAssertTrue(app.person(containing: "200003").waitForExistence(timeout: 5),
                      "Merisiel's player isn't found: \(app.debugDescription)")
        XCTAssertTrue(waitUntil { !app.person(containing: "200002").exists },
                      "The search left Kyra's player in: \(app.debugDescription)")
        tap(app.buttons["Clear Search"].firstMatch)
        app.enter("200002", into: app.peopleSearch)
        XCTAssertTrue(app.person(containing: "Kyra").waitForExistence(timeout: 5),
                      "Kyra's player isn't found by ID: \(app.debugDescription)")
        XCTAssertTrue(waitUntil { !app.person(containing: "200003").exists },
                      "The search left Merisiel's player in: \(app.debugDescription)")
    }

    // MARK: Steps

    /// A person added with a first character has their page shown (R14.13.4), and is deleted after the
    /// confirmation (R14.13.3), which leaves the page.
    private func addAndDeleteAPerson() {
        app.addPerson(NewTestPerson(name: "B. Player", character: "Lini", characterNumber: "2005", level: 4))
        XCTAssertTrue(app.textFields["personCharacterName.Lini"].firstMatch.waitForExistence(timeout: 5),
                      "The page doesn't have the first character: \(app.debugDescription)")
        app.showPeopleList()
        let row = app.person(containing: "B. Player")
        XCTAssertTrue(row.waitForExistence(timeout: 5), "B. Player wasn't added: \(app.debugDescription)")
        app.scrollOnPhone(to: row)
        row.swipeLeft()
        tap(app.buttons["Delete…"].firstMatch)
        tap(app.buttons["Delete B. Player"].firstMatch)
        XCTAssertTrue(waitUntil { !row.exists }, "B. Player wasn't deleted: \(app.debugDescription)")
        // On an iPad the page beside the list goes a moment after the row.
        XCTAssertTrue(waitUntil { !self.app.navigationBars["B. Player"].exists }, "The deleted person's page stayed")
    }

    /// A person with Ezren's player's Org Play ID is suggested as the same person, and merging leaves one with
    /// that ID, who has the name typed.
    private func mergeASuggestedTwin() {
        app.addPerson(NewTestPerson(name: "A. Player", societyID: "200001"))
        app.showPeopleList()
        let suggestions = app.staticTexts["These look like the same person"].firstMatch
        XCTAssertTrue(suggestions.waitForExistence(timeout: 5), "No suggested merge: \(app.debugDescription)")
        tap(app.buttons["mergeSuggestion"].firstMatch)
        tap(app.buttons["Merge People"].firstMatch)
        XCTAssertTrue(waitUntil { !suggestions.exists }, "The suggestion stayed: \(app.debugDescription)")
        XCTAssertEqual(app.people(containing: "200001").count, 1,
                       "Not one person with the ID: \(app.debugDescription)")
        XCTAssertTrue(app.person(containing: "A. Player · 200001").exists,
                      "The one kept didn't take the name: \(app.debugDescription)")
    }

    /// Kyra's and Merisiel's players have different Org Play IDs, and nothing else conflicts: the form asks only
    /// whose ID to keep, starting on the first's, the confirmation names the other's as dropped, and one is left.
    private func mergeTwoWithDifferentIDs() {
        app.showPeopleList()
        tap(app.buttons["Merge Two…"].firstMatch)
        pick("Unnamed player · 200002 · Kyra", in: "Person")
        pick("Unnamed player · 200003 · Merisiel", in: "Same person as")
        let asks = app.staticTexts.matching(NSPredicate(format: "label ==[c] 'They differ: keep whose?'")).firstMatch
        XCTAssertTrue(asks.waitForExistence(timeout: 5),
                      "The form doesn't ask about the IDs: \(app.debugDescription)")
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Name'")).firstMatch.exists,
                       "The form asks about names that don't conflict: \(app.debugDescription)")
        tap(app.buttons["Merge…"].firstMatch)
        let dropped = app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'is dropped'")).firstMatch
        XCTAssertTrue(dropped.waitForExistence(timeout: 5), "The dropped ID isn't named: \(app.debugDescription)")
        XCTAssertTrue(dropped.label.contains("200003"), "The second's number isn't the one dropped: \(dropped.label)")
        tap(app.buttons["Merge People"].firstMatch)
        XCTAssertTrue(waitUntil { !app.navigationBars["Merge Two People"].exists },
                      "Merging didn't close the form: \(app.debugDescription)")
        let kept = ["200002", "200003"].filter { app.person(containing: $0).exists }
        XCTAssertEqual(kept, ["200002"], "The first's ID wasn't the one kept: \(app.debugDescription)")
    }

    // MARK: Helpers

    /// My Card, first in People.
    private var myCard: XCUIElement {
        app.descendants(matching: .any).matching(identifier: "myCard").firstMatch
    }

    /// A row of the list, once the sidebar doesn't lie over it. On an iPad in portrait, as on CI, the sidebar
    /// covers the list and stays after a row of it is picked: a GM closes it with a tap on the page beside it.
    private func pastTheSidebar(_ row: XCUIElement) -> XCUIElement {
        XCTAssertTrue(row.waitForExistence(timeout: 5), "No \(row): \(app.debugDescription)")
        let covers = { self.sidebar.exists && self.sidebar.frame.maxX > row.frame.minX }
        if covers() {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.5)).tap()
            XCTAssertTrue(waitUntil { !covers() }, "The sidebar stayed over the list: \(app.debugDescription)")
        }
        return row
    }

    private var sidebar: XCUIElement {
        app.collectionViews.containing(.any, identifier: "sidebarPeople").firstMatch
    }

    /// Goes back until a row of the sidebar can be tapped: the sidebar is behind the lists on an iPhone, and may
    /// be hidden on an upright iPad.
    private func reveal(_ row: XCUIElement) {
        for _ in 0..<3 where !(row.exists && row.isHittable) { app.goBack() }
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
}
