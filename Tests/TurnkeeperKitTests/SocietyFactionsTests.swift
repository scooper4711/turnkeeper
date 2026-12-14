import Bestiary
import Foundation
import Testing
@testable import TurnkeeperKit

@Suite("Org Play People: a character's faction")
struct SocietyFactionsTests {
    private let pathfinder = ["Envoys' Alliance", "Grand Archive", "Horizon Hunters", "Radiant Oath",
                              "Verdant Wheel", "Vigilant Seal"]

    @Test("Pathfinder Society's factions are offered for Pathfinder and for no known game, none for Starfinder")
    func offeredPerGame() {
        #expect(SocietyFactions.offered(for: .pathfinder) == pathfinder)
        #expect(SocietyFactions.offered(for: nil) == pathfinder)
        #expect(SocietyFactions.offered(for: .starfinder).isEmpty)
    }

    @Test("A character is offered its game's factions, by its number", arguments: [
        ("2003", true), ("", true), ("2800", true), ("2701", false)
    ])
    func offeredPerCharacter(number: String, takesFaction: Bool) {
        let game = CharacterGameTests.character(number: number).game
        #expect(SocietyFactions.offered(for: game, keeping: "") == (takesFaction ? pathfinder : []))
    }

    @Test("A faction a character already has that isn't in the list is still offered for it, after the list")
    func storedFactionIsKept() {
        #expect(SocietyFactions.offered(for: .pathfinder, keeping: "Envoy's Alliance")
                == pathfinder + ["Envoy's Alliance"])
        #expect(SocietyFactions.offered(for: .pathfinder, keeping: "Radiant Oath") == pathfinder)
        #expect(SocietyFactions.offered(for: nil, keeping: "Exchange").last == "Exchange")
    }

    @Test("A Starfinder character is offered no faction, whatever is stored on it")
    func starfinderShowsNone() {
        #expect(SocietyFactions.offered(for: .starfinder, keeping: "Radiant Oath").isEmpty)
    }
}
