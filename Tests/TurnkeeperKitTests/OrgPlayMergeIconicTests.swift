import Foundation
import Testing
@testable import TurnkeeperKit

@Suite("Org Play People: merging people who played iconics")
struct OrgPlayMergeIconicTests {
    /// An iconic a person played, with the character number a build before R14.27.4 could leave on it.
    private static func iconic(_ name: String, number: String = "", level: Int = 3) -> OrgPlayCharacter {
        var iconic = OrgPlayCharacter(name: name, level: level)
        iconic.link = CharacterLink(source: .pregen, characterID: name.lowercased(), game: .pathfinder)
        iconic.characterNumber = number
        return iconic
    }

    /// A person with an Org Play ID and these characters.
    private static func person(_ name: String, _ characters: [OrgPlayCharacter]) -> OrgPlayPlayer {
        var person = OrgPlayPlayer(name: name, societyID: "123456")
        person.characters = characters
        return person
    }

    @Test("An own character isn't folded into an iconic that holds its number, on either side of the merge",
          arguments: [true, false])
    func ownCharacterSurvives(iconicIsKept: Bool) throws {
        var library = Library()
        let quinn = CharacterGameTests.character("Quinn", number: "2001")
        let amiri = Self.iconic("Amiri", number: "2001")
        let keep = Self.person("Anna", [iconicIsKept ? amiri : quinn])
        let other = Self.person("Anna", [iconicIsKept ? quinn : amiri])
        library.save(keep)
        library.save(other)
        let result = library.merge(keep: keep.id, other: other.id)
        let merged = try #require(result?.player)
        #expect(Set(merged.characters.map(\.id)) == [quinn.id, amiri.id])
        #expect(merged.characters(in: .pathfinder).map(\.name) == ["Quinn"])
        #expect(library.lastCharacter(of: merged, in: .pathfinder)?.id == quinn.id)
        #expect(merged.characters.first { $0.id == amiri.id }?.isIconic == true)
    }

    @Test("An own character named as an iconic isn't folded into the iconic when the Org Play IDs differ")
    func ownCharacterSurvivesByName() throws {
        var library = Library()
        let own = CharacterGameTests.character("Amiri", number: "2002")
        let keep = Self.person("Anna", [Self.iconic("Amiri")])
        var other = Self.person("Ben", [own])
        other.societyID = "654321"
        library.save(keep)
        library.save(other)
        let result = library.merge(keep: keep.id, other: other.id)
        let merged = try #require(result?.player)
        #expect(merged.characters.count == 2 && merged.characters(in: .pathfinder).map(\.id) == [own.id])
    }

    @Test("Two iconics of the same pregen fold into one; another pregen with the same number doesn't")
    func sameIconicFolds() throws {
        var library = Library()
        let kept = Self.iconic("Amiri")
        let twin = Self.iconic("Amiri", number: "2001", level: 5)
        let ezren = Self.iconic("Ezren", number: "2001")
        let keep = Self.person("Anna", [kept])
        let other = Self.person("Anna", [twin, ezren])
        library.save(keep)
        library.save(other)
        let result = library.merge(keep: keep.id, other: other.id)
        let merged = try #require(result?.player)
        #expect(merged.characters.map(\.id) == [kept.id, ezren.id])
        #expect(merged.characters[0].level == 5 && merged.characters.allSatisfy(\.isIconic))
    }

    @Test("The seats of the person merged away point at the kept person's same iconic, and at their own character")
    func seatsFollow() throws {
        var (library, session) = PeopleFixture.library()
        let kept = Self.iconic("Amiri")
        let twin = Self.iconic("Amiri", number: "2001")
        let quinn = CharacterGameTests.character("Quinn", number: "2001")
        let keep = Self.person("Anna", [kept])
        let other = Self.person("Anna", [twin, quinn])
        library.save(keep)
        library.save(other)
        var second = OrgPlaySession(campaignID: session.campaignID, scenarioID: session.scenarioID,
                                    day: "2026-12-11")
        session.seats = [Seat(player: other, character: twin)]
        second.seats = [Seat(player: other, character: quinn)]
        library.save(session)
        library.save(second)
        #expect(keep.characterIDs(matching: other) == [twin.id: kept.id])
        library.merge(keep: keep.id, other: other.id)
        let seats = library.orgPlaySessions.flatMap(\.seats)
        #expect(seats.map(\.playerID) == [keep.id, keep.id])
        #expect(Set(seats.map(\.characterID)) == [kept.id, quinn.id])
    }
}
