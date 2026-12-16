import Bestiary
import Foundation

/// Tells which seat each Org Play number on a form belongs to (R14.29.2 to R14.29.4). A blank beats a guess: a
/// number goes to a seat only when its rows name that seat and no other, and that seat's rows hold no other number.
struct FormReader {
    /// The seats of people; a Table Buddy has no numbers.
    let seats: [Seat]
    let game: Game

    func reading(of lines: [RecognizedLine]) -> FormReading {
        let sightings = sightings(in: lines.filter { $0.confidence >= FormReading.leastConfidence })
        var seatIDsOfNumber: [FormNumber: Set<UUID>] = [:]
        var numbersOfSeat: [UUID: Set<FormNumber>] = [:]
        for sighting in sightings {
            seatIDsOfNumber[sighting.number, default: []].formUnion(sighting.seatIDs)
            for seatID in sighting.seatIDs { numbersOfSeat[seatID, default: []].insert(sighting.number) }
        }
        var reading = FormReading()
        var seen: Set<FormNumber> = []
        for sighting in sightings where seen.insert(sighting.number).inserted {
            let seatIDs = seatIDsOfNumber[sighting.number] ?? []
            if seatIDs.count == 1, let seat = seat(seatIDs.first), numbersOfSeat[seat.id]?.count == 1 {
                reading.findings += finding(of: sighting, for: seat)
            } else if isOpen(sighting.number) {
                reading.unassigned.append(UnassignedNumber(number: sighting.number, line: sighting.line,
                                                           readText: sighting.readText))
            }
        }
        reading.findings.sort { index(of: $0.seatID) < index(of: $1.seatID) }
        return reading
    }

    /// Every number on the form with its row and the seats the row names, in the form's order. The GM's own number
    /// is no player's and is left out.
    private func sightings(in lines: [RecognizedLine]) -> [Sighting] {
        let names = seats.map { (id: $0.id, names: [FormWords($0.characterName), FormWords($0.playerName)]) }
        return lines.sorted(by: Self.isBefore).flatMap { line -> [Sighting] in
            // Only a piece with a digit starts a row's reading: a tall name or note between two rows is in both, and
            // its own row would join their pieces into a number nobody wrote.
            guard line.text.contains(where: \.isNumber) else { return [] }
            // The row's pieces side by side: on the printed form the Org Play ID and the character number after
            // the dash are boxes of their own, which text recognition gives as pieces of their own (#360).
            var row = Self.row(of: line, in: lines)
            let text = row.map(\.text).joined(separator: " ")
            let numbers = FormNumber.numbers(in: text, of: game)
            guard !numbers.isEmpty, !Self.isTheGMs(FormWords(text)) else { return [] }
            var seatIDs = seatIDs(named: text, in: names)
            if seatIDs.isEmpty {
                // The printed form has the character's name in the row above its numbers, after its label.
                let above = Self.rowAbove(row, in: lines)
                let aboveText = above.map(\.text).joined(separator: " ")
                if FormWords(aboveText).holds(Self.nameLabel) {
                    seatIDs = self.seatIDs(named: aboveText, in: names)
                    if !seatIDs.isEmpty { row = above + row }
                }
            }
            return numbers.map { Sighting(number: $0, line: Self.line(of: $0, in: row) ?? line, row: row,
                                          seatIDs: seatIDs) }
        }
    }

    private func seatIDs(named text: String, in names: [(id: UUID, names: [FormWords])]) -> Set<UUID> {
        let words = FormWords(text)
        return Set(names.filter { $0.names.contains(where: words.holds) }.map(\.id))
    }

    /// What a number fills in on the seat its row names: its empty fields, when what the seat has filled is the
    /// number's own. A seat whose Org Play ID or character number differs from the number gets nothing, neither
    /// field: either the form was misread or the row is someone else's, and a blank beats a guess. Nothing either
    /// when the seat has both.
    private func finding(of sighting: Sighting, for seat: Seat) -> [FormFinding] {
        guard seat.lacksANumber, seat.agrees(with: sighting.number) else { return [] }
        return [FormFinding(seatID: seat.id, number: sighting.number, fillsSocietyID: seat.lacksSocietyID,
                            fillsCharacterNumber: seat.lacksCharacterNumber, line: sighting.line,
                            readText: sighting.readText)]
    }

    /// Whether a number no one seat could be told for is worth showing: no seat has it already, and a seat has an
    /// empty field to give it to.
    private func isOpen(_ number: FormNumber) -> Bool {
        !seats.contains { $0.holds(number) } && seats.contains(where: \.lacksANumber)
    }

    private func seat(_ id: UUID?) -> Seat? {
        seats.first { $0.id == id }
    }

    private func index(of seatID: UUID) -> Int {
        seats.firstIndex { $0.id == seatID } ?? seats.count
    }

    /// The lines in a line's row, left to right: those on its page whose middles are within half a line's height of
    /// its own, the taller line's. Two lines one above the other are never that close.
    private static func row(of line: RecognizedLine, in lines: [RecognizedLine]) -> [RecognizedLine] {
        lines.filter { other in
            other.page == line.page
                && abs(other.box.middle - line.box.middle) <= max(other.box.height, line.box.height) / 2
        }
        .sorted { $0.box.left < $1.box.left }
    }

    /// The printed form's label of a character's name; a row above a number counts as its name row only with it.
    private static let nameLabel = FormWords("Character Name")

    /// How far above a row its name row may be, in parts of the page's height: the printed form's name and number
    /// rows are about a thirtieth apart, and the next player's rows a good deal further.
    private static let nameRowReach = 0.05

    /// The row just above a row, when it is within `nameRowReach`; none otherwise.
    private static func rowAbove(_ row: [RecognizedLine], in lines: [RecognizedLine]) -> [RecognizedLine] {
        guard let top = row.map(\.box.middle).min(), let page = row.first?.page else { return [] }
        let above = lines.filter { $0.page == page && $0.box.middle < top && top - $0.box.middle <= nameRowReach }
        guard let nearest = above.max(by: { $0.box.middle < $1.box.middle }) else { return [] }
        return Self.row(of: nearest, in: lines)
    }

    /// The piece of a row that holds a number's Org Play ID, which is where the number is on the page.
    private static func line(of number: FormNumber, in row: [RecognizedLine]) -> RecognizedLine? {
        row.first { $0.text.contains(number.societyID) }
    }

    /// Whether a row is the GM's: it says "GM" or "Game Master" as words of their own.
    private static func isTheGMs(_ words: FormWords) -> Bool {
        words.holds(exactly: ["gm"]) || words.holds(exactly: ["game", "master"])
    }

    /// The form's order: page by page, top to bottom, left to right.
    private static func isBefore(_ one: RecognizedLine, _ other: RecognizedLine) -> Bool {
        (one.page, one.box.top, one.box.left) < (other.page, other.box.top, other.box.left)
    }
}

/// One number seen on the form: its line, the row the line is in, and the seats the row names.
private struct Sighting {
    var number: FormNumber
    var line: RecognizedLine
    var row: [RecognizedLine]
    var seatIDs: Set<UUID>

    var readText: String { row.map(\.text).joined(separator: "  ") }
}
