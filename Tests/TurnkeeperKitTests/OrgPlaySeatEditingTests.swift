import Foundation
import Testing
@testable import TurnkeeperKit

/// Anna (123456) seated on Kyra (2003) at level 10 in a level 3 to 6 scenario's session; she also has Lini (2004),
/// at level 2.
private struct SeatedFixture {
    var library: Library
    var session: OrgPlaySession
    let anna: OrgPlayPlayer
    let seat: Seat

    init() {
        (library, session) = PeopleFixture.library()
        var anna = OrgPlayFixture.player()
        var lini = OrgPlayCharacter(name: "Lini", level: 2)
        lini.characterNumber = "2004"
        anna.characters.append(lini)
        library.save(anna)
        self.anna = anna
        seat = library.seat(Seating(player: anna, character: anna.characters[0], level: 10), in: &session)
    }

    var storedAnna: OrgPlayPlayer? { library.orgPlayPlayers.first { $0.id == anna.id } }
    var storedSeats: [Seat] { library.orgPlaySessions.first { $0.id == session.id }?.seats ?? [] }
}

@Suite("Org Play People: changing a seat's character and level")
struct OrgPlaySeatEditingTests {
    @Test("A seat takes another of its person's characters: its ID, name, number and level")
    func changeToAnotherCharacter() throws {
        var fixture = SeatedFixture()
        let lini = fixture.anna.characters[1]
        let changed = fixture.library.changeCharacter(ofSeat: fixture.seat.id, to: lini, in: &fixture.session)
        let seat = try #require(changed)
        #expect(seat.id == fixture.seat.id && seat.playerID == fixture.anna.id)
        #expect(seat.characterID == lini.id && seat.characterName == "Lini" && seat.characterNumber == "2004")
        #expect(seat.level == 2 && seat.societyID == "123456" && seat.playerName == "Anna")
        #expect(fixture.storedSeats == [seat])
        #expect(fixture.storedAnna?.characters.map(\.name) == ["Kyra", "Lini"])
    }

    @Test("A seat that changes character keeps its place, its flags and its XP")
    func changeKeepsPlaceAndFlags() throws {
        var fixture = SeatedFixture()
        fixture.library.seat(NewPlayer(name: "Ben", characterName: "Lem"), in: &fixture.session)
        fixture.session.seats[0].isSlowTrack = true
        fixture.session.seats[0].usesReplay = true
        fixture.session.seats[0].died = true
        fixture.session.seats[0].gainedInfamy = true
        fixture.session.seats[0].experience = 2
        fixture.library.save(fixture.session)
        let lini = fixture.anna.characters[1]
        fixture.library.changeCharacter(ofSeat: fixture.seat.id, to: lini, in: &fixture.session)
        let seat = try #require(fixture.storedSeats.first)
        #expect(fixture.storedSeats.map(\.characterName) == ["Lini", "Lem"])
        #expect(seat.isSlowTrack && seat.usesReplay && seat.died && seat.gainedInfamy && seat.experience == 2)
    }

    @Test("A new character is added to the person, at its level, and the event and time are recorded")
    func changeToANewCharacter() throws {
        var fixture = SeatedFixture()
        let level = fixture.library.startingLevel(for: fixture.session)
        let seelah = OrgPlayCharacter(name: "Seelah", level: level)
        let changed = fixture.library.changeCharacter(ofSeat: fixture.seat.id, to: seelah, in: &fixture.session)
        let seat = try #require(changed)
        #expect(seat.characterID == seelah.id && seat.characterName == "Seelah" && seat.level == 3)
        #expect(seat.characterNumber.isEmpty)
        let anna = try #require(fixture.storedAnna)
        #expect(anna.characters.map(\.name) == ["Kyra", "Lini", "Seelah"])
        #expect(anna.characters[0].level == 10 && anna.campaignIDs == [fixture.session.campaignID])
    }

    @Test("A number typed for the character being left fills that character's empty number")
    func changeSavesTheNumberTyped() throws {
        var (library, session) = PeopleFixture.library()
        let seat = library.seat(NewPlayer(name: "Ben", characterName: "Lem"), in: &session)
        session.seats[0].societyID = "234567"
        session.seats[0].characterNumber = "2001"
        library.save(session)
        library.changeCharacter(ofSeat: seat.id, to: OrgPlayCharacter(name: "Harsk", level: 3), in: &session)
        let ben = try #require(library.orgPlayPlayers.first)
        #expect(ben.societyID == "234567")
        #expect(ben.characters.map(\.characterNumber) == ["2001", ""])
        #expect(session.seats[0].characterName == "Harsk" && session.seats[0].characterNumber.isEmpty)
        #expect(session.seats[0].societyID == "234567")
    }

    @Test("A seated person changes to an iconic, with its sheet; the seat keeps its number, the iconic has none")
    func changeToAnIconic() throws {
        var fixture = SeatedFixture()
        let iconic = IconicSeating(player: fixture.anna, pregenKey: "ezren", level: 4)
        let changed = fixture.library.changeCharacter(to: iconic, from: FakePregens(), in: &fixture.session)
        let seat = try #require(changed)
        #expect(seat.id == fixture.seat.id && seat.characterName == "Ezren" && seat.level == 4)
        let ezren = try #require(fixture.storedAnna?.characters.last)
        #expect(ezren.id == seat.characterID && ezren.link?.characterID == "ezren")
        #expect(ezren.sheet?.defenses.armorClass == 3 && ezren.isIconic)
        #expect(seat.characterNumber == "2003" && ezren.characterNumber.isEmpty)
        #expect(fixture.storedAnna?.characters.first?.characterNumber == "2003")
        #expect(fixture.library.table(for: fixture.session).members.first?.sheet?.defenses.armorClass == 3)
    }

    @Test("An iconic that doesn't exist, or a person who isn't seated, changes nothing")
    func changeToAnIconicRefused() {
        var fixture = SeatedFixture()
        let unknown = IconicSeating(player: fixture.anna, pregenKey: "nobody", level: 4)
        #expect(fixture.library.changeCharacter(to: unknown, from: FakePregens(), in: &fixture.session) == nil)
        let stranger = IconicSeating(player: OrgPlayPlayer(name: "Ben"), pregenKey: "ezren", level: 4)
        #expect(fixture.library.changeCharacter(to: stranger, from: FakePregens(), in: &fixture.session) == nil)
        #expect(fixture.storedSeats == [fixture.seat])
    }

    @Test("A Table Buddy's seat, a seat whose person is gone and a seat that isn't there can't change character")
    func changeRefused() throws {
        var fixture = SeatedFixture()
        let added = fixture.library.seatTableBuddy("valeros", from: FakePregens(), in: &fixture.session)
        let buddy = try #require(added)
        let lini = fixture.anna.characters[1]
        #expect(fixture.library.changeCharacter(ofSeat: buddy.id, to: lini, in: &fixture.session) == nil)
        #expect(fixture.library.changeCharacter(ofSeat: UUID(), to: lini, in: &fixture.session) == nil)
        fixture.library.deleteOrgPlayPlayer(fixture.anna.id)
        #expect(fixture.library.changeCharacter(ofSeat: fixture.seat.id, to: lini, in: &fixture.session) == nil)
        #expect(fixture.storedSeats == [fixture.seat, buddy])
    }

    @Test("A seat's level goes to the seat and back to the person's character")
    func changeLevel() {
        var fixture = SeatedFixture()
        fixture.library.changeLevel(ofSeat: fixture.seat.id, to: 11, in: &fixture.session)
        #expect(fixture.session.seats[0].level == 11 && fixture.storedSeats[0].level == 11)
        #expect(fixture.storedAnna?.characters.map(\.level) == [11, 2])
    }

    @Test("A Table Buddy's level, or that of a seat whose person is gone, changes on the seat alone")
    func changeLevelWithoutAPerson() throws {
        var fixture = SeatedFixture()
        let added = fixture.library.seatTableBuddy("valeros", from: FakePregens(), in: &fixture.session)
        let buddy = try #require(added)
        fixture.library.changeLevel(ofSeat: buddy.id, to: 5, in: &fixture.session)
        fixture.library.deleteOrgPlayPlayer(fixture.anna.id)
        fixture.library.changeLevel(ofSeat: fixture.seat.id, to: 9, in: &fixture.session)
        fixture.library.changeLevel(ofSeat: UUID(), to: 1, in: &fixture.session)
        #expect(fixture.storedSeats.map(\.level) == [9, 5])
        #expect(fixture.storedAnna?.characters.map(\.level) == [10, 2])
    }

    @Test("A session knows who is seated in it, and each person's seat; a Table Buddy is no one")
    func seatedPeople() throws {
        var fixture = SeatedFixture()
        let added = fixture.library.seatTableBuddy("valeros", from: FakePregens(), in: &fixture.session)
        let buddy = try #require(added)
        #expect(fixture.session.seatedPlayerIDs == [fixture.anna.id])
        #expect(fixture.session.seat(of: fixture.anna.id) == fixture.seat)
        #expect(fixture.session.seat(of: buddy.playerID) == nil && fixture.session.seat(of: UUID()) == nil)
    }
}
