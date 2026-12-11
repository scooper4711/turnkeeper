import XCTest

/// Seats a Table Buddy in an Org Play session (R14.27): Add a Table Buddy at Who's here?, the level the Guide gives
/// offered (never made) when players sit down or leave, a fight run with it, and Report to Paizo without it. The
/// demo's scenario has no levels, so the Guide's level is the one most players play at: the new player's 1, then
/// Kyra's and Valeros's 3. A second test gives a person an iconic as their character, which is no Table Buddy.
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
        seatANewPlayerAndATableBuddy()
        seatPlayersAndChangeTheTableBuddysLevel()
        unseatAPlayerAndKeepTheTableBuddysLevel()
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
        let level = app.steppers["iconicLevel"]
        XCTAssertTrue(level.waitForExistence(timeout: 5), "No level for the iconic: \(app.debugDescription)")
        let raised = (Int(level.label.dropFirst("Level ".count)) ?? 0) + 1
        // A stepper with an identifier names its buttons after it.
        tap(app.buttons["iconicLevel-Increment"])
        XCTAssertTrue(waitUntil { level.label == "Level \(raised)" }, "The level didn't go up: \(level.label)")
        pickIconic("Amiri")

        // A person from People, by the visible … menu on their row.
        app.scroll(to: app.buttons["whosHereMore.Kyra"])
        tap(app.buttons["whosHereMore.Kyra"])
        // Not the New player section's button of the same name.
        tap(app.buttons.matching(NSPredicate(format: "label == %@ AND identifier != %@", "Play an Iconic…",
                                             "newPlayerPlaysIconic")).firstMatch)
        pickIconic("Ezren")
        app.navigationBars["Who's here?"].buttons["Done"].tap()

        for name in ["Ben", "Amiri", "Ezren"] {
            XCTAssertTrue(sessionPage.staticTexts[name].firstMatch.waitForExistence(timeout: 5),
                          "\(name) isn't seated: \(app.debugDescription)")
        }
        XCTAssertTrue(sessionPage.steppers["Level \(raised)"].exists, "Ben isn't at level \(raised)")
        XCTAssertFalse(sessionPage.staticTexts["Table Buddy · not reported"].exists,
                       "Ben's iconic is marked a Table Buddy: \(app.debugDescription)")
        openTheReportAndFindTheIconics()
    }

    /// Opens Report to Paizo, where Ben's and Kyra's players are on iconics and so are reported.
    private func openTheReportAndFindTheIconics() {
        let report = app.buttons["sessionReportToPaizo"]
        scrollSession(to: report)
        tap(report)
        let amiriRow = app.textFields["reportSocietyID.Amiri"]
        XCTAssertTrue(amiriRow.waitForExistence(timeout: 5), "The report sheet didn't open: \(app.debugDescription)")
        XCTAssertTrue(app.textFields["reportCharacterNumber.Amiri"].exists, "Ben's iconic has no number to type")
        let ezrenRow = app.textFields["reportSocietyID.Ezren"]
        app.scroll(to: ezrenRow)
        XCTAssertTrue(ezrenRow.exists, "Kyra's player on Ezren isn't on the report: \(app.debugDescription)")
    }

    /// Taps an iconic in the Play an Iconic picker, whose list has the level stepper, and waits for it to close.
    private func pickIconic(_ name: String) {
        let picker = app.collectionViews.containing(.stepper, identifier: "iconicLevel").firstMatch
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

    /// A new player at level 1, then Amiri from the pregens, seated at the Guide's level 1 with no person.
    private func seatANewPlayerAndATableBuddy() {
        tap(app.buttons["whosHere"])
        type("Anna", into: placeholder("Player name"))
        type("Aria", into: placeholder("Character name"))
        tap(app.buttons["seatNewPlayer"])

        let add = app.buttons["addTableBuddy"]
        app.scroll(to: add)
        tap(add)
        let amiri = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Amiri'")).firstMatch
        tap(amiri)
        XCTAssertTrue(waitUntil { !amiri.exists }, "The pregen picker stayed open: \(app.debugDescription)")
        app.navigationBars["Who's here?"].buttons["Done"].tap()

        XCTAssertTrue(sessionPage.staticTexts["Amiri"].firstMatch.waitForExistence(timeout: 5),
                      "Amiri isn't seated: \(app.debugDescription)")
        XCTAssertTrue(sessionPage.staticTexts["Table Buddy · not reported"].exists,
                      "Amiri's seat isn't marked a Table Buddy: \(app.debugDescription)")
        XCTAssertFalse(offer.exists, "A level is offered right after seating: \(offer.label)")
    }

    /// Kyra and Valeros at level 3 make the Guide's level 3: offered, and taken with Change.
    private func seatPlayersAndChangeTheTableBuddysLevel() {
        tap(app.buttons["whosHere"])
        for name in ["Kyra", "Valeros"] {
            let person = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", name)).firstMatch
            // Who's here? holds only the rows in view, and People come after New player and Table Buddy.
            app.scroll(to: person)
            tap(person)
            XCTAssertTrue(waitUntil { !person.exists }, "\(name) is still offered once seated")
        }
        app.navigationBars["Who's here?"].buttons["Done"].tap()

        XCTAssertTrue(offer.waitForExistence(timeout: 5), "No level offered: \(app.debugDescription)")
        XCTAssertEqual(offer.label, "Table Buddy Amiri should be level 3")
        tap(app.buttons["changeTableBuddyLevel"])
        XCTAssertTrue(waitUntil { !self.offer.exists }, "The offer stayed after Change: \(app.debugDescription)")
        // Kyra, Valeros and now Amiri.
        let atThree = sessionPage.steppers.matching(NSPredicate(format: "label == 'Level 3'"))
        XCTAssertTrue(waitUntil { atThree.count == 3 }, "Change didn't put Amiri at 3: \(app.debugDescription)")
    }

    /// Valeros leaving makes the Guide's level 1 again: offered, and turned down with Keep.
    private func unseatAPlayerAndKeepTheTableBuddysLevel() {
        let valeros = sessionPage.staticTexts["Valeros"].firstMatch
        scrollSession(to: valeros)
        XCTAssertTrue(valeros.waitForExistence(timeout: 5), "Valeros isn't seated: \(app.debugDescription)")
        valeros.press(forDuration: 1.2)
        tap(app.buttons["Remove from Session"])
        XCTAssertTrue(waitUntil { !valeros.exists }, "Valeros is still seated: \(app.debugDescription)")

        XCTAssertTrue(offer.waitForExistence(timeout: 5), "No level offered: \(app.debugDescription)")
        XCTAssertEqual(offer.label, "Table Buddy Amiri should be level 1")
        tap(app.buttons["keepTableBuddyLevel"])
        XCTAssertTrue(waitUntil { !self.offer.exists }, "The offer stayed after Keep: \(app.debugDescription)")
        // Kyra and Amiri stay at 3, Anna at 1.
        let atThree = sessionPage.steppers.matching(NSPredicate(format: "label == 'Level 3'"))
        XCTAssertEqual(atThree.count, 2, "Keep changed a level: \(app.debugDescription)")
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

    private var offer: XCUIElement { app.staticTexts["tableBuddyLevelOffer"].firstMatch }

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
