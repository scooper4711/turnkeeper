import Bestiary
import Foundation
import Testing
@testable import TurnkeeperKit

@Suite("Org Play People: a character's game")
struct CharacterGameTests {
    @Test("A character number says the game: Pathfinder below 2701, Starfinder up to 2799, none otherwise",
          arguments: [("2001", Game.pathfinder), ("2700", .pathfinder), ("1", .pathfinder), (" 2003 ", .pathfinder),
                      ("2701", .starfinder), ("2750", .starfinder), ("2799", .starfinder)])
    func gameByNumber(number: String, game: Game) {
        #expect(Self.character(number: number).game == game)
    }

    @Test("A character without a number, or with one that is no game's, has no game",
          arguments: ["", "  ", "2800", "9999", "27a1", "-5"])
    func noGame(number: String) {
        #expect(Self.character(number: number).game == nil)
    }

    @Test("An iconic's game is its pregen's, whatever its number")
    func pregenGame() {
        var iconic = Self.character(number: "2001")
        iconic.link = CharacterLink(source: .pregen, characterID: "obozaya", game: .starfinder)
        #expect(iconic.game == .starfinder)
        iconic.characterNumber = ""
        #expect(iconic.game == .starfinder)
        var linked = Self.character(number: "2701")
        linked.link = CharacterLink(source: .demiplane, characterID: "abc", game: .pathfinder)
        #expect(linked.game == .starfinder)
    }

    @Test("A person's characters for a game are that game's and the ones without a game, in their order")
    func charactersInAGame() {
        var anna = OrgPlayPlayer(name: "Anna")
        anna.characters = [Self.character("Kyra", number: "2003"), Self.character("Zemir", number: "2701"),
                           Self.character("Seelah", number: ""), Self.character("Lini", number: "2800")]
        #expect(anna.characters(in: .pathfinder).map(\.name) == ["Kyra", "Seelah", "Lini"])
        #expect(anna.characters(in: .starfinder).map(\.name) == ["Zemir", "Seelah", "Lini"])
        #expect(OrgPlayPlayer(name: "Ben").characters(in: .pathfinder).isEmpty)
    }

    static func character(_ name: String = "Kyra", number: String) -> OrgPlayCharacter {
        var character = OrgPlayCharacter(name: name, level: 3)
        character.characterNumber = number
        return character
    }
}
