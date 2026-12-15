import Bestiary
import Foundation

/// One line of text recognized on a page of a kept form (R14.29.5): what it says, where it is, and how sure the
/// recognition is of it.
public struct RecognizedLine: Sendable, Hashable {
    public var text: String
    /// The page it is on, from 0.
    public var page: Int
    public var box: LineBox
    /// How sure the recognition is of the text, from 0 to 1.
    public var confidence: Double

    public init(text: String, page: Int, box: LineBox, confidence: Double) {
        self.text = text
        self.page = page
        self.box = box
        self.confidence = confidence
    }
}

/// Where a line is on its page, in parts of the page's width and height, from the page's top left corner.
public struct LineBox: Sendable, Hashable {
    public var left: Double
    public var top: Double
    public var width: Double
    public var height: Double

    public init(left: Double, top: Double, width: Double, height: Double) {
        self.left = left
        self.top = top
        self.width = width
        self.height = height
    }

    /// How far down the page its middle is.
    var middle: Double { top + height / 2 }
}

/// What reading a session's kept form found (R14.29): for a seat the numbers to fill in, and the numbers no seat
/// could be told for. Nothing here is saved or sent: the GM confirms each one.
public struct FormReading: Sendable, Hashable {
    /// A line the recognition is less sure of than this is left out (R14.29.3). A number left out can still be
    /// typed; a wrong one would be reported under someone else's name.
    public static let leastConfidence = 0.5

    /// The seats a number was read for, in the seats' order.
    public var findings: [FormFinding] = []
    /// The numbers read that no one seat could be told for, in the form's order.
    public var unassigned: [UnassignedNumber] = []

    public init() {}

    public var isEmpty: Bool { findings.isEmpty && unassigned.isEmpty }
}

/// What a form's row would fill in on one seat: only the fields the seat has empty.
public struct FormFinding: Sendable, Hashable, Identifiable {
    public var seatID: UUID
    public var number: FormNumber
    /// Whether the seat's Org Play ID is empty, so the number's fills it.
    public var fillsSocietyID: Bool
    /// Whether the seat's character number is empty, so the number's fills it.
    public var fillsCharacterNumber: Bool
    /// The line the number was read from.
    public var line: RecognizedLine
    /// The text of the line's whole row, for the GM to check against the paper.
    public var readText: String

    public var id: UUID { seatID }

    /// What would be filled in, for the GM: "Org Play ID 123456, character 2003".
    public var fillText: String {
        if !fillsSocietyID { return "Character \(number.characterNumber)" }
        let societyID = "Org Play ID \(number.societyID)"
        return fillsCharacterNumber ? "\(societyID), character \(number.characterNumber)" : societyID
    }
}

/// A number read on the form that no one seat could be told for: the GM may give it to a seat.
public struct UnassignedNumber: Sendable, Hashable, Identifiable {
    public var number: FormNumber
    /// The line the number was read from.
    public var line: RecognizedLine
    /// The text of the line's whole row.
    public var readText: String

    public var id: String { number.text }
}

public extension Library {
    /// Reads a session's kept form from its recognized lines (R14.29): which seat each Org Play number on it
    /// belongs to, for the seats' empty fields only. A number counts when its character number is of the session's
    /// game; a Table Buddy has none.
    func formReading(of lines: [RecognizedLine], for session: OrgPlaySession) -> FormReading {
        FormReader(seats: session.seats.filter { !$0.isTableBuddy }, game: game(of: session)).reading(of: lines)
    }
}

public extension OrgPlaySession {
    /// The seats that lack an Org Play ID or a character number, which a read form or the GM can still fill in.
    /// A Table Buddy's seat has no numbers.
    var seatsLackingNumbers: [Seat] {
        seats.filter { !$0.isTableBuddy && $0.lacksANumber }
    }
}

extension Seat {
    var lacksSocietyID: Bool { societyID.trimmingCharacters(in: .whitespaces).isEmpty }
    var lacksCharacterNumber: Bool { characterNumber.trimmingCharacters(in: .whitespaces).isEmpty }
    var lacksANumber: Bool { lacksSocietyID || lacksCharacterNumber }

    /// Whether the seat has exactly this number already.
    func holds(_ number: FormNumber) -> Bool {
        societyID == number.societyID && characterNumber == number.characterNumber
    }

    /// Whether what the seat has filled is this number's own: an empty field agrees with any number.
    func agrees(with number: FormNumber) -> Bool {
        (lacksSocietyID || societyID == number.societyID)
            && (lacksCharacterNumber || characterNumber == number.characterNumber)
    }
}

public extension Seat {
    /// The seat for the GM, by its character and its player: "Kyra (A. Player)".
    var nameWithPlayer: String {
        playerName.isEmpty ? characterName : "\(characterName) (\(playerName))"
    }
}
