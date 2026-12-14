import Foundation
import Testing
@testable import TurnkeeperKit

@Suite("Org Play People: merging two people with the GM's choices")
struct OrgPlayMergeChoicesTests {
    /// A person with these details and characters.
    private static func person(_ name: String, id: String = "", notes: String = "",
                               _ characters: [OrgPlayCharacter] = []) -> OrgPlayPlayer {
        var person = OrgPlayPlayer(name: name, societyID: id)
        person.notes = notes
        person.characters = characters
        return person
    }

    private static func character(_ name: String, _ number: String, faction: String = "") -> OrgPlayCharacter {
        var character = CharacterGameTests.character(name, number: number)
        character.faction = faction
        return character
    }

    /// A library holding both people.
    private static func library(_ people: OrgPlayPlayer...) -> Library {
        var library = Library()
        people.forEach { library.save($0) }
        return library
    }

    @Test("Names that differ only in case or spacing, a missing ID or notes, and unshared characters don't conflict")
    func noConflicts() {
        let first = Self.person("Ezren", id: "123456", [Self.character("Zara", "2001")])
        let second = Self.person(" ezren ", notes: "Brings snacks", [Self.character("Quin", "2002")])
        let choices = PeopleMergeChoices(first, second)
        #expect(!choices.hasConflicts)
        #expect(choices.mergedName == "Ezren")
        #expect(choices.mergedSocietyID == "123456")
        #expect(choices.droppedSocietyID == nil)
    }

    @Test("Different names, IDs and notes conflict, and so does one character number under two names")
    func conflicts() {
        let first = Self.person("Ez", id: "123456", notes: "Likes dice", [Self.character("Zara", "2701")])
        let second = Self.person("Ezren", id: "123456", notes: "Brings snacks", [Self.character("Zarah", "2701")])
        let choices = PeopleMergeChoices(first, second)
        #expect(choices.namesConflict && choices.notesConflict && !choices.societyIDsConflict)
        #expect(choices.characterConflicts == [.init(number: "2701", firstName: "Zara", secondName: "Zarah")])
        let other = PeopleMergeChoices(first, Self.person("Ez", id: "654321", [Self.character("Zarah", "2701")]))
        #expect(other.societyIDsConflict)
        #expect(other.characterConflicts.count == 1, "The merged person has one ID, so the number still clashes")
        #expect(other.droppedSocietyID == "654321")
    }

    @Test("The second's choices win: its name, ID and notes, and its character's name and faction")
    func secondsChoices() throws {
        let first = Self.person("Ez", id: "123456", notes: "Likes dice", [Self.character("Zara", "2001")])
        let second = Self.person("Ezren", id: "123456", notes: "Brings snacks",
                                 [Self.character("Zarah", "2001", faction: "Envoy's Alliance")])
        var library = Self.library(first, second)
        var choices = PeopleMergeChoices(first, second)
        (choices.name, choices.notes, choices.characterNames["2001"]) = (.second, .second, .second)
        let result = library.merge(choices)
        let merged = try #require(result?.player)
        #expect(merged.name == "Ezren")
        #expect(merged.notes == "Brings snacks")
        #expect(merged.characters.map(\.name) == ["Zarah"])
        #expect(merged.characters.first?.faction == "Envoy's Alliance")
        #expect(library.activeOrgPlayPlayers.count == 1)
    }

    @Test("The chosen Org Play ID is kept and the other named as dropped, and both's notes stay by default")
    func chosenSocietyID() throws {
        let first = Self.person("Ez", id: "123456", notes: "Likes dice")
        let second = Self.person("Ez", id: "654321", notes: "Brings snacks")
        var library = Self.library(first, second)
        var choices = PeopleMergeChoices(first, second)
        choices.societyID = .second
        let result = library.merge(choices)
        let merge = try #require(result)
        #expect(merge.player.societyID == "654321")
        #expect(merge.droppedSocietyID == "123456")
        #expect(merge.player.notes == "Likes dice\nBrings snacks")
        #expect(library.activeOrgPlayPlayers.map(\.societyID) == ["654321"])
    }

    @Test("Only the first's notes, and the first's name by default")
    func firstsNotes() throws {
        let first = Self.person("Ez", notes: "Likes dice")
        let second = Self.person("Ezren", notes: "Brings snacks")
        var library = Self.library(first, second)
        var choices = PeopleMergeChoices(first, second)
        choices.notes = .first
        let result = library.merge(choices)
        let merged = try #require(result?.player)
        #expect(merged.name == "Ez")
        #expect(merged.notes == "Likes dice")
    }

    @Test("My Card stays the record kept, with the other's name when that is chosen")
    func myCardIsKept() throws {
        let me = OrgPlayPlayer.gm(societyID: "123456")
        let other = Self.person("Ezren", id: "123456")
        var library = Self.library(me, other)
        var choices = PeopleMergeChoices(other, me)
        choices.name = me.name.isEmpty ? .first : .second
        let result = library.merge(choices)
        let merged = try #require(result?.player)
        #expect(merged.id == me.id)
        #expect(library.activeOrgPlayPlayers.map(\.id) == [me.id])
    }

    @Test("Merged into My Card picked second, Me keeps its own name and Org Play ID unless the GM picks the other's")
    func myCardKeepsItsNumber() throws {
        var me = OrgPlayPlayer.gm(societyID: "123456")
        me.name = "A. Player"
        let other = Self.person("Ezren", id: "654321")
        var library = Self.library(me, other)
        let choices = PeopleMergeChoices(other, me)
        #expect(choices.name == .second && choices.societyID == .second)
        #expect(choices.droppedSocietyID == "654321")
        let merged = try #require(library.merge(choices)?.player)
        #expect(merged.id == me.id)
        #expect(merged.societyID == "123456")
        #expect(merged.name == "A. Player")
    }

    @Test("A person missing from the library, or the same one twice, merges nothing")
    func nothingToMerge() {
        let first = Self.person("Ez")
        var library = Self.library(first)
        let missing = library.merge(PeopleMergeChoices(first, Self.person("Ben")))
        let same = library.merge(PeopleMergeChoices(first, first))
        #expect(missing == nil && same == nil)
    }
}
