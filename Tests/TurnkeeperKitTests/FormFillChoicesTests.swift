import Foundation
import Testing
@testable import TurnkeeperKit

/// A form read for Kyra, with Ezren's and a stranger's numbers left to the GM: Ezren's row has no name on it.
private struct ChoicesFixture {
    var library: Library
    var session: OrgPlaySession
    var choices: FormFillChoices

    init() {
        let seats = [FormFixture.seat("A. Player", "Kyra"), FormFixture.seat("B. Player", "Ezren")]
        (library, session) = FormFixture.session(seats)
        let lines = [FormFixture.line("A. Player     123456-2003     Kyra", row: 2),
                     FormFixture.line("200002-2002", row: 3), FormFixture.line("200002-2004", row: 4)]
        choices = FormFillChoices(library.formReading(of: lines, for: session))
    }

    var kyra: Seat { session.seats[0] }
    var ezren: Seat { session.seats[1] }
    var finding: FormFinding { choices.reading.findings[0] }
    var ezrens: UnassignedNumber { choices.reading.unassigned[0] }
    var strangers: UnassignedNumber { choices.reading.unassigned[1] }

    mutating func fillIn() {
        session.fillEmptyNumbers(choices.fillings)
        library.save(session)
    }
}

@Suite("Reading a form: what the GM fills in")
struct FormFillChoicesTests {
    @Test("A finding is on and an unassigned number is off until the GM says otherwise")
    func defaults() {
        let fixture = ChoicesFixture()
        #expect(fixture.choices.isOn(fixture.finding) && fixture.choices.seatID(of: fixture.ezrens) == nil)
        #expect(fixture.choices.isAnythingOn)
        #expect(fixture.choices.fillings == [SeatFilling(seatID: fixture.kyra.id, number: fixture.finding.number)])
    }

    @Test("With the finding off and no number given, there is nothing to fill in")
    func nothingOn() {
        var fixture = ChoicesFixture()
        fixture.choices.setIsOn(false, for: fixture.finding)
        #expect(!fixture.choices.isOn(fixture.finding) && !fixture.choices.isAnythingOn)
        #expect(FormFillChoices(FormReading()).fillings.isEmpty)
    }

    @Test("An unassigned number goes to a seat with room that takes no other number")
    func giving() {
        var fixture = ChoicesFixture()
        #expect(fixture.choices.seats(toGive: fixture.ezrens, in: fixture.session).map(\.id) == [fixture.ezren.id],
                "Kyra takes her finding")
        fixture.choices.give(fixture.ezrens, to: fixture.ezren.id)
        #expect(fixture.choices.seatID(of: fixture.ezrens) == fixture.ezren.id)
        #expect(fixture.choices.seats(toGive: fixture.ezrens, in: fixture.session).map(\.id) == [fixture.ezren.id],
                "the seat it has stays its choice")
        #expect(fixture.choices.seats(toGive: fixture.strangers, in: fixture.session).isEmpty)
        #expect(fixture.choices.fillings.map(\.number.text) == ["123456-2003", "200002-2002"])
        fixture.choices.give(fixture.ezrens, to: nil)
        #expect(fixture.choices.seatID(of: fixture.ezrens) == nil && fixture.choices.fillings.count == 1)
    }

    @Test("A seat whose finding is off can take another number, until the finding is on again")
    func findingOffAndOn() {
        var fixture = ChoicesFixture()
        fixture.choices.setIsOn(false, for: fixture.finding)
        #expect(fixture.choices.seats(toGive: fixture.strangers, in: fixture.session).count == 2)
        fixture.choices.give(fixture.strangers, to: fixture.kyra.id)
        #expect(fixture.choices.fillings == [SeatFilling(seatID: fixture.kyra.id, number: fixture.strangers.number)])
        fixture.choices.setIsOn(true, for: fixture.finding)
        #expect(fixture.choices.seatID(of: fixture.strangers) == nil, "a seat takes one number")
        #expect(fixture.choices.fillings.map(\.number) == [fixture.finding.number])
    }

    @Test("Fill In writes the seats' empty fields, and the people get them when the page is left")
    func fillsIn() throws {
        var fixture = ChoicesFixture()
        let person = OrgPlayPlayer(name: "A. Player")
        var seated = fixture.session
        seated.seats[0].playerID = person.id
        fixture.library.save(person)
        fixture.library.save(seated)
        fixture.session = seated
        let sitting = NumbersSitting(seated)
        fixture.choices.give(fixture.ezrens, to: fixture.ezren.id)
        fixture.fillIn()
        #expect(fixture.kyra.societyID == "123456" && fixture.kyra.characterNumber == "2003")
        #expect(fixture.ezren.societyID == "200002" && fixture.ezren.characterNumber == "2002")
        #expect(fixture.session.seatsLackingNumbers.isEmpty)
        let conflicts = fixture.library.saveSeatNumbers(of: fixture.session.id, since: sitting)
        #expect(conflicts.isEmpty)
        #expect(fixture.library.orgPlayPlayers.first { $0.id == person.id }?.societyID == "123456")
    }

    @Test("A number typed since the form was read is never overwritten")
    func neverOverwrites() {
        var fixture = ChoicesFixture()
        fixture.session.seats[0].characterNumber = "2009"
        fixture.fillIn()
        #expect(fixture.kyra.societyID.isEmpty && fixture.kyra.characterNumber == "2009",
                "2009 isn't the read number's, so its ID would make a pair on nobody's row")
        fixture.session.seats[0].characterNumber = "2003"
        fixture.fillIn()
        #expect(fixture.kyra.societyID == "123456" && fixture.kyra.characterNumber == "2003",
                "a typed number that agrees still lets the empty one be filled")
    }

    @Test("A seat whose typed ID is another number's takes nothing, typed before or after the reading")
    func disagreeingSeatTakesNothing() {
        var fixture = ChoicesFixture()
        fixture.session.seats[0].societyID = "200002"
        fixture.fillIn()
        #expect(fixture.kyra.societyID == "200002" && fixture.kyra.characterNumber.isEmpty)
    }

    @Test("A number is offered only to seats whose typed field is its own")
    func givingOnlyWhereItAgrees() {
        var fixture = ChoicesFixture()
        fixture.choices.setIsOn(false, for: fixture.finding)
        fixture.session.seats[0].societyID = "111111"
        #expect(fixture.choices.seats(toGive: fixture.strangers, in: fixture.session).map(\.id) == [fixture.ezren.id])
        fixture.session.seats[0].societyID = "200002"
        #expect(fixture.choices.seats(toGive: fixture.strangers, in: fixture.session).count == 2)
    }

    @Test("A seat that left, or a Table Buddy's, takes nothing")
    func goneSeats() {
        var fixture = ChoicesFixture()
        let number = fixture.finding.number
        fixture.session.seats[1].isTableBuddy = true
        fixture.session.fillEmptyNumbers([SeatFilling(seatID: UUID(), number: number),
                                          SeatFilling(seatID: fixture.ezren.id, number: number)])
        #expect(fixture.session.seats.allSatisfy { $0.societyID.isEmpty && $0.characterNumber.isEmpty })
        #expect(fixture.session.seatsLackingNumbers.map(\.id) == [fixture.kyra.id])
    }
}
