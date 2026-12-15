import Bestiary
import Foundation

/// An Org Play number as a reporting form has it, "123456-2003": the player's Org Play ID and the number of the
/// character they played.
public struct FormNumber: Sendable, Hashable {
    public var societyID: String
    public var characterNumber: String

    public init(societyID: String, characterNumber: String) {
        self.societyID = societyID
        self.characterNumber = characterNumber
    }

    /// As it is written on the form, "123456-2003".
    public var text: String { "\(societyID)-\(characterNumber)" }
}

/// Finding the Org Play numbers in a line of a form's text (R14.29.1). A blank beats a guess, so what doesn't look
/// like a number through and through is left out.
extension FormNumber {
    /// An Org Play ID has as many digits as one can be typed with.
    static let societyIDLength = 1...SocietyNumber.organizedPlayIDLength
    /// A character number has three or four digits.
    static let characterNumberLength = 3...SocietyNumber.characterNumberLength
    /// How many spaces may stand on each side of the dash, as in "123456 - 2003". More is two columns.
    private static let spacesAroundDash = 2
    private static let dashes: Set<Character> = ["-", "–", "—"]
    /// What text recognition reads for a digit now and then, inside a number.
    private static let digitOfLetter: [Character: Character] = [
        "O": "0", "o": "0", "I": "1", "l": "1", "|": "1", "S": "5", "B": "8"
    ]

    /// The Org Play numbers in a line, in its order: `<Org Play ID>-<character number>` with a hyphen or a dash,
    /// for a character of `game`. A character number of the other game, or of neither, is some other number.
    static func numbers(in text: String, of game: Game) -> [FormNumber] {
        let characters = Array(text)
        return characters.indices.filter { dashes.contains(characters[$0]) }.compactMap { dash in
            number(around: dash, in: characters)
        }
        .filter { OrgPlayCharacter.game(ofNumber: $0.characterNumber) == game }
    }

    /// The number whose dash is at `dash`: the run of digits before it and the run after it, each standing by
    /// itself. A run that touches a letter, a slash or another dash is part of a word, a date or a longer number.
    private static func number(around dash: Int, in characters: [Character]) -> FormNumber? {
        var start = dash - 1
        while start >= 0, dash - 1 - start < spacesAroundDash, characters[start] == " " { start -= 1 }
        var end = dash + 1
        while end < characters.count, end - dash - 1 < spacesAroundDash, characters[end] == " " { end += 1 }
        let before = Array(characters.prefix(start + 1).reversed().prefix(while: isDigitLike).reversed())
        let after = Array(characters.dropFirst(end).prefix(while: isDigitLike))
        let leading = start - before.count
        let trailing = end + after.count
        guard leading < 0 || standsApart(characters[leading]),
              trailing >= characters.count || standsApart(characters[trailing]),
              let societyID = digits(of: before, length: societyIDLength),
              let characterNumber = digits(of: after, length: characterNumberLength) else { return nil }
        return FormNumber(societyID: societyID, characterNumber: characterNumber)
    }

    private static func isRealDigit(_ character: Character) -> Bool {
        character.isASCII && character.isNumber
    }

    private static func isDigitLike(_ character: Character) -> Bool {
        (character.isASCII && character.isNumber) || digitOfLetter[character] != nil
    }

    /// Whether a character next to a run of digits leaves the run a number of its own.
    private static func standsApart(_ character: Character) -> Bool {
        !(character.isLetter || character.isNumber || character == "/" || dashes.contains(character))
    }

    /// A run as digits, its misread letters put right: nil when it is too short or too long, when it starts with a
    /// zero, which no Org Play number does, or when fewer than half of it were digits to begin with, since such a
    /// run is more likely a word ("SOLO") than a number. A letter or a bar is read as a digit only inside a run: at
    /// either end it is as likely the edge of the form's box, so such a run is no number either.
    private static func digits(of run: [Character], length: ClosedRange<Int>) -> String? {
        guard length.contains(run.count), let first = run.first, let last = run.last,
              isRealDigit(first), isRealDigit(last) else { return nil }
        let digitCount = run.count { $0.isNumber }
        let digits = String(run.map { digitOfLetter[$0] ?? $0 })
        guard digitCount * 2 >= run.count, !digits.hasPrefix("0") else { return nil }
        return digits
    }
}
