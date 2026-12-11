import Foundation
import Testing
@testable import TurnkeeperKit

@Suite("Org Play People: adding, merging and deleting in All People")
struct OrgPlayPeopleEditingTests {
    @Test("Adding a person trims the name and notes, keeps digits of the Org Play ID, and stamps when")
    func add() throws {
        var library = Library()
        let added = library.addPerson(NewPerson(name: "  A. Player ", societyID: "12-34 56", notes: " Discord "))
        let player = try #require(added)
        #expect(player.name == "A. Player" && player.societyID == "123456" && player.notes == "Discord")
        #expect(player.createdAt != nil && library.activeOrgPlayPlayers == [player])
    }

    @Test("Saving a copy without a creation time keeps the stored one; a moved-in person stays without")
    func saveKeepsCreation() throws {
        var library = Library()
        let added = library.addPerson(NewPerson(name: "Anna"))
        var copy = try #require(added)
        let made = copy.createdAt
        copy.createdAt = nil
        copy.notes = "Discord"
        library.save(copy)
        #expect(library.activeOrgPlayPlayers.first?.createdAt == made)
        var movedIn = PeopleFixture.person("Ben")
        library.orgPlayPlayers.append(movedIn)
        movedIn.notes = "Seated"
        library.save(movedIn)
        #expect(library.orgPlayPlayers.first { $0.id == movedIn.id }?.createdAt == nil)
    }

    @Test("A merge keeps both people's notes when they differ, one per line, and one copy when the same")
    func mergeKeepsBothNotes() throws {
        var library = Library()
        var keep = PeopleFixture.person("Anna")
        keep.notes = "Discord: anna"
        var other = PeopleFixture.person("Anna")
        other.notes = "Prefers ranged characters"
        var twin = PeopleFixture.person("Anna")
        twin.notes = " Discord: anna "
        for person in [keep, other, twin] { library.save(person) }
        let first = library.merge(keep: keep.id, other: other.id)
        #expect(first?.player.notes == "Discord: anna\nPrefers ranged characters")
        var kept = try #require(first?.player)
        kept.notes = "Discord: anna"
        library.save(kept)
        let second = library.merge(keep: keep.id, other: twin.id)
        #expect(second?.player.notes == "Discord: anna")
    }

    @Test("A person without a name isn't added")
    func addWithoutName() {
        var library = Library()
        #expect(library.addPerson(NewPerson(name: "   ", societyID: "123456")) == nil)
        #expect(library.orgPlayPlayers.isEmpty && !NewPerson().isComplete)
    }

    @Test("A merge keeps Me, else the one with an Org Play ID, else the older")
    func keeper() {
        var anna = PeopleFixture.person("Anna")
        anna.createdAt = Date(timeIntervalSinceReferenceDate: 100)
        var annaAgain = PeopleFixture.person("Anna")
        annaAgain.createdAt = Date(timeIntervalSinceReferenceDate: 50)
        var numbered = PeopleFixture.person("Anna")
        numbered.societyID = "123456"
        let me = PeopleFixture.me()
        var movedIn = PeopleFixture.person("Anna")
        movedIn.createdAt = nil
        #expect(OrgPlayPlayer.keeps(me, over: numbered) && !OrgPlayPlayer.keeps(numbered, over: me))
        #expect(OrgPlayPlayer.keeps(numbered, over: anna) && !OrgPlayPlayer.keeps(anna, over: numbered))
        #expect(OrgPlayPlayer.keeps(annaAgain, over: anna) && !OrgPlayPlayer.keeps(anna, over: annaAgain))
        #expect(OrgPlayPlayer.keeps(movedIn, over: annaAgain))
        var twin = movedIn
        twin.id = UUID()
        #expect(OrgPlayPlayer.keeps(movedIn, over: twin) != OrgPlayPlayer.keeps(twin, over: movedIn))
    }

    @Test("Merging two picks the one to keep, whichever is named first, and refuses a missing person")
    func mergePicksKeeper() throws {
        var library = Library()
        let added = (library.addPerson(NewPerson(name: "Anna")),
                     library.addPerson(NewPerson(name: "A. Player", societyID: "123456")))
        let anna = try #require(added.0)
        let numbered = try #require(added.1)
        let result = library.merge(anna.id, numbered.id)
        let merged = try #require(result)
        #expect(merged.player.id == numbered.id && merged.player.name == "A. Player")
        #expect(library.activeOrgPlayPlayers.map(\.id) == [numbered.id])
        #expect(library.merge(anna.id, numbered.id) == nil && library.merge(numbered.id, UUID()) == nil)
    }

    @Test("A merge points the other's seats at the one kept, with the matching character, and keeps the copy")
    func mergePointsSeats() throws {
        var (library, session) = PeopleFixture.library()
        var keep = PeopleFixture.person("Anna", character: "Kyra")
        keep.societyID = "123456"
        let other = PeopleFixture.person("anna", character: "KYRA")
        library.save(keep)
        library.save(other)
        library.seat(Seating(player: other, character: other.characters[0], level: 4), in: &session)
        let result = library.merge(keep: keep.id, other: other.id)
        #expect(result != nil)
        let seat = try #require(library.orgPlaySessions.first { $0.id == session.id }?.seats.first)
        #expect(seat.playerID == keep.id && seat.characterID == keep.characters[0].id)
        #expect(seat.playerName == "anna" && seat.characterName == "KYRA" && seat.level == 4)
    }

    @Test("A merge leaves the other's seat where the kept person is already seated in the same session")
    func mergeKeepsBothSeats() throws {
        var (library, session) = PeopleFixture.library()
        let keep = PeopleFixture.person("Anna", character: "Kyra")
        let other = PeopleFixture.person("Anna", character: "Seoni")
        library.save(keep)
        library.save(other)
        library.seat(Seating(player: keep, character: keep.characters[0], level: 3), in: &session)
        library.seat(Seating(player: other, character: other.characters[0], level: 3), in: &session)
        library.merge(keep: keep.id, other: other.id)
        let seats = try #require(library.orgPlaySessions.first { $0.id == session.id }?.seats)
        #expect(seats.map(\.playerID) == [keep.id, other.id])
    }

    @Test("A synced person keeps the earlier of two creation times")
    func syncKeepsEarliestCreation() {
        var newer = PeopleFixture.person("Anna")
        newer.createdAt = Date(timeIntervalSinceReferenceDate: 200)
        var older = newer
        older.createdAt = Date(timeIntervalSinceReferenceDate: 100)
        #expect(OrgPlayPlayer.merging(newer: newer, older: older).createdAt == older.createdAt)
    }
}
