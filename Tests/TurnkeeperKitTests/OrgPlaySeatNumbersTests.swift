import Foundation
import Testing
@testable import TurnkeeperKit

/// A session with Ben seated as a new player on Lem, and what the GM then types on his seat.
private struct NumbersFixture {
    var library: Library
    var session: OrgPlaySession
    var sitting: NumbersSitting

    init(_ newPlayer: NewPlayer = NewPlayer(name: "Ben", characterName: "Lem")) {
        (library, session) = PeopleFixture.library()
        library.seat(newPlayer, in: &session)
        sitting = NumbersSitting(session)
    }

    /// Types numbers on the first seat, as the seat's fields do with every key: they stay on the seat.
    mutating func type(societyID: String, characterNumber: String) {
        session.seats[0].societyID = societyID
        session.seats[0].characterNumber = characterNumber
        library.save(session)
    }

    /// Leaves Who's here? or the session's page, and starts the next sitting.
    @discardableResult
    mutating func leave() -> [UUID: NumbersConflict] {
        let conflicts = library.saveSeatNumbers(of: session.id, since: sitting)
        sitting = NumbersSitting(session)
        return conflicts
    }

    var ben: OrgPlayPlayer? { library.orgPlayPlayers.first { $0.name == "Ben" } }
}

@Suite("Org Play People: numbers typed while seating")
struct OrgPlaySeatNumbersTests {
    @Test("A new player's Org Play ID and character number, digits only, are the person's and the seat's")
    func newPlayerNumbers() throws {
        var typed = NewPlayer(name: "Ben", characterName: "Lem")
        typed.societyID = "234-567 "
        typed.characterNumber = "20015"
        let fixture = NumbersFixture(typed)
        let seat = try #require(fixture.session.seats.first)
        #expect(seat.societyID == "234567" && seat.characterNumber == "2001")
        let ben = try #require(fixture.ben)
        #expect(ben.societyID == "234567" && ben.characters.map(\.characterNumber) == ["2001"])
        #expect(typed.isComplete && !NewPlayer(name: "Ben", characterName: " ").isComplete)
        #expect(!NewPlayer(name: "", characterName: "Lem").isComplete)
    }

    @Test("A number typed on a seat stays on the seat, and reaches the person only when the sitting is left")
    func typedNumberReachesThePersonAtTheEnd() throws {
        var fixture = NumbersFixture()
        fixture.type(societyID: "23", characterNumber: "2")
        #expect(fixture.ben?.societyID.isEmpty == true)
        fixture.type(societyID: "234567", characterNumber: "2001")
        #expect(fixture.ben?.societyID.isEmpty == true && fixture.ben?.characters[0].characterNumber.isEmpty == true)
        #expect(fixture.leave().isEmpty)
        let ben = try #require(fixture.ben)
        #expect(ben.societyID == "234567" && ben.characters[0].characterNumber == "2001")
        #expect(fixture.library.orgPlaySessions[0].seats[0].societyID == "234567")
    }

    @Test("A number corrected in the same sitting corrects the person's too")
    func correctedNumberReplacesThePersons() throws {
        var typed = NewPlayer(name: "Ben", characterName: "Lem")
        typed.societyID = "234568"
        typed.characterNumber = "2002"
        var fixture = NumbersFixture(typed)
        fixture.type(societyID: "234567", characterNumber: "2001")
        #expect(fixture.leave().isEmpty)
        let ben = try #require(fixture.ben)
        #expect(ben.societyID == "234567" && ben.characters[0].characterNumber == "2001")
    }

    @Test("A number corrected in a later sitting corrects the person's too, from what the seat held then")
    func correctedInALaterSitting() throws {
        var fixture = NumbersFixture()
        fixture.type(societyID: "234568", characterNumber: "2002")
        fixture.leave()
        fixture.type(societyID: "234567", characterNumber: "2002")
        #expect(fixture.leave().isEmpty)
        #expect(fixture.ben?.societyID == "234567" && fixture.ben?.characters[0].characterNumber == "2002")
    }

    @Test("A different number the person already had is kept, and the GM is told")
    func differentOldNumberIsKept() throws {
        var fixture = NumbersFixture()
        var ben = try #require(fixture.ben)
        ben.societyID = "111111"
        ben.characters[0].characterNumber = "2009"
        fixture.library.save(ben)
        fixture.type(societyID: "234567", characterNumber: "2001")
        let conflicts = fixture.leave()
        let seat = fixture.session.seats[0]
        #expect(conflicts == [seat.id: NumbersConflict(societyID: "111111", characterNumber: "2009")])
        #expect(fixture.ben?.societyID == "111111" && fixture.ben?.characters[0].characterNumber == "2009")
        #expect(fixture.session.noteOfKeptNumbers(conflicts) == "Some numbers differ from People's, which were "
                + "kept. Lem: People keeps Org Play ID 111111 and character number 2009.")
        #expect(fixture.session.noteOfKeptNumbers([:]).isEmpty)
        #expect(NumbersConflict(characterNumber: "2009").keptText == "character number 2009")
    }

    @Test("A seat nobody typed on tells the GM nothing, though its person's numbers differ by now")
    func untouchedSeatIsNotReported() throws {
        var typed = NewPlayer(name: "Ben", characterName: "Lem")
        typed.societyID = "234567"
        typed.characterNumber = "2001"
        var fixture = NumbersFixture(typed)
        var ben = try #require(fixture.ben)
        ben.societyID = "111111"
        ben.characters[0].characterNumber = "2009"
        fixture.library.save(ben)
        fixture.sitting = NumbersSitting(fixture.session)
        #expect(fixture.leave().isEmpty)
        #expect(fixture.ben?.societyID == "111111" && fixture.ben?.characters[0].characterNumber == "2009")
        fixture.type(societyID: "234567", characterNumber: "2002")
        // Once typed on, the seat tells of both its numbers.
        let kept = NumbersConflict(societyID: "111111", characterNumber: "2009")
        #expect(fixture.leave() == [fixture.session.seats[0].id: kept])
    }

    @Test("A field emptied on the seat leaves the person's number as it was")
    func emptiedFieldKeepsThePersons() {
        var typed = NewPlayer(name: "Ben", characterName: "Lem")
        typed.societyID = "234567"
        var fixture = NumbersFixture(typed)
        fixture.type(societyID: "", characterNumber: "")
        #expect(fixture.leave().isEmpty)
        #expect(fixture.ben?.societyID == "234567")
    }

    @Test("A seat that sat down during the sitting starts from what it was seated with")
    func seatedDuringTheSitting() throws {
        var fixture = NumbersFixture()
        var typed = NewPlayer(name: "Cleo", characterName: "Merisiel")
        typed.societyID = "345679"
        let seat = fixture.library.seat(typed, in: &fixture.session)
        fixture.sitting.follow(fixture.session)
        #expect(fixture.sitting.heldNumbers(of: seat) == HeldNumbers(societyID: "345679"))
        fixture.session.seats[1].societyID = "345678"
        fixture.library.save(fixture.session)
        fixture.sitting.follow(fixture.session)
        #expect(fixture.leave().isEmpty)
        #expect(fixture.library.orgPlayPlayers.first { $0.name == "Cleo" }?.societyID == "345678")
    }

    @Test("A seat that took another character starts from that character's number, and keeps its Org Play ID's")
    func characterChangedDuringTheSitting() throws {
        var typed = NewPlayer(name: "Ben", characterName: "Lem")
        typed.societyID = "234568"
        typed.characterNumber = "2001"
        var fixture = NumbersFixture(typed)
        var harsk = OrgPlayCharacter(name: "Harsk", level: 3)
        harsk.characterNumber = "2003"
        let seatID = fixture.session.seats[0].id
        fixture.type(societyID: "234567", characterNumber: "2001")
        fixture.library.changeCharacter(ofSeat: seatID, to: harsk, in: &fixture.session)
        fixture.sitting.follow(fixture.session)
        let held = fixture.sitting.heldNumbers(of: fixture.session.seats[0])
        #expect(held == HeldNumbers(societyID: "234568", characterNumber: "2003"))
        fixture.type(societyID: "234567", characterNumber: "2002")
        #expect(fixture.leave().isEmpty)
        let ben = try #require(fixture.ben)
        #expect(ben.societyID == "234567" && ben.characters.map(\.characterNumber) == ["2001", "2002"])
    }

    @Test("A seat the sitting never saw, or one playing another character than it saw, corrects nothing")
    func unknownSeatsCorrectNothing() {
        let fixture = NumbersFixture()
        var seat = fixture.session.seats[0]
        #expect(fixture.sitting.heldNumbers(of: seat) == HeldNumbers())
        seat.characterID = UUID()
        seat.characterNumber = "2005"
        #expect(fixture.sitting.heldNumbers(of: seat).characterNumber.isEmpty)
        let anna = OrgPlayFixture.player()
        #expect(fixture.sitting.heldNumbers(of: Seat(player: anna, character: anna.characters[0])) == HeldNumbers())
    }

    @Test("Leaving a session that is gone, or one with a Table Buddy, saves no numbers for them")
    func nothingToSave() throws {
        var fixture = NumbersFixture()
        fixture.library.seatTableBuddy("valeros", from: FakePregens(), in: &fixture.session)
        fixture.sitting.follow(fixture.session)
        #expect(fixture.leave().isEmpty)
        fixture.library.deleteOrgPlaySession(fixture.session.id)
        fixture.type(societyID: "234567", characterNumber: "2001")
        #expect(fixture.leave().isEmpty && fixture.ben?.societyID.isEmpty == true)
    }
}
