import Bestiary
import CharacterImport
import TurnkeeperKit
import Foundation

/// Table Buddies: iconic pregens added to fill out a small table, at the level the Society rules call for.
extension AppModel {
    /// The pregens for the campaign's game, for the Add Table Buddy menu.
    var tableBuddyChoices: [PregenCatalog.Character] { pregens.characters(for: game) }

    /// Adds a pregen to the party, with its Community Use portrait as the card's art.
    func addTableBuddy(_ key: String, to partyID: UUID) async {
        guard var party = party(partyID), let memberID = party.addTableBuddy(key, from: linkedPregens) else { return }
        saveTable(party)
        await setPregenArt(key, for: memberID)
    }

    /// The pregens for a session's game, for Who's here?'s Add a Table Buddy.
    func tableBuddyChoices(for session: OrgPlaySession) -> [PregenCatalog.Character] {
        pregens.characters(for: library.game(of: session))
    }

    /// Seats a pregen in a session as a Table Buddy at the Guide's level (R14.27), with its Community Use portrait
    /// as the card's art.
    func seatTableBuddy(_ key: String, in sessionID: UUID) async {
        guard var session = orgPlaySession(sessionID),
              let seat = library.seatTableBuddy(key, from: linkedPregens, in: &session) else { return }
        await setPregenArt(key, for: seat.id)
    }

    /// Seats a person on an iconic at the GM's level (R14.27.3), with its Community Use portrait as the card's art.
    /// A person already seated keeps their seat and its art.
    func seat(_ iconic: IconicSeating, in sessionID: UUID) async {
        guard var session = orgPlaySession(sessionID),
              !session.seats.contains(where: { $0.playerID == iconic.player.id }),
              let seat = library.seat(iconic, from: linkedPregens, in: &session) else { return }
        await setPregenArt(iconic.pregenKey, for: seat.id)
    }

    /// Gives a seated person an iconic as their character, in the seat they have (R14.12.5), with its Community Use
    /// portrait as the card's art.
    func changeCharacter(to iconic: IconicSeating, in sessionID: UUID) async {
        guard var session = orgPlaySession(sessionID),
              let seat = library.changeCharacter(to: iconic, from: linkedPregens, in: &session) else { return }
        await setPregenArt(iconic.pregenKey, for: seat.id)
    }

    /// Takes a seat out of a session; any art put on it, kept under the seat's ID, such as an iconic's portrait, goes
    /// with it.
    func removeSeat(_ seat: Seat, from sessionID: UUID) {
        changeOrgPlaySession(sessionID) { $0.seats.removeAll { $0.id == seat.id } }
        removeArtwork(for: PlayerCharacter.key(memberID: seat.id))
    }

    /// The level the Guide now gives a session's Table Buddy, when the GM should be offered it (R14.27).
    func tableBuddyLevelOffer(for seat: Seat, in session: OrgPlaySession) -> Int? {
        library.tableBuddyLevelOffer(for: seat, in: session, from: pregens)
    }

    /// A session's table with its Table Buddies' sheets, each at its seat's level (R14.27).
    func sheetedTable(for session: OrgPlaySession) -> Party {
        library.table(for: session).dressingTableBuddySeats(from: linkedPregens)
    }

    /// A seat as its table's member, a Table Buddy with its sheet.
    func sheetedMember(for seat: Seat) -> PartyMember {
        library.tableMember(for: seat).dressingTableBuddy(from: linkedPregens)
    }

    private func setPregenArt(_ key: String, for memberID: UUID) async {
        guard let url = pregenArtURL(key), let data = try? Data(contentsOf: url) else { return }
        await setArtwork(data, for: PlayerCharacter.key(memberID: memberID))
    }

    /// A pregen's portrait in the bundled `Generated/Pregens/Art`, if it has one.
    func pregenArtURL(_ key: String) -> URL? {
        BestiaryStore.locateGeneratedDirectory()?.appendingPathComponent("Pregens/Art/\(key).png")
    }

    /// The party with its Table Buddies at the scenario's level, as its challenge points count them: left out
    /// where the Guide allows none. A session's table counts each seat at its own level (R14.20.2).
    func countingTableBuddies(_ party: Party, in scenario: Scenario) -> Party {
        library.countingTableBuddies(of: party, by: tableBuddyRules(for: scenario), in: orgPlaySessionIndex)
    }

    /// Saves the party with its Table Buddies at the scenario's level, so their battle cards match the fight. A
    /// session's table is left as it is: its seats keep the levels the GM gave them (R14.20.2).
    func settleTableBuddies(_ party: Party, in scenario: Scenario) -> Party {
        let rules = tableBuddyRules(for: scenario)
        let settled = library.settlingTableBuddies(of: party, by: rules, in: orgPlaySessionIndex)
        if settled != party { saveTable(settled) }
        return self.party(party.id) ?? settled
    }

    /// The level a party's Table Buddies play at for a scenario, and what gives it (R6.8).
    func tableBuddyRuling(for party: Party, in scenario: Scenario) -> TableBuddyRuling {
        party.tableBuddyRuling(levels: library.levels(of: scenario))
    }

    /// "No level 7 sheet: plays at level 5", for a pregen without a sheet at the wanted level; nil when it has one.
    func pregenSheetNote(_ key: String, wanted: Int) -> String? {
        PregenLevel.sheetNote(wanted: wanted, among: pregens.levels(of: key))
    }

    private func tableBuddyRules(for scenario: Scenario) -> TableBuddyRules {
        TableBuddyRules(levels: library.levels(of: scenario), source: linkedPregens)
    }
}

/// A pregen catalog whose sheets come linked to the glossary.
struct LinkedPregens: PregenSource {
    let catalog: PregenCatalog
    let glossary: BestiaryStore

    func levels(of key: String) -> [Int] { catalog.levels(of: key) }

    func pregen(_ key: String, level: Int) -> Pregen? {
        guard var pregen = catalog.pregen(key, level: level) else { return nil }
        let linked = CharacterGlossaryLinker(glossary: glossary).link(pregen.sheet)
        pregen.sheet = linked.sheet
        pregen.linkedNames = linked.linkedNames
        pregen.totalNames = linked.totalNames
        return pregen
    }
}
