import XCTest

/// Builds a session's table in Who's here? (R14.12), where the table and the people to seat are on one screen: a
/// person from People sits down in view and stays listed, Undo takes the last seating back, a seat takes another
/// character from its menu, and numbers typed on a seat are on the report. The tests look at the table and the
/// people together, as an iPad shows them. `--demo-report` moves the demo's table into People and reports on a
/// stand-in for paizo.com, so nothing leaves the simulator.
final class WhosHereUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["--demo", "planner", "--demo-report"]
        app.launch()
        tap(app.staticTexts["#7-99: The Goblin Docks"].firstMatch)
        tap(app.buttons["startSession"])
        tap(app.buttons["whosHere"])
    }

    /// A person seated from People is in the table at once and stays listed, marked seated, where another tap
    /// seats no one again (#320). Undo takes back the last seating only (R14.12.6).
    func testAPersonSitsDownInViewAndUndoTakesTheLastOneBack() {
        app.seatInWhosHere("Kyra")
        assertTheTableHolds(["Kyra"])
        XCTAssertTrue(undo.waitForExistence(timeout: 5), "Kyra's seating has no Undo: \(app.debugDescription)")
        app.whosHerePerson("Kyra").tap()
        app.seatInWhosHere("Valeros")
        assertTheTableHolds(["Kyra", "Valeros"])

        undo.tap()
        XCTAssertTrue(waitUntil { !self.table.seatCharacter("Valeros").exists },
                      "Undo left Valeros seated: \(app.debugDescription)")
        assertTheTableHolds(["Kyra"])
        XCTAssertFalse(undo.exists, "Undo is offered for the seating before: \(app.debugDescription)")
        let valeros = app.whosHerePerson("Valeros")
        app.scrollWhosHerePeople(to: valeros)
        XCTAssertTrue(waitUntil { valeros.exists && !valeros.label.hasSuffix("seated") },
                      "Valeros is still marked seated: \(app.debugDescription)")

        app.closeWhosHere()
        XCTAssertTrue(app.seatCharacter("Kyra").waitForExistence(timeout: 5),
                      "Kyra isn't seated on the page: \(app.debugDescription)")
        XCTAssertFalse(app.seatCharacter("Valeros").exists, "Valeros is seated on the page")
    }

    /// A seat's character is a menu (R14.12.5): New Character… gives the person another character, and their
    /// first one is then a pick away.
    func testASeatTakesAnotherCharacterFromItsMenu() {
        app.seatInWhosHere("Kyra")
        tap(table.seatCharacter("Kyra"))
        tap(app.buttons["New Character…"])
        let question = app.alerts["New Character"]
        XCTAssertTrue(question.waitForExistence(timeout: 5), "No question for the name: \(app.debugDescription)")
        type("Nova", into: question.textFields.firstMatch)
        question.buttons["Add"].tap()
        assertTheTableHolds(["Nova"])
        let kyra = app.whosHerePerson("Kyra")
        XCTAssertTrue(waitUntil { kyra.exists && kyra.label.contains("Nova") && kyra.label.hasSuffix("seated") },
                      "Kyra's row doesn't name her new character: \(app.debugDescription)")

        tap(table.seatCharacter("Nova"))
        tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Kyra · level'")).firstMatch)
        assertTheTableHolds(["Kyra"])
    }

    /// What the seats come to (#327) follows them, in Who's here?'s table and on the session's page, and agrees with
    /// the difficulty the Encounters mark "(from points)". The demo's scenario has no typed levels, so it is read at
    /// the assumed 1–4 (R3.2a2): each level 3 character makes 4 CP.
    func testTheSeatsShowWhatTheyComeTo() {
        app.seatInWhosHere("Kyra")
        app.seatInWhosHere("Valeros")
        assertSeatsDifficulty("8 CP · 10–12 CP (nearest) · assumed levels 1–4", in: table)
        app.seatInWhosHere("Merisiel")
        assertTheTableHolds(["Kyra", "Valeros", "Merisiel"])
        assertSeatsDifficulty("12 CP · 10–12 CP · assumed levels 1–4", in: table)
        app.closeWhosHere()

        let page = app.collectionViews.containing(.button, identifier: "whosHere").firstMatch
        assertSeatsDifficulty("12 CP · 10–12 CP · assumed levels 1–4", in: page)
        let fromPoints = app.buttons.matching(NSPredicate(format: "label CONTAINS %@ OR value CONTAINS %@",
                                                          "(from points)", "(from points)")).firstMatch
        for _ in 0..<8 where !(fromPoints.exists && fromPoints.isHittable) { page.swipeUp() }
        XCTAssertTrue(fromPoints.waitForExistence(timeout: 5),
                      "No difficulty is marked from points: \(app.debugDescription)")
        let shown = "\(fromPoints.label) \(fromPoints.value as? String ?? "")"
        XCTAssertTrue(shown.contains("10–12 CP (from points)"), "The points pick another difficulty: \(shown)")
    }

    /// The Org Play ID and character number typed on a new player's seat (#321) are on Report to Paizo, with
    /// nothing typed there.
    func testNumbersTypedOnASeatAreOnTheReport() {
        type("Anna", into: placeholder("Player name"))
        type("Amiri", into: placeholder("Character name"))
        tap(app.buttons["seatNewPlayer"])
        type("234567", into: table.textFields["seatSocietyID.Amiri"])
        type("2345", into: table.textFields["seatCharacterNumber.Amiri"])
        app.closeWhosHere()

        let report = app.buttons["sessionReportToPaizo"]
        let page = app.collectionViews.containing(.button, identifier: "whosHere").firstMatch
        for _ in 0..<8 where !(report.exists && report.isHittable) { page.swipeUp() }
        tap(report)
        XCTAssertTrue(app.buttons["reportSubmit"].waitForExistence(timeout: 5),
                      "The report sheet didn't open: \(app.debugDescription)")
        let societyID = app.textFields["reportSocietyID.Amiri"]
        app.scroll(to: societyID)
        XCTAssertEqual(societyID.value as? String, "234567", "The report lacks the Org Play ID typed on the seat")
        XCTAssertEqual(app.textFields["reportCharacterNumber.Amiri"].value as? String, "2345",
                       "The report lacks the character number typed on the seat")
    }

    // MARK: Helpers

    /// Who's here?'s table, found by its title: the session's page, under the sheet, has the same seats.
    private var table: XCUIElement {
        app.collectionViews.containing(.staticText, identifier: "whosHereTableTitle").firstMatch
    }

    private var undo: XCUIElement { app.buttons["undoSeating"].firstMatch }

    /// The table's title counts its seats, "At the table (2)", and each character seated is a seat's title.
    private func assertTheTableHolds(_ characters: [String], file: StaticString = #filePath, line: UInt = #line) {
        let title = app.staticTexts["whosHereTableTitle"].firstMatch
        let wanted = "at the table (\(characters.count))"
        XCTAssertTrue(waitUntil { title.exists && title.label.lowercased().hasPrefix(wanted) },
                      "The table's title isn't “\(wanted)”: \(app.debugDescription)", file: file, line: line)
        for character in characters {
            XCTAssertTrue(table.seatCharacter(character).waitForExistence(timeout: 5),
                          "\(character) isn't in the table: \(app.debugDescription)", file: file, line: line)
        }
    }

    /// A Form field with a title shows it only as its placeholder.
    private func placeholder(_ text: String) -> XCUIElement {
        app.textFields.matching(NSPredicate(format: "placeholderValue == %@", text)).firstMatch
    }

    private func tap(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.waitForExistence(timeout: 10), "No \(element): \(app.debugDescription)",
                      file: file, line: line)
        element.tap()
    }

    /// Types into a field. With a hardware keyboard an iPad shows a number field's pad in a popover, and the first
    /// tap outside it only closes the popover: the field is tapped again until it has the keyboard.
    private func type(_ text: String, into field: XCUIElement) {
        tap(field)
        if !waitUntil(timeout: 2, { (field.value(forKey: "hasKeyboardFocus") as? Bool) ?? false }) { field.tap() }
        field.typeText(text)
        XCTAssertTrue(waitUntil { (field.value as? String)?.contains(text) == true },
                      "The field didn't take “\(text)”: \(app.debugDescription)")
    }
}
