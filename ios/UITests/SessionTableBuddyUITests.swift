import XCTest

/// Seats a Table Buddy in an Org Play session (R14.27): Add a Table Buddy at Who's here?, the level the Guide gives
/// offered (never made) when players sit down or leave, a fight run with it, and Report to Paizo without it. The
/// demo's scenario uses Challenge Points and has no typed levels, so it is read at the assumed 1–4 (R3.2a2) and the
/// Guide's "Adding Pregens" chart gives the level: Kyra and Valeros at level 3 make 8 CP, level 3; a new player at
/// level 1 makes three PCs at 10 CP, level 1. A second test gives a person an iconic as their character, which is no
/// Table Buddy.
final class SessionTableBuddyUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["--demo", "planner", "--demo-report"]
        app.launch()
    }

    func testATableBuddyIsOfferedLevelsAndIsNotReported() {
        startSession()
        seatPlayersAndATableBuddy()
        seatANewPlayerAndChangeTheTableBuddysLevel()
        unseatTheNewPlayerAndKeepTheTableBuddysLevel()
        runAndEndAFight()
        reportWithoutTheTableBuddy()
    }

    /// Someone playing an iconic as their character is a person, seated at the GM's level and reported (R14.27.3):
    /// not a Table Buddy.
    func testAPersonPlaysAnIconicAndIsReported() {
        startSession()
        tap(app.buttons["whosHere"])
        type("Ben", into: placeholder("Player name"))
        tap(app.buttons["newPlayerPlaysIconic"])
        let menu = app.buttons["iconicLevel"]
        XCTAssertTrue(menu.waitForExistence(timeout: 5), "No level for the iconic: \(app.debugDescription)")
        let raised = (Int(menu.value as? String ?? "") ?? 0) + 1
        app.pickLevel(raised, from: menu)
        pickIconic("Amiri")

        // A person from People, by the visible … menu on their row.
        app.scrollWhosHerePeople(to: app.buttons["whosHereMore.Kyra"])
        tap(app.buttons["whosHereMore.Kyra"])
        // Not the New player section's button of the same name.
        tap(app.buttons.matching(NSPredicate(format: "label == %@ AND identifier != %@", "Play an Iconic…",
                                             "newPlayerPlaysIconic")).firstMatch)
        pickIconic("Ezren")
        app.closeWhosHere()

        // On the page a seat's character is a menu, and its player the text under it.
        XCTAssertTrue(sessionPage.staticTexts["Ben"].firstMatch.waitForExistence(timeout: 5),
                      "Ben isn't seated: \(app.debugDescription)")
        for name in ["Amiri", "Ezren"] {
            XCTAssertTrue(app.seatCharacter(name).waitForExistence(timeout: 5),
                          "\(name) isn't seated: \(app.debugDescription)")
        }
        XCTAssertEqual(level(of: "Amiri"), "\(raised)", "Ben isn't at level \(raised)")
        XCTAssertFalse(sessionPage.staticTexts["Table Buddy · not reported"].exists,
                       "Ben's iconic is marked a Table Buddy: \(app.debugDescription)")
        openTheReportAndFindTheIconics()
    }

    /// Opens Report to Paizo, where Ben's and Kyra's players are on iconics and so are reported.
    private func openTheReportAndFindTheIconics() {
        let report = app.buttons["sessionReportToPaizo"]
        scrollSession(to: report)
        tap(report)
        XCTAssertTrue(app.buttons["reportSubmit"].waitForExistence(timeout: 5),
                      "The report sheet didn't open: \(app.debugDescription)")
        // The GM's rows come first, and the sheet's form makes a row only once it scrolls into view.
        let amiriRow = app.textFields["reportSocietyID.Amiri"]
        app.scroll(to: amiriRow)
        XCTAssertTrue(amiriRow.exists, "Ben's iconic isn't on the report: \(app.debugDescription)")
        XCTAssertTrue(app.textFields["reportCharacterNumber.Amiri"].exists, "Ben's iconic has no number to type")
        let ezrenRow = app.textFields["reportSocietyID.Ezren"]
        app.scroll(to: ezrenRow)
        XCTAssertTrue(ezrenRow.exists, "Kyra's player on Ezren isn't on the report: \(app.debugDescription)")
    }

    /// Taps an iconic in the Play an Iconic picker, whose list has the level menu, and waits for it to close.
    private func pickIconic(_ name: String) {
        let picker = app.collectionViews.containing(.button, identifier: "iconicLevel").firstMatch
        XCTAssertTrue(picker.waitForExistence(timeout: 5), "The iconic picker isn't open: \(app.debugDescription)")
        let row = picker.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch
        tap(row)
        XCTAssertTrue(waitUntil { !picker.exists }, "The iconic picker stayed open: \(app.debugDescription)")
    }

    private func startSession() {
        tap(app.staticTexts["#7-99: The Goblin Docks"].firstMatch)
        tap(app.buttons["startSession"])
        XCTAssertTrue(app.buttons["whosHere"].waitForExistence(timeout: 5),
                      "Start Session didn't open the session: \(app.debugDescription)")
    }

    /// Kyra and Valeros at level 3, then Amiri from the pregens, seated at the chart's level 3 with no person. Who's
    /// here? says the level is the Guide's, and the seats' points name Amiri, there and on the session's page.
    private func seatPlayersAndATableBuddy() {
        tap(app.buttons["whosHere"])
        for name in ["Kyra", "Valeros"] { app.seatInWhosHere(name) }
        let add = app.buttons["addTableBuddy"]
        app.scroll(to: add)
        let note = app.staticTexts["tableBuddyNote"].firstMatch
        XCTAssertTrue(note.waitForExistence(timeout: 5) && note.label.contains("level 3 by the Guide"),
                      "The note doesn't give the chart's level 3: \(app.debugDescription)")
        tap(add)
        let amiri = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Amiri'")).firstMatch
        tap(amiri)
        XCTAssertTrue(waitUntil { !amiri.exists }, "The pregen picker stayed open: \(app.debugDescription)")
        // 4 + 4 + 4 CP from the assumed lowest level 1.
        assertSeatsDifficulty("12 CP (Amiri at level 3) · 10–12 CP · assumed levels 1–4", in: whosHereTable)
        app.closeWhosHere()

        XCTAssertTrue(sessionPage.staticTexts["Amiri"].firstMatch.waitForExistence(timeout: 5),
                      "Amiri isn't seated: \(app.debugDescription)")
        XCTAssertTrue(sessionPage.staticTexts["Table Buddy · not reported"].exists,
                      "Amiri's seat isn't marked a Table Buddy: \(app.debugDescription)")
        XCTAssertEqual(level(of: "Amiri"), "3", "Amiri isn't at the chart's level 3: \(app.debugDescription)")
        XCTAssertFalse(offer.exists, "A level is offered right after seating: \(offer.label)")
        assertSeatsDifficulty("12 CP (Amiri at level 3) · 10–12 CP · assumed levels 1–4", in: sessionPage)
    }

    /// A new player at level 1 makes three PCs at 10 CP, the chart's level 1: offered, and taken with Change.
    private func seatANewPlayerAndChangeTheTableBuddysLevel() {
        tap(app.buttons["whosHere"])
        type("Anna", into: placeholder("Player name"))
        type("Aria", into: placeholder("Character name"))
        tap(app.buttons["seatNewPlayer"])
        // Who's here? shows the offer in its table too, as the player sits down.
        XCTAssertTrue(offer.waitForExistence(timeout: 5), "No level offered at Who's here?: \(app.debugDescription)")
        app.closeWhosHere()

        XCTAssertTrue(offer.waitForExistence(timeout: 5), "No level offered: \(app.debugDescription)")
        XCTAssertEqual(offer.label, "Table Buddy Amiri should be level 1")
        tap(app.buttons["changeTableBuddyLevel"])
        XCTAssertTrue(waitUntil { !self.offer.exists }, "The offer stayed after Change: \(app.debugDescription)")
        XCTAssertTrue(waitUntil { self.level(of: "Amiri") == "1" }, "Change didn't put Amiri at 1")
        for name in ["Kyra", "Valeros"] {
            XCTAssertEqual(level(of: name), "3", "\(name) isn't at level 3: \(app.debugDescription)")
        }
    }

    /// Aria leaving, by her seat's Remove button, makes the chart's level 3 again: offered, and turned down with Keep.
    private func unseatTheNewPlayerAndKeepTheTableBuddysLevel() {
        let remove = sessionPage.buttons["Remove Aria from Session"]
        scrollSession(to: remove)
        tap(remove)
        XCTAssertTrue(waitUntil { !self.app.seatCharacter("Aria").exists },
                      "Aria is still seated: \(app.debugDescription)")

        XCTAssertTrue(offer.waitForExistence(timeout: 5), "No level offered: \(app.debugDescription)")
        XCTAssertEqual(offer.label, "Table Buddy Amiri should be level 3")
        tap(app.buttons["keepTableBuddyLevel"])
        XCTAssertTrue(waitUntil { !self.offer.exists }, "The offer stayed after Keep: \(app.debugDescription)")
        // Amiri stays at 1, Kyra and Valeros at 3.
        for (name, expected) in [("Amiri", "1"), ("Kyra", "3"), ("Valeros", "3")] {
            XCTAssertEqual(level(of: name), expected, "Keep changed \(name)'s level: \(app.debugDescription)")
        }
    }

    /// A fight from the session's grid, with Amiri at the table, ended.
    private func runAndEndAFight() {
        let cell = app.buttons["runFight.A: Ambush on the Docks.16–18 CP"]
        scrollSession(to: cell)
        tap(cell)
        let begin = app.buttons["Begin Combat"]
        XCTAssertTrue(begin.waitForExistence(timeout: 15), "The fight didn't open: \(app.debugDescription)")
        begin.tap()
        let anyway = app.alerts.buttons["Begin Anyway"]
        if anyway.waitForExistence(timeout: 5) { anyway.tap() }
        if app.buttons["Got It"].waitForExistence(timeout: 3) { app.buttons["Got It"].tap() }
        tap(app.buttons["Fight"])
        tap(app.buttons["End Combat"])
        let notNow = app.alerts.buttons["Not Now"]
        if notNow.waitForExistence(timeout: 3) { notNow.tap() }
        XCTAssertTrue(app.buttons["whosHere"].waitForExistence(timeout: 10),
                      "End Combat didn't go back to the session: \(app.debugDescription)")
    }

    /// The report sheet has a row for each player and none for the Table Buddy (R14.27.1).
    private func reportWithoutTheTableBuddy() {
        let report = app.buttons["sessionReportToPaizo"]
        scrollSession(to: report)
        tap(report)
        XCTAssertTrue(app.buttons["reportSubmit"].waitForExistence(timeout: 5),
                      "The report sheet didn't open: \(app.debugDescription)")
        let kyra = app.textFields["reportSocietyID.Kyra"]
        app.scroll(to: kyra)
        XCTAssertTrue(kyra.exists, "Kyra isn't on the report: \(app.debugDescription)")
        XCTAssertFalse(app.textFields["reportSocietyID.Amiri"].exists, "The Table Buddy is on the report")
        XCTAssertFalse(app.textFields["reportCharacterNumber.Amiri"].exists, "The Table Buddy is on the report")
    }

    // MARK: Helpers

    /// The session's page, not the event's list beside it, which lists People by the same names.
    private var sessionPage: XCUIElement {
        app.collectionViews.containing(.button, identifier: "whosHere").firstMatch
    }

    /// Who's here?'s table, found by its title: the session's page, under the sheet, has the same seats.
    private var whosHereTable: XCUIElement {
        app.collectionViews.containing(.staticText, identifier: "whosHereTableTitle").firstMatch
    }

    private var offer: XCUIElement { app.staticTexts["tableBuddyLevelOffer"].firstMatch }

    /// The level a seat's level menu shows on the session's page, found by its character; nil when the seat isn't
    /// in view. The seats are told apart by `seatLevel.<character>`.
    private func level(of character: String) -> String? {
        let menu = sessionPage.buttons["seatLevel.\(character)"].firstMatch
        return menu.exists ? menu.value as? String : nil
    }

    /// Swipes the session's page until the element is on screen.
    private func scrollSession(to element: XCUIElement) {
        for _ in 0..<8 where !(element.exists && element.isHittable) { sessionPage.swipeUp() }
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

    private func type(_ text: String, into field: XCUIElement) {
        tap(field)
        field.typeText(text)
        XCTAssertTrue(waitUntil { (field.value as? String)?.contains(text) == true },
                      "The field didn't take “\(text)”: \(app.debugDescription)")
    }
}
