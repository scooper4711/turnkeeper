import Bestiary
import Foundation

/// The two numbers paizo.com knows a character by, complete enough to look it up (R14.30, #332): an Org Play ID
/// and a character number of four digits.
public struct CharacterNumbers: Hashable, Sendable {
    public let societyID: String
    public let characterNumber: String

    /// Nil while the numbers are being typed: no Org Play ID yet, or a character number short of four digits.
    public init?(societyID: String, characterNumber: String) {
        let societyID = SocietyNumber.digits(societyID, limit: SocietyNumber.organizedPlayIDLength)
        let characterNumber = SocietyNumber.digits(characterNumber, limit: SocietyNumber.characterNumberLength)
        guard !societyID.isEmpty, characterNumber.count == SocietyNumber.characterNumberLength else { return nil }
        self.societyID = societyID
        self.characterNumber = characterNumber
    }

    /// What paizo.com's `getCharacterInfo` is posted, as its reporting form posts it for a player's row: the two
    /// numbers, a row to answer for, and whether the scenario can be replayed (which the answer doesn't depend on).
    public var formBody: String {
        "playerID=\(societyID)&characterID=\(characterNumber)&playerNum=0&canReplay=false"
    }
}

/// A character as paizo.com knows it (R14.30).
public struct PaizoCharacter: Hashable, Sendable {
    /// The name as paizo.com spells it; empty when it gave none.
    public let name: String
    /// paizo.com's abbreviation for the faction, such as "VS"; empty for none.
    public let factionCode: String
    /// paizo.com's word for what the character is for, such as "PFS(2ed)" or "SFS2".
    public let type: String

    public init(name: String, factionCode: String = "", type: String) {
        self.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        self.factionCode = factionCode.trimmingCharacters(in: .whitespacesAndNewlines)
        self.type = type.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// The game of a second-edition Society character; nil for a first-edition one, the card game's, and a type
    /// Turnkeeper doesn't know.
    public var game: Game? {
        switch type {
        case "PFS(2ed)": .pathfinder
        case "SFS2": .starfinder
        default: nil
        }
    }

    /// Whether it is a first-edition character, which no second-edition session can credit.
    public var isFirstEdition: Bool { ["PFS(1ed)", "SFS"].contains(type) }

    /// The faction's name among `SocietyFactions`; empty for a Starfinder character, which has none, and for an
    /// abbreviation Turnkeeper doesn't know.
    public var faction: String {
        game == .starfinder ? "" : SocietyFactions.name(ofAbbreviation: factionCode)
    }
}

/// What paizo.com answered a lookup (R14.30).
public enum CharacterLookupAnswer: Hashable, Sendable {
    /// It knows the character.
    case found(PaizoCharacter)
    /// It knows no such character for the Org Play ID: it answered `{}`.
    case unknown

    /// Reads `getCharacterInfo`'s answer. Throws `CharacterLookupError.notAnAnswer` for anything but a JSON object,
    /// such as the sign-in page paizo.com sends when the sign-in has run out.
    public init(json: Data) throws {
        guard let reply = try? JSONDecoder().decode(Reply.self, from: json) else {
            throw CharacterLookupError.notAnAnswer
        }
        let character = PaizoCharacter(name: reply.characterName ?? "", factionCode: reply.faction ?? "",
                                       type: reply.characterType ?? "")
        self = character.name.isEmpty && character.type.isEmpty ? .unknown : .found(character)
    }

    private struct Reply: Decodable {
        var characterName: String?
        var faction: String?
        var characterType: String?
    }
}

public enum CharacterLookupError: Error, Equatable {
    /// paizo.com answered with something that isn't a lookup's answer.
    case notAnAnswer
}

public extension SocietyFactions {
    /// paizo.com's abbreviations for the factions, as its reporting form lists them ("VS - Vigilant Seal").
    static let abbreviations = [
        "EA": "Envoys' Alliance", "GA": "Grand Archive", "HH": "Horizon Hunters", "RO": "Radiant Oath",
        "VW": "Verdant Wheel", "VS": "Vigilant Seal"
    ]

    /// The faction paizo.com abbreviates so, whatever its case; empty for one that isn't among the six.
    static func name(ofAbbreviation abbreviation: String) -> String {
        abbreviations[abbreviation.trimmingCharacters(in: .whitespaces).uppercased()] ?? ""
    }
}
