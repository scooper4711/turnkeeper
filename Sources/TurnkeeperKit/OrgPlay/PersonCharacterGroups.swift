import Bestiary
import Foundation

/// Where a character is listed on its person's page (R14.13.6): under its game, which its number tells (R14.3.2).
public enum CharacterGroupKind: Sendable, Hashable, CaseIterable {
    case pathfinder, starfinder, noNumber

    init(game: Game?) {
        switch game {
        case .pathfinder: self = .pathfinder
        case .starfinder: self = .starfinder
        case nil: self = .noNumber
        }
    }

    /// The game of the group's characters; nil where it isn't known.
    public var game: Game? {
        switch self {
        case .pathfinder: .pathfinder
        case .starfinder: .starfinder
        case .noNumber: nil
        }
    }

    public var title: String {
        switch self {
        case .pathfinder: "Pathfinder"
        case .starfinder: "Starfinder"
        case .noNumber: "No number yet (either game)"
        }
    }

    /// Whether the group's characters have a faction to show and ask for: all but Starfinder's (R14.3.3).
    public var takesFaction: Bool { self != .starfinder }
}

/// The characters of one game on a person's page, in the person's order.
public struct CharacterGroup: Sendable, Hashable, Identifiable {
    public var kind: CharacterGroupKind
    public var characters: [CharacterDraft]

    public var id: CharacterGroupKind { kind }
}

public extension PersonDraft {
    /// The person's own characters for their page: Pathfinder's, Starfinder's, then those without a known game,
    /// each group in the person's order; a group without characters is left out. A character is grouped by the
    /// number it had when the page last read it, so it stays put while its number is typed and moves when the
    /// field is left. One added here has no number yet.
    var characterGroups: [CharacterGroup] {
        CharacterGroupKind.allCases.compactMap { kind in
            let characters = details.characters.filter { self.kind(of: $0.id) == kind }
            return characters.isEmpty ? nil : CharacterGroup(kind: kind, characters: characters)
        }
    }

    /// The group a character is listed in.
    func kind(of characterID: UUID) -> CharacterGroupKind {
        CharacterGroupKind(game: OrgPlayCharacter.game(ofNumber: saved[.characterNumber(characterID)] ?? ""))
    }

    /// The character's name as the page last read it, which doesn't change while a new one is typed; empty for a
    /// character added here.
    func savedName(of characterID: UUID) -> String {
        saved[.characterName(characterID)] ?? ""
    }
}

public extension CharacterDraft {
    /// The character in a line, for VoiceOver: "Kyra, number 2003, level 10, Radiant Oath". A number or a faction
    /// it doesn't have is left out, as is the faction of a Starfinder character, which has none.
    func summary(in kind: CharacterGroupKind) -> String {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return [
            name.isEmpty ? "New character" : name,
            characterNumber.isEmpty ? nil : "number \(characterNumber)",
            "level \(level)",
            kind.takesFaction && !faction.isEmpty ? faction : nil
        ].compactMap(\.self).joined(separator: ", ")
    }
}
