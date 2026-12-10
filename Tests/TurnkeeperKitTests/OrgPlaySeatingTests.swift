import Foundation
import Testing
@testable import TurnkeeperKit

@Suite("Org Play People: seating, numbers and warnings")
struct OrgPlaySeatingTests {
    @Test("Seating a known person copies them at the chosen level and writes the level back to the character")
    func seatKnown() throws {
        var (library, session) = PeopleFixture.library()
        let anna = OrgPlayFixture.player()
        library.save(anna)
        let seat = library.seat(Seating(player: anna, character: anna.characters[0], level: 11), in: &session)
        #expect(seat.level == 11 && seat.characterName == "Kyra" && seat.playerID == anna.id)
        #expect(library.orgPlaySessions[0].seats == [seat])
        let saved = try #require(library.orgPlayPlayers.first)
        #expect(saved.characters[0].level == 11)
        #expect(saved.campaignIDs == [session.campaignID])
        #expect(saved.lastSeatedAt != nil)
    }

    @Test("Seating a person on a new character adds it to them, and the event is listed once")
    func seatNewCharacter() throws {
        var (library, session) = PeopleFixture.library()
        var anna = OrgPlayFixture.player()
        anna.campaignIDs = [session.campaignID]
        library.save(anna)
        let seoni = OrgPlayCharacter(name: "Seoni", level: library.startingLevel(for: session))
        library.seat(Seating(player: anna, character: seoni, level: seoni.level), in: &session)
        let saved = try #require(library.orgPlayPlayers.first)
        #expect(saved.characters.map(\.name) == ["Kyra", "Seoni"])
        #expect(saved.characters[1].level == 3)
        #expect(saved.campaignIDs == [session.campaignID])
    }

    @Test("A new player is made from a name and a character at the scenario's lowest level")
    func seatNewPlayer() throws {
        var (library, session) = PeopleFixture.library()
        let seat = library.seat(NewPlayer(name: " Ben ", characterName: "Lem"), in: &session)
        #expect(seat.playerName == "Ben" && seat.characterName == "Lem" && seat.level == 3)
        let ben = try #require(library.orgPlayPlayers.first)
        #expect(ben.id == seat.playerID && ben.characters.map(\.id) == [seat.characterID])
        let typed = library.seat(NewPlayer(name: "Cleo", characterName: "Ezren", level: 5), in: &session)
        #expect(typed.level == 5 && session.seats.count == 2)
    }

    @Test("Seating a person already in the session returns their seat and adds no second one")
    func seatTwice() {
        var (library, session) = PeopleFixture.library()
        let anna = OrgPlayFixture.player()
        library.save(anna)
        let first = library.seat(Seating(player: anna, character: anna.characters[0], level: 4), in: &session)
        let seoni = OrgPlayCharacter(name: "Seoni", level: 5)
        let again = library.seat(Seating(player: anna, character: seoni, level: 5), in: &session)
        #expect(again == first && session.seats == [first])
        #expect(library.orgPlayPlayers.first?.characters.map(\.name) == ["Kyra"])
    }

    @Test("Seating a deleted person seats a fresh copy under a new ID, and the deleted one stays deleted")
    func seatDeleted() throws {
        var (library, session) = PeopleFixture.library()
        let anna = OrgPlayFixture.player()
        library.save(anna)
        library.deleteOrgPlayPlayer(anna.id)
        let seat = library.seat(Seating(player: anna, character: anna.characters[0], level: 4), in: &session)
        #expect(seat.playerID != anna.id && seat.societyID == "123456")
        let live = try #require(library.activeOrgPlayPlayers.first)
        #expect(live.id == seat.playerID && live.name == "Anna" && live.characters.map(\.name) == ["Kyra"])
        #expect(library.orgPlayPlayers.first { $0.id == anna.id }?.isDeleted == true)
    }

    @Test("A scenario without a level range starts new characters at level 1")
    func startingLevelFallback() {
        let library = Library()
        #expect(library.startingLevel(for: OrgPlayFixture.session()) == 1)
    }

    @Test("Numbers typed on a seat fill the person's empty ones")
    func numbersFillEmpty() throws {
        var (library, session) = PeopleFixture.library()
        var seat = library.seat(NewPlayer(name: "Ben", characterName: "Lem"), in: &session)
        seat.societyID = "123456"
        seat.characterNumber = "2001"
        let conflict = library.saveNumbers(from: seat)
        #expect(conflict.isEmpty)
        let ben = try #require(library.orgPlayPlayers.first)
        #expect(ben.societyID == "123456" && ben.characters[0].characterNumber == "2001")
    }

    @Test("A number the person already has otherwise is kept and returned as a conflict")
    func numbersConflict() throws {
        var library = Library()
        let anna = OrgPlayFixture.player()
        library.save(anna)
        var seat = Seat(player: anna, character: anna.characters[0])
        seat.societyID = "654321"
        seat.characterNumber = "2009"
        let conflict = library.saveNumbers(from: seat)
        #expect(conflict == NumbersConflict(societyID: "123456", characterNumber: "2003"))
        let saved = try #require(library.orgPlayPlayers.first)
        #expect(saved.societyID == "123456" && saved.characters[0].characterNumber == "2003")
    }

    @Test("Numbers for a person who is gone change nothing")
    func numbersForMissingPerson() {
        var library = Library()
        let anna = OrgPlayFixture.player()
        let conflict = library.saveNumbers(from: Seat(player: anna, character: anna.characters[0]))
        #expect(conflict.isEmpty && library.orgPlayPlayers.isEmpty)
    }

    @Test("An Org Play ID and character number seen with another name warn with that name")
    func otherNames() {
        var library = Library()
        let anna = OrgPlayFixture.player()
        library.save(anna)
        var lem = anna.characters[0]
        lem.name = "Lem"
        var session = OrgPlayFixture.session()
        session.seats.append(Seat(player: anna, character: lem))
        library.save(session)
        var seat = Seat(player: anna, character: anna.characters[0])
        #expect(library.otherCharacterNames(for: seat) == ["Lem"])
        seat.characterName = "lem"
        #expect(library.otherCharacterNames(for: seat) == ["Kyra"])
        seat.characterName = "Ezren"
        #expect(library.otherCharacterNames(for: seat) == ["Kyra", "Lem"])
        seat.characterNumber = ""
        #expect(library.otherCharacterNames(for: seat).isEmpty)
    }
}
