import Bestiary
import Foundation
import Testing
@testable import TurnkeeperKit

/// A session of made-up players, and lines as text recognition gives them for a form.
enum FormFixture {
    /// A seat for a made-up player without numbers.
    static func seat(_ playerName: String, _ characterName: String, societyID: String = "",
                     characterNumber: String = "") -> Seat {
        var character = OrgPlayCharacter(name: characterName, level: 3)
        character.characterNumber = characterNumber
        return Seat(player: OrgPlayPlayer(name: playerName, societyID: societyID), character: character)
    }

    /// A session with these seats, in a library that has it.
    static func session(_ seats: [Seat], game: Game = .pathfinder) -> (Library, OrgPlaySession) {
        var library = Library()
        let campaign = Campaign(name: "Demo event", game: game)
        library.save(campaign)
        var session = OrgPlaySession(campaignID: campaign.id, scenarioID: UUID(), day: "2026-12-15")
        session.seats = seats
        library.save(session)
        return (library, session)
    }

    /// A line of the form in row `row`, counted from the top, starting `left` across the page.
    static func line(_ text: String, row: Int, left: Double = 0.1, page: Int = 0, confidence: Double = 1)
        -> RecognizedLine {
        let box = LineBox(left: left, top: 0.1 + Double(row) * 0.04, width: 0.2, height: 0.02)
        return RecognizedLine(text: text, page: page, box: box, confidence: confidence)
    }
}

@Suite("Reading a form: whose number is whose")
struct FormReadingTests {
    private let kyra = FormFixture.seat("A. Player", "Kyra")
    private let ezren = FormFixture.seat("B. Player", "Ezren")
    private let kyrasLine = FormFixture.line("A. Player     123456-2003     Kyra", row: 2)
    private let ezrensLine = FormFixture.line("B. Player     200002-2002     Ezren", row: 3)

    private func reading(_ lines: [RecognizedLine], seats: [Seat], game: Game = .pathfinder) -> FormReading {
        let (library, session) = FormFixture.session(seats, game: game)
        return library.formReading(of: lines, for: session)
    }

    @Test("A number in a seat's row fills the seat's empty fields, and says where it was read")
    func finding() throws {
        let reading = reading([ezrensLine, kyrasLine], seats: [kyra, ezren])
        #expect(reading.findings.map(\.seatID) == [kyra.id, ezren.id], "in the seats' order")
        let finding = try #require(reading.findings.first)
        #expect(finding.number == FormNumber(societyID: "123456", characterNumber: "2003"))
        #expect(finding.fillsSocietyID && finding.fillsCharacterNumber && finding.id == kyra.id)
        #expect(finding.fillText == "Org Play ID 123456, character 2003")
        #expect(finding.line == kyrasLine && finding.readText == kyrasLine.text)
        #expect(reading.unassigned.isEmpty && !reading.isEmpty)
    }

    @Test("The name and the number may be lines of their own in one row, and either name will do")
    func row() throws {
        let lines = [
            FormFixture.line("123456-2003", row: 2, left: 0.4), FormFixture.line("Kyra", row: 2, left: 0.7),
            FormFixture.line("b. player", row: 3, left: 0.1), FormFixture.line("200002-2002", row: 3, left: 0.4)
        ]
        let reading = reading(lines, seats: [kyra, ezren])
        #expect(reading.findings.map(\.number.text) == ["123456-2003", "200002-2002"])
        #expect(reading.findings.first?.readText == "123456-2003  Kyra")
        #expect(reading.findings.last?.readText == "b. player  200002-2002", "left to right")
    }

    @Test("A line above or below, or on another page, is not in the row")
    func otherRows() {
        let above = [FormFixture.line("Kyra", row: 1), FormFixture.line("123456-2003", row: 2)]
        #expect(reading(above, seats: [kyra]).findings.isEmpty)
        let otherPage = [FormFixture.line("Kyra", row: 2, page: 1), FormFixture.line("123456-2003", row: 2)]
        #expect(reading(otherPage, seats: [kyra]).findings.isEmpty)
        var tall = FormFixture.line("Kyra", row: 2, left: 0.7)
        tall.box = LineBox(left: 0.7, top: 0.17, width: 0.2, height: 0.05)
        #expect(reading([tall, FormFixture.line("123456-2003", row: 2)], seats: [kyra]).findings.count == 1,
                "handwriting taller than print is in the row its middle is in")
    }

    @Test("A field the seat has that agrees with the form is never proposed; a seat with both gets nothing")
    func filledFields() {
        let hasID = FormFixture.seat("A. Player", "Kyra", societyID: "123456")
        let idOnly = reading([kyrasLine], seats: [hasID]).findings
        #expect(idOnly.map(\.fillText) == ["Character 2003"] && idOnly.first?.fillsSocietyID == false)
        let hasNumber = FormFixture.seat("A. Player", "Kyra", characterNumber: "2003")
        let numberOnly = reading([kyrasLine], seats: [hasNumber]).findings
        #expect(numberOnly.map(\.fillText) == ["Org Play ID 123456"])
        #expect(numberOnly.first?.fillsCharacterNumber == false)
        let hasBoth = FormFixture.seat("A. Player", "Kyra", societyID: "200002", characterNumber: "2009")
        #expect(reading([kyrasLine], seats: [hasBoth, ezren]).isEmpty, "nor is its number anyone else's")
    }

    @Test("A seat whose filled number differs from the form's gets nothing for the row, and no one else does")
    func differingField() {
        let otherID = FormFixture.seat("A. Player", "Kyra", societyID: "200002")
        #expect(reading([kyrasLine], seats: [otherID, ezren]).isEmpty, "the character number isn't proposed either")
        let otherNumber = FormFixture.seat("A. Player", "Kyra", characterNumber: "2009")
        #expect(reading([kyrasLine], seats: [otherNumber, ezren]).isEmpty, "nor is the Org Play ID")
        let both = reading([kyrasLine, ezrensLine], seats: [otherID, ezren])
        #expect(both.findings.map(\.seatID) == [ezren.id] && both.unassigned.isEmpty,
                "the other seats are read as before")
    }

    @Test("A seat whose rows hold two different numbers gets neither: both are left to the GM")
    func twoNumbersForOneSeat() {
        let lines = [kyrasLine, FormFixture.line("Kyra 200002-2004", row: 5)]
        let reading = reading(lines, seats: [kyra])
        #expect(reading.findings.isEmpty)
        #expect(reading.unassigned.map(\.number.text) == ["123456-2003", "200002-2004"], "in the form's order")
        #expect(reading.unassigned.map(\.id) == ["123456-2003", "200002-2004"])
    }

    @Test("The same number in two of a seat's rows is one number")
    func sameNumberTwice() {
        let lines = [kyrasLine, FormFixture.line("Kyra 123456-2003", row: 1, page: 1)]
        #expect(reading(lines, seats: [kyra]).findings.map(\.line) == [kyrasLine])
    }

    @Test("A number whose rows name two seats goes to neither")
    func twoSeatsForOneNumber() {
        let twin = FormFixture.seat("C. Player", "Kyra")
        let sameRow = reading([kyrasLine], seats: [kyra, twin])
        #expect(sameRow.findings.isEmpty && sameRow.unassigned.map(\.readText) == [kyrasLine.text])
        let twoRows = reading([kyrasLine, FormFixture.line("Ezren 123456-2003", row: 4)], seats: [kyra, ezren])
        #expect(twoRows.findings.isEmpty && twoRows.unassigned.count == 1)
    }

    @Test("A number no seat's name stands by is unassigned, unless a seat has it or no seat has room")
    func unassigned() {
        let stranger = FormFixture.line("C. Player  200002-2004  Lem", row: 4)
        let reading = reading([kyrasLine, stranger], seats: [kyra])
        #expect(reading.findings.count == 1)
        #expect(reading.unassigned.map(\.number.text) == ["200002-2004"] && reading.unassigned.first?.line == stranger)
        let full = FormFixture.seat("A. Player", "Kyra", societyID: "123456", characterNumber: "2003")
        #expect(self.reading([stranger], seats: [full]).isEmpty, "no seat has an empty field")
        let held = FormFixture.seat("D. Player", "Lini", societyID: "200002", characterNumber: "2004")
        #expect(self.reading([stranger], seats: [kyra, held]).isEmpty, "a seat has that very number")
    }

    @Test("The GM's own number is no player's")
    func gmRow() {
        let lines = [
            FormFixture.line("Event # 123456", row: 0), FormFixture.line("GM # 123456-2001", row: 0, left: 0.6),
            FormFixture.line("Game Master: 200002-2004", row: 1)
        ]
        #expect(reading(lines, seats: [kyra]).isEmpty)
    }

    @Test("A line read with little confidence is left out, with its number and its name")
    func confidence() {
        var unsure = kyrasLine
        unsure.confidence = 0.3
        #expect(reading([unsure], seats: [kyra]).isEmpty)
        let name = FormFixture.line("Kyra", row: 2, left: 0.7, confidence: 0.3)
        let lowName = reading([FormFixture.line("123456-2003", row: 2), name], seats: [kyra])
        #expect(lowName.findings.isEmpty && lowName.unassigned.count == 1)
        unsure.confidence = FormReading.leastConfidence
        #expect(reading([unsure], seats: [kyra]).findings.count == 1)
    }

    @Test("Only numbers of the session's game are read, and a Table Buddy has none")
    func gameAndTableBuddy() {
        #expect(reading([kyrasLine], seats: [kyra], game: .starfinder).isEmpty)
        let navasi = FormFixture.seat("A. Player", "Navasi")
        let line = FormFixture.line("A. Player 123456-2701 Navasi", row: 2)
        #expect(reading([line], seats: [navasi], game: .starfinder).findings.count == 1)
        var buddy = kyra
        buddy.isTableBuddy = true
        #expect(reading([kyrasLine], seats: [buddy]).isEmpty)
    }

    @Test("A handwritten name one letter off is still the seat's, for a name of five letters or more")
    func misreadName() {
        #expect(reading([FormFixture.line("Ezrem 200002-2002", row: 1)], seats: [ezren]).findings.count == 1)
        #expect(reading([FormFixture.line("Kyro 123456-2003", row: 1)], seats: [kyra]).findings.isEmpty)
    }

    @Test("A seat is named by its character and its player")
    func seatName() {
        #expect(kyra.nameWithPlayer == "Kyra (A. Player)")
        #expect(FormFixture.seat("", "Kyra").nameWithPlayer == "Kyra")
    }
}

/// The printed Event Reporting Form: a character's name has a row, and the row below it holds the Org Play ID, with
/// the character number after the dash as a piece of its own (#360).
@Suite("Reading a form: the printed layout")
struct PrintedFormReadingTests {
    private let kyra = FormFixture.seat("A. Player", "Kyra")
    private let ezren = FormFixture.seat("B. Player", "Ezren")

    private func printed(_ name: String, id: String, number: String, row: Int) -> [RecognizedLine] {
        [FormFixture.line("Character Name: \(name)", row: row),
         FormFixture.line("Level #", row: row + 1, left: 0.1),
         FormFixture.line("Org Play #: \(id)", row: row + 1, left: 0.3),
         FormFixture.line("-\(number)", row: row + 1, left: 0.55),
         FormFixture.line("Faction: Grand Archive", row: row + 1, left: 0.7)]
    }

    private func reading(_ lines: [RecognizedLine], seats: [Seat]) -> FormReading {
        let (library, session) = FormFixture.session(seats)
        return library.formReading(of: lines, for: session)
    }

    @Test("An ID and a character number in pieces of their own are one number, for the name in the row above")
    func joinsThePieces() throws {
        let lines = printed("Kyra", id: "123456", number: "2003", row: 2) + printed("Ezren", id: "200002",
                                                                                     number: "2002", row: 5)
        let reading = reading(lines, seats: [kyra, ezren])
        #expect(reading.findings.map(\.number.text) == ["123456-2003", "200002-2002"])
        #expect(reading.findings.map(\.seatID) == [kyra.id, ezren.id])
        #expect(reading.findings[0].readText.contains("Character Name: Kyra"), "the GM sees the name's row too")
        #expect(reading.unassigned.isEmpty)
    }

    @Test("A name row too far above, or none, leaves the number for the GM to give a seat")
    func nameRowOutOfReach() {
        let lines = [FormFixture.line("Character Name: Kyra", row: 2)]
            + printed("", id: "123456", number: "2003", row: 5).dropFirst()
        let reading = reading(Array(lines), seats: [kyra])
        #expect(reading.findings.isEmpty)
        #expect(reading.unassigned.map(\.number.text) == ["123456-2003"])
    }

    @Test("A row that names a seat itself is not given to the row above's seat")
    func ownRowWins() {
        let lines = [FormFixture.line("Character Name: Ezren", row: 2),
                     FormFixture.line("A. Player     123456-2003     Kyra", row: 3)]
        let reading = reading(lines, seats: [kyra, ezren])
        #expect(reading.findings.map(\.seatID) == [kyra.id])
    }

    @Test("A name above a number counts only after the form's own label, however it is misread a little")
    func labelNeeded() {
        let plain = [FormFixture.line("Kyra", row: 2), FormFixture.line("Org Play #: 123456", row: 3, left: 0.3),
                     FormFixture.line("-2003", row: 3, left: 0.55)]
        #expect(reading(plain, seats: [kyra]).findings.isEmpty)
        #expect(reading(plain, seats: [kyra]).unassigned.map(\.number.text) == ["123456-2003"])
        let misread = [FormFixture.line("Charatter Name Kyra", row: 2), plain[1], plain[2]]
        #expect(reading(misread, seats: [kyra]).findings.map(\.number.text) == ["123456-2003"])
    }

    @Test("A tall line with no digit across two rows doesn't join their pieces into a number")
    func tallLineBetweenRows() {
        var tall = FormFixture.line("scribble", row: 3, left: 0.8)
        tall.box = LineBox(left: 0.8, top: 0.215, width: 0.2, height: 0.07)
        let lines = [FormFixture.line("Character Name: Kyra", row: 2), FormFixture.line("Org Play #: 123456", row: 3),
                     FormFixture.line("-2003", row: 4), tall]
        #expect(reading(lines, seats: [kyra]).isEmpty)
    }

    @Test("Pieces on other rows never make a number")
    func piecesOnOtherRows() {
        let lines = [FormFixture.line("Character Name: Kyra", row: 2), FormFixture.line("Org Play #: 123456", row: 3),
                     FormFixture.line("-2003", row: 4)]
        #expect(reading(lines, seats: [kyra]).isEmpty)
    }
}
