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
        let character = CharacterGameTests.character(number: number)
        #expect(character.takesFaction == takesFaction)
        #expect(character.offeredFactions == (takesFaction ? pathfinder : []))
    }

    @Test("A faction a character already has that isn't in the list is still offered for it, after the list")
    func storedFactionIsKept() {
        var character = CharacterGameTests.character(number: "2003")
        character.faction = "Envoy's Alliance"
        #expect(character.offeredFactions == pathfinder + ["Envoy's Alliance"])
        character.faction = "Radiant Oath"
        #expect(character.offeredFactions == pathfinder)
        character.characterNumber = ""
        character.faction = "Exchange"
        #expect(character.offeredFactions.last == "Exchange")
    }

    @Test("A Starfinder character is offered no faction, and keeps the one stored on it")
    func starfinderShowsNone() {
        var character = CharacterGameTests.character("Zemir", number: "2701")
        character.faction = "Radiant Oath"
        #expect(character.offeredFactions.isEmpty && !character.takesFaction)
        #expect(character.faction == "Radiant Oath")
    }
}
