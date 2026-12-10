import Foundation
import Testing
@testable import TurnkeeperKit

@Suite("Org Play People: housekeeping")
struct OrgPlayHousekeepingTests {
    private let now = Date(timeIntervalSinceReferenceDate: 800_000_000)

    @Test("People not seated in a year, or never, are not seen lately; Me as GM isn't listed")
    func notSeenLately() {
        var library = Library()
        library.orgPlayPlayers = [
            PeopleFixture.person("Anna"),
            PeopleFixture.person("Ben", seatedAt: now.addingTimeInterval(-400 * 86_400)),
            PeopleFixture.person("Cleo", seatedAt: now.addingTimeInterval(-86_400)),
            PeopleFixture.me()
        ]
        #expect(library.notSeenLately(now: now).map(\.name) == ["Anna", "Ben"])
    }

    @Test("Merging is suggested for a shared Org Play ID, or a shared name and character")
    func suggestions() {
        var library = Library()
        var anna = PeopleFixture.person("Anna")
        anna.societyID = "123456"
        var annaAgain = PeopleFixture.person("A. Player", character: "Seoni")
        annaAgain.societyID = "123456"
        let ben = PeopleFixture.person("Ben", character: "Lem")
        let benAgain = PeopleFixture.person(" ben", character: "LEM")
        let otherBen = PeopleFixture.person("Ben", character: "Valeros")
        for person in [anna, annaAgain, ben, benAgain, otherBen] { library.save(person) }
        let found = library.mergeSuggestions()
        #expect(found.count == 2)
        let pairs = found.map { ($0.reason, Set([$0.first.id, $0.second.id])) }
        #expect(pairs.contains { $0 == (.sameSocietyID, [anna.id, annaAgain.id]) })
        #expect(pairs.contains { $0 == (.sameNameAndCharacter, [ben.id, benAgain.id]) })
    }

    @Test("Merging unions characters by number, else name, events and seating, and deletes the other")
    func merge() throws {
        var library = Library()
        let (first, second) = (UUID(), UUID())
        var keep = PeopleFixture.person("Anna", seatedAt: now, at: [first])
        keep.characters[0].characterNumber = "2003"
        var other = PeopleFixture.person("", character: "Kyra B.", seatedAt: now.addingTimeInterval(60), at: [second])
        other.societyID = "123456"
        other.notes = "Discord: anna"
        other.characters[0].characterNumber = "2003"
        other.characters[0].level = 5
        other.characters[0].faction = "Envoy's Alliance"
        other.characters.append(OrgPlayCharacter(name: "kyra", level: 1))
        other.characters.append(OrgPlayCharacter(name: "Seoni", level: 2))
        library.save(keep)
        library.save(other)
        let result = library.merge(keep: keep.id, other: other.id)
        let merged = try #require(result)
        #expect(merged.id == keep.id && merged.name == "Anna" && merged.societyID == "123456")
        #expect(merged.notes == "Discord: anna" && merged.campaignIDs == [first, second])
        #expect(merged.lastSeatedAt == now.addingTimeInterval(60))
        #expect(merged.characters.map(\.name) == ["Kyra", "Seoni"])
        #expect(merged.characters[0].level == 5 && merged.characters[0].faction == "Envoy's Alliance")
        #expect(library.activeOrgPlayPlayers.map(\.id) == [keep.id])
    }

    @Test("Merging keeps Me as GM whichever side Me is on, and refuses a missing or same person")
    func mergeKeepsMe() throws {
        var library = Library()
        let anna = PeopleFixture.person("Anna")
        library.save(anna)
        library.save(PeopleFixture.me())
        let result = library.merge(keep: anna.id, other: OrgPlayPlayer.meID)
        let merged = try #require(result)
        #expect(merged.isMe && library.activeOrgPlayPlayers.map(\.id) == [OrgPlayPlayer.meID])
        let same = library.merge(keep: OrgPlayPlayer.meID, other: OrgPlayPlayer.meID)
        let missing = library.merge(keep: OrgPlayPlayer.meID, other: anna.id)
        #expect(same == nil && missing == nil)
    }

    @Test("Me as GM can't be deleted; anyone else can, and sessions keep their seats")
    func delete() {
        var library = Library()
        let anna = OrgPlayFixture.player()
        library.save(anna)
        library.save(PeopleFixture.me())
        library.save(OrgPlayFixture.session())
        library.deleteOrgPlayPlayer(OrgPlayPlayer.meID)
        library.deleteOrgPlayPlayer(anna.id)
        #expect(library.me != nil && library.activeOrgPlayPlayers.count == 1)
        #expect(library.orgPlaySessions[0].seats.count == 1)
    }

    @Test("Removing a character takes it from the person and records the removal")
    func removeCharacter() throws {
        var library = Library()
        var anna = OrgPlayFixture.player()
        anna.characters.append(OrgPlayCharacter(name: "Seoni", level: 2))
        library.save(anna)
        library.removeCharacter(anna.characters[0].id, from: anna.id)
        library.removeCharacter(anna.characters[0].id, from: UUID())
        let saved = try #require(library.orgPlayPlayers.first)
        #expect(saved.characters.map(\.name) == ["Seoni"])
        #expect(saved.removedCharacters.map(\.id) == [anna.characters[0].id])
    }
}
