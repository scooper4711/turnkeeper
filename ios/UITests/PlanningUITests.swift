import CoreImage
import UniformTypeIdentifiers
import XCTest
import Bestiary

/// Planning and player-view checks against the demo library.
final class PlanningUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    /// Two buttons in one form row once both fired: closing the bestiary opened the custom NPC sheet.
    func testClosingTheBestiaryOpensNothingElse() {
        app.launchArguments = ["--demo", "planner"]
        app.launch()
        XCTAssertTrue(app.navigationBars["A: Ambush on the Docks"].waitForExistence(timeout: 10))
        let addCreature = app.buttons["Add Creature…"]
        for _ in 0..<8 where !addCreature.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(addCreature.isHittable)
        addCreature.tap()
        XCTAssertTrue(app.navigationBars["Bestiary"].waitForExistence(timeout: 5))
        searchNarrowsTheResults()
        // Done stays in the bar however far the list is scrolled, on an iPhone Duo too.
        let done = app.buttons["Done"]
        app.swipeUp()
        XCTAssertTrue(done.isHittable)
        done.tap()
        XCTAssertFalse(app.navigationBars["New Creature"].waitForExistence(timeout: 3))
        XCTAssertFalse(app.navigationBars["Bestiary"].exists)
    }

    /// Without a second screen, the Player Screen toggle covers the whole screen, hiding the board behind it,
    /// and a tap closes it.
    func testPlayerScreenFillsTheScreen() {
        app.launchArguments = ["--demo", "board"]
        app.launch()
        let toggle = app.switches["Player Screen"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        toggle.tap()
        let next = app.buttons["Next"]
        XCTAssertTrue(waitUntil { !next.isHittable })
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(waitUntil { next.isHittable })
    }

    /// A stat block pasted as plain text becomes a custom creature in the encounter, ready to review.
    func testPastingAStatBlockAddsACustomCreature() {
        UIPasteboard.general.string = """
        Gwibble — Creature 3
        Small, Fey
        Perception +9; darkvision
        AC 19; Fort +7, Ref +11, Will +9
        HP 45
        Speed 25 feet
        Melee ◆ jaws +12 (agile), Damage 2d6+4 piercing
        """
        app.launchArguments = ["--demo", "planner"]
        app.launch()
        XCTAssertTrue(app.navigationBars["A: Ambush on the Docks"].waitForExistence(timeout: 10))
        let paste = app.buttons["encounter.pasteStatBlocks"]
        for _ in 0..<8 where !paste.isHittable {
            app.swipeUp()
        }
        // iOS ignores a paste button tapped the moment it appears, so a tap can't be slipped in under the user.
        Thread.sleep(forTimeInterval: 1)
        paste.tap()
        // A centered alert, or one anchored by the button that pasted, as iPadOS draws it there.
        XCTAssertTrue(app.staticTexts["Added Gwibble (Creature 3)."].waitForExistence(timeout: 5))
        app.buttons["Review…"].tap()
        XCTAssertTrue(app.navigationBars["Gwibble"].waitForExistence(timeout: 5))
        app.buttons["Cancel"].tap()
        // Added at the end of the creatures, below Paste: scroll the planner, not the middle column.
        let gwibble = app.staticTexts["Gwibble"]
        let planner = app.collectionViews.containing(.button, identifier: "encounter.pasteStatBlocks").firstMatch
        for _ in 0..<8 where !gwibble.waitForExistence(timeout: 1) {
            planner.swipeUp()
        }
        XCTAssertTrue(gwibble.exists)
    }

    /// A copied image pasted on a creature's card becomes its art, and can be removed again.
    func testPastingArtworkOnTheCard() throws {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 64, height: 64))
        UIPasteboard.general.image = renderer.image { context in
            UIColor.systemTeal.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 64, height: 64))
        }
        app.launchArguments = ["--demo", "planner"]
        app.launch()
        XCTAssertTrue(app.navigationBars["A: Ambush on the Docks"].waitForExistence(timeout: 10))
        let card = app.buttons["Card"].firstMatch
        app.scroll(to: card)
        XCTAssertTrue(card.waitForExistence(timeout: 5))
        card.tap()
        // Paste is under the card: in the toolbar, iOS 27 refuses it the clipboard's contents.
        // The card's own Paste, not the planner's, which shows behind the sheet.
        let cardPaste = NSPredicate(format: "label == 'Paste' AND identifier != 'encounter.pasteStatBlocks'")
        let paste = app.buttons.matching(cardPaste).firstMatch
        XCTAssertTrue(paste.waitForExistence(timeout: 5))
        Thread.sleep(forTimeInterval: 1)
        paste.tap()
        let artwork = app.buttons["Artwork"].firstMatch
        let remove = app.buttons["Remove Pasted Artwork"]
        XCTAssertTrue(waitUntil {
            artwork.tap()
            if remove.waitForExistence(timeout: 1) { return true }
            app.tap()
            return false
        })
        remove.tap()
        artwork.tap()
        XCTAssertTrue(app.buttons["Choose Image…"].waitForExistence(timeout: 3))
        XCTAssertFalse(remove.exists)
    }

    /// A link copied as Safari's Copy does it, a URL alone, goes into the Demiplane sheet's field through its one
    /// Paste, which takes links and QR code pictures alike (#195).
    func testPastingACopiedLinkIntoTheDemiplaneSheet() {
        UIPasteboard.general.url = URL(
            string: "https://app.demiplane.com/nexus/pathfinder2e/character-sheet/0f8fad5b-d9cb-469f-a165-70867728950e")
        openDemiplaneSheet()
        // The sheet's own Paste, not the planner's behind it.
        let pastes = app.buttons.matching(
            NSPredicate(format: "label == 'Paste' AND identifier != 'encounter.pasteStatBlocks'"))
        XCTAssertEqual(pastes.count, 1, "The sheet has more than one Paste")
        let paste = pastes.firstMatch
        Thread.sleep(forTimeInterval: 1)
        paste.tap()
        let importButton = app.navigationBars.buttons["Import"]
        XCTAssertTrue(waitUntil { importButton.isEnabled }, "The pasted link didn't reach the field")
    }

    /// A QR code copied from a web page carries the picture's own address too: the picture is read, not the address
    /// pasted.
    func testPastingAQRCodeCopiedFromAWebPage() throws {
        let link = "https://app.demiplane.com/nexus/pathfinder2e/character-sheet/0f8fad5b-d9cb-469f-a165-70867728950e"
        let filter = CIFilter(name: "CIQRCodeGenerator", parameters: ["inputMessage": Data(link.utf8)])
        let code = try XCTUnwrap(filter?.outputImage).transformed(by: CGAffineTransform(scaleX: 8, y: 8))
        let picture = try XCTUnwrap(CIContext().createCGImage(code, from: code.extent))
        // On white with a margin, as a sheet shows it: a reader needs the quiet zone around the code.
        let side = CGFloat(picture.width) + 80
        let png = UIGraphicsImageRenderer(size: CGSize(width: side, height: side)).pngData { context in
            UIColor.white.setFill()
            context.fill(CGRect(x: 0, y: 0, width: side, height: side))
            UIImage(cgImage: picture).draw(at: CGPoint(x: 40, y: 40))
        }
        let address = "https://example.com/qr.png"
        UIPasteboard.general.setItems([[UTType.png.identifier: png, UTType.url.identifier: address]])
        openDemiplaneSheet()
        let paste = app.buttons.matching(
            NSPredicate(format: "label == 'Paste' AND identifier != 'encounter.pasteStatBlocks'")).firstMatch
        Thread.sleep(forTimeInterval: 1)
        paste.tap()
        // The picture goes to the QR reader, never its address to the field. The Simulator's Vision finds no codes,
        // so the reading itself is CharacterImportTests'; a device fills the field from the code.
        let importButton = app.navigationBars.buttons["Import"]
        let noCode = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Reading the QR code'")).firstMatch
        XCTAssertTrue(waitUntil(timeout: 10) { importButton.isEnabled || noCode.exists }, "The picture wasn't read")
        let field = app.textFields.matching(NSPredicate(format: "placeholderValue == 'Character link or ID'"))
            .firstMatch
        XCTAssertFalse((field.value as? String ?? "").contains("example.com"), "The picture's address was pasted")
    }

    /// A handout gets a pasted image and is shown to the players full screen with its name.
    func testHandoutShownToPlayers() {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 80, height: 60))
        UIPasteboard.general.image = renderer.image { context in
            UIColor.brown.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 80, height: 60))
        }
        app.launchArguments = ["--demo", "planner"]
        app.launch()
        app.showCampaignList()
        let add = app.buttons["Add Handout"].firstMatch
        XCTAssertTrue(add.waitForExistence(timeout: 10))
        add.tap()
        XCTAssertTrue(app.navigationBars["Handout 1"].waitForExistence(timeout: 5))
        let show = app.buttons["Show Players"]
        XCTAssertFalse(show.isEnabled)
        app.buttons["Paste"].tap()
        XCTAssertTrue(waitUntil { show.isEnabled })
        show.tap()
        XCTAssertTrue(app.staticTexts["Handout 1"].waitForExistence(timeout: 5))
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(waitUntil { show.isHittable })
    }

    /// Copy To in a handout's menu puts a copy under another scenario and leaves the original (R3.5f).
    func testHandoutCopiedToAnotherScenario() {
        app.launchArguments = ["--demo", "planner", "--demo-campaigns"]
        app.launch()
        app.showCampaignList()
        let add = app.buttons["Add Handout"].firstMatch
        XCTAssertTrue(add.waitForExistence(timeout: 10))
        add.tap()
        app.showCampaignList()
        let handouts = app.cells.staticTexts.matching(NSPredicate(format: "label == 'Handout 1'"))
        XCTAssertTrue(handouts.firstMatch.waitForExistence(timeout: 5))
        XCTAssertEqual(handouts.count, 1)

        handouts.firstMatch.press(forDuration: 1)
        let copyTo = app.buttons["Copy To"]
        XCTAssertTrue(copyTo.waitForExistence(timeout: 5), "A handout's menu doesn't offer Copy To")
        copyTo.tap()
        let lanterns = app.buttons["#7-98: Lanterns over Absalom"]
        XCTAssertTrue(lanterns.waitForExistence(timeout: 5), "The other scenario isn't offered")
        XCTAssertFalse(app.buttons["Thursday Crew"].exists, "A campaign of the other game is offered")
        XCTAssertFalse(app.buttons["#7-99: The Goblin Docks"].exists, "The handout's own scenario is offered")
        lanterns.tap()

        XCTAssertTrue(waitUntil(timeout: 5) { handouts.count == 2 }, "No copy under the other scenario")
    }

    /// Export… on an encounter opens the dialog with that encounter and its scenario checked, and nothing else
    /// (R1.2a). Checking a scenario checks what's in it, and with nothing checked there is nothing to export.
    func testExportStartsFromTheEncounterItWasChosenOn() {
        app.launchArguments = ["--demo", "planner"]
        app.launch()
        app.showCampaignList()
        // The row in the campaign's list, not the encounter's title beside it.
        let row = app.cells.staticTexts["A: Ambush on the Docks"].firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        row.press(forDuration: 1.2)
        let menuItem = app.buttons["Export…"]
        XCTAssertTrue(menuItem.waitForExistence(timeout: 5), "The encounter's menu has no Export…")
        menuItem.tap()

        let export = app.navigationBars.buttons["Export…"]
        XCTAssertTrue(export.waitForExistence(timeout: 5), "The export dialog didn't open")
        let encounter = app.buttons["A: Ambush on the Docks"]
        let scenario = app.buttons["#7-99: The Goblin Docks"]
        let party = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Friday table'")).firstMatch
        XCTAssertTrue(encounter.isSelected && scenario.isSelected)
        // A Society event's tables became sessions and People, so the dialog lists none.
        XCTAssertFalse(party.exists, "The dialog lists the event's table: \(app.debugDescription)")

        app.buttons["Select None"].tap()
        XCTAssertTrue(waitUntil { !encounter.isSelected && !export.isEnabled })
        scenario.tap()
        XCTAssertTrue(waitUntil { encounter.isSelected && export.isEnabled })
    }

    /// Swiping a creature row right to left offers Delete.
    func testRemovingACreatureFromTheEncounter() {
        app.launchArguments = ["--demo", "planner"]
        app.launch()
        let warrior = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Goblin Warrior'")).firstMatch
        XCTAssertTrue(app.navigationBars["A: Ambush on the Docks"].waitForExistence(timeout: 10))
        app.scroll(to: warrior)
        XCTAssertTrue(warrior.waitForExistence(timeout: 10))
        sleep(1)
        warrior.swipeLeft()
        let delete = app.buttons["Delete"]
        XCTAssertTrue(delete.waitForExistence(timeout: 5), "Swiping the row offers no Delete")
        delete.tap()
        XCTAssertTrue(waitUntil { !warrior.exists }, "The Goblin Warrior row is still there after removing it")
    }

    /// Opens the demo party's Add from Demiplane sheet. A Society event has sessions and People in place of a party,
    /// so the demo's campaign is a home game here.
    private func openDemiplaneSheet() {
        app.launchArguments = ["--demo", "planner", "--demo-home"]
        app.launch()
        app.showCampaignList()
        let party = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Friday table'")).firstMatch
        XCTAssertTrue(party.waitForExistence(timeout: 10))
        party.tap()
        let add = app.buttons["Add from Demiplane…"]
        app.scroll(to: add)
        XCTAssertTrue(add.waitForExistence(timeout: 5))
        add.tap()
        XCTAssertTrue(app.navigationBars["Add from Demiplane"].waitForExistence(timeout: 5))
    }

    /// The search field sits below the filters, right above the results, and narrows them.
    private func searchNarrowsTheResults() {
        let search = app.textFields["Name or trait"]
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        let found = app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] 'found'")).firstMatch
        let before = found.label
        XCTAssertGreaterThan(search.frame.minY, found.frame.minY, "The search field should follow the filters")
        search.tap()
        // Return puts the keyboard away, so the list can be scrolled back.
        search.typeText("goblin warrior\n")
        XCTAssertTrue(waitUntil { found.label != before }, "Still \(found.label) after searching")
    }
}
