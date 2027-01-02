import XCTest

/// Sharing the player screen with other devices, checked on one: the app follows the table it shares itself,
/// over the network as another device would.
final class SharingUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    /// A follower sees the order and how hurt the enemies look, a tap on a strip shows that creature's art large,
    /// and leaving goes back to the app underneath.
    func testFollowingShowsTheFightAndATappedCreaturesArt() {
        app.launchArguments = ["--demo", "board", "--demo-art", "--share-table", "4321",
                               "--follow-table", "self", "4321"]
        app.launch()
        let warrior = followedStrip("Goblin Warrior 2")
        XCTAssertTrue(warrior.appears(within: 15), "The follower never showed the fight")
        XCTAssertTrue(warrior.label.contains("Bloodied"), "The strip reads \(warrior.label)")
        XCTAssertFalse(warrior.label.contains("2/6"), "The strip gives away hit points: \(warrior.label)")
        XCTAssertTrue(warrior.label.contains("Frightened 2"), "The strip has no conditions: \(warrior.label)")

        followedStrip("Goblin War Chanter").tap()
        let enlarged = app.buttons["Goblin War Chanter, enlarged"]
        XCTAssertTrue(enlarged.appears(within: 5))
        enlarged.tap()
        XCTAssertTrue(waitUntil { !enlarged.exists })

        // Quick PCs have no card back to show.
        followedStrip("Kyra").tap()
        XCTAssertFalse(app.buttons["Kyra, enlarged"].waitForExistence(timeout: 2))

        app.buttons["Leave Table"].tap()
        let next = app.buttons["Next"]
        XCTAssertTrue(waitUntil { next.isHittable }, "Leaving didn't go back to the board")
    }

    /// Copy Player Screen, for a table that plays by Discord (R4.16): the board's Fight menu has it, and it says so.
    /// The demo copies into memory, not the clipboard, which the CI Macs don't have.
    func testCopyingThePlayerScreen() {
        app.launchArguments = ["--demo", "board"]
        app.launch()
        let fight = app.buttons["Fight"]
        XCTAssertTrue(fight.appears(within: 15), "No board: \(app.debugDescription)")
        fight.tap()
        let copy = app.buttons["copyPlayerScreen"]
        XCTAssertTrue(copy.appears(within: 5), "No Copy Player Screen: \(app.debugDescription)")
        copy.tap()
        let said = app.staticTexts["The player screen is on the clipboard."]
        XCTAssertTrue(said.appears(within: 15), "Copying didn't say so: \(app.debugDescription)")
    }

    /// A follower of a subsystem sees its round, total and players, and who has acted.
    func testFollowingShowsASubsystemsRoundAndPlayers() {
        app.launchArguments = ["--demo", "victory-points", "--share-table", "1234",
                               "--follow-table", "self", "1234"]
        app.launch()
        let round = app.staticTexts["playerScreen.round"]
        XCTAssertTrue(round.appears(within: 15), "The follower never showed the subsystem")
        XCTAssertEqual(round.label, "Round 1 of 3")
        let valeros = app.descendants(matching: .any)["playerScreen.player.Valeros"]
        XCTAssertTrue(valeros.appears(within: 5))
        XCTAssertEqual(valeros.value as? String, "Waiting")
        let total = app.descendants(matching: .any)["playerScreen.total.Victory Points"]
        XCTAssertEqual(total.value as? String, "0/5")

        app.buttons["Leave Table"].tap()
        let success = app.buttons["outcome.The Missing Ledger Page.success"]
        XCTAssertTrue(waitUntil { success.isHittable }, "Leaving didn't go back to the board")
    }

    /// From the More menu: a wrong code is refused, the right one joins, and with no fight open the follower
    /// is told the GM hasn't started one.
    func testJoiningATableWithItsCode() {
        app.launchArguments = ["--demo", "planner", "--share-table", "4321"]
        app.launch()
        follow(code: "0000")
        let refused = app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'code doesn’t match' "
                                                           + "OR label CONTAINS %@", "code doesn't match")).firstMatch
        XCTAssertTrue(refused.appears(within: 10),
                      "Shown instead: \(app.staticTexts.allElementsBoundByIndex.map { $0.label })")
        app.buttons["Leave Table"].tap()

        follow(code: "4321")
        XCTAssertTrue(app.staticTexts["Waiting for the GM to start a fight"].appears(within: 10))
        app.buttons["Leave Table"].tap()
        XCTAssertTrue(waitUntil { self.app.buttons["More"].isHittable })
    }

    /// A table that isn't announced, as when Turnkeeper may not use the local network: after a while the GM's sheet
    /// says what to check, and the code stays.
    func testSharingSaysWhenNoDeviceCanFindTheTable() {
        app.launchArguments = ["--demo", "planner", "--share-table", "4321", "--no-local-network"]
        app.launch()
        openMoreMenu()
        app.buttons["Share with Players…"].tap()
        XCTAssertTrue(app.staticTexts["networkHint"].appears(within: 20), app.debugDescription)
        XCTAssertTrue(app.buttons["Open Settings"].exists)
        XCTAssertTrue(app.staticTexts["Code 4321"].exists, "The code went away: \(app.debugDescription)")
    }

    /// A player who sees no table is told the same after a while, and Turnkeeper keeps looking.
    func testFollowingSaysWhenNoTableIsFound() {
        app.launchArguments = ["--demo", "planner", "--no-local-network"]
        app.launch()
        openMoreMenu()
        app.buttons["Follow a Table…"].tap()
        XCTAssertTrue(app.staticTexts["networkHint"].appears(within: 20), app.debugDescription)
        let looking = app.staticTexts["Looking for a GM sharing the player screen…"]
        XCTAssertTrue(looking.exists, "It stopped looking: \(app.debugDescription)")
    }

    /// A combatant's strip on the followed player screen, whose label starts with the name ("Kyra, Slowed 1"). The
    /// board's own strip is still there under the viewer and holds the name too, after its initiative
    /// ("22, Kyra"), so a search for the name alone can find that one first.
    private func followedStrip(_ name: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch
    }

    /// Opens the campaign list's More menu.
    private func openMoreMenu() {
        let more = app.buttons["More"]
        // The campaign list is behind the encounter on an iPhone, and may be hidden on an upright iPad.
        more.bringIntoView(tries: 3) {
            app.goBack()
        }
        XCTAssertTrue(more.appears(within: 5))
        more.tap()
        // Right after Leave Table, More lights up and opens no menu, though the table's page is gone and More is
        // hittable: 15 of 15 times on an iPhone 18 Pro Max. No wait shows when it works again, so tap once more.
        if !app.buttons["Follow a Table…"].appears(within: 5) { more.tap() }
    }

    /// Opens Follow a Table from the campaign list's More menu and joins the only table nearby, this device's.
    private func follow(code: String) {
        openMoreMenu()
        app.buttons["Follow a Table…"].tap()
        let field = app.textFields["Code"]
        XCTAssertTrue(field.appears(within: 5))
        let looking = app.staticTexts["Looking for a GM sharing the player screen…"]
        XCTAssertTrue(waitUntil(timeout: 10) { !looking.exists }, "No table was found to follow")
        field.tap()
        // The code of the table joined last is filled in; start from an empty field.
        let filled = (field.value as? String) ?? ""
        if filled != "Code" { field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: filled.count)) }
        field.typeText(code)
        // Typing the fourth digit follows; no tap on Follow, which the on-screen keyboard would take first.
        XCTAssertTrue(waitUntil { !field.exists }, "Typing the code didn't follow")
    }
}
