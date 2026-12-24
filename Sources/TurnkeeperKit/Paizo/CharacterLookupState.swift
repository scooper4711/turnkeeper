import Bestiary
import Foundation

/// Why a character wasn't looked up (R14.30.4). None of them holds the GM up: the numbers stay as typed.
public enum CharacterLookupProblem: Hashable, Sendable {
    /// No network.
    case offline
    /// paizo.com didn't answer in time.
    case noAnswer
    /// No Paizo account is kept in Accounts, or paizo.com didn't take the kept one.
    case notSignedIn
    /// paizo.com answered with an error, or with something that isn't an answer.
    case siteTrouble

    /// The quiet note beside the numbers.
    public var note: String {
        switch self {
        case .offline: "Not looked up: offline"
        case .noAnswer: "Not looked up: paizo.com didn't answer"
        case .notSignedIn: "Not looked up: sign in to paizo.com in Accounts"
        case .siteTrouble: "Not looked up: paizo.com is having trouble"
        }
    }
}

/// How a lookup ended.
public enum CharacterLookupOutcome: Hashable, Sendable {
    case answered(CharacterLookupAnswer)
    case notLookedUp(CharacterLookupProblem)
    /// Its task was canceled before paizo.com answered: nothing went wrong, and nothing is known.
    case canceled
}

/// Where the lookup of a pair of numbers stands, for the row that shows them (R14.30).
public enum CharacterLookupState: Hashable, Sendable {
    /// Under way.
    case looking
    /// It failed in passing and is tried again in the background; the note shows meanwhile.
    case tryingAgain(CharacterLookupProblem)
    case answered(CharacterLookupAnswer)
    /// It couldn't run, or the retries ran out.
    case notLookedUp(CharacterLookupProblem)

    /// Nil for a canceled lookup, which leaves the numbers as if they were never asked for.
    public init?(_ outcome: CharacterLookupOutcome) {
        switch outcome {
        case .answered(let answer): self = .answered(answer)
        case .notLookedUp(let problem): self = .notLookedUp(problem)
        case .canceled: return nil
        }
    }

    /// Whether to show the spinner.
    public var isLooking: Bool {
        switch self {
        case .looking, .tryingAgain: true
        case .answered, .notLookedUp: false
        }
    }

    /// Whether the numbers are worth asking for again when they are typed again: not while a lookup runs, and not
    /// once paizo.com has answered.
    public var canBeAskedAgain: Bool {
        if case .notLookedUp = self { return true }
        return false
    }

    /// The quiet note: why it wasn't looked up, also while it is tried again.
    public var note: String? {
        switch self {
        case .tryingAgain(let problem), .notLookedUp(let problem): problem.note
        case .looking, .answered: nil
        }
    }

    /// The character paizo.com knows, if it answered with one.
    public var found: PaizoCharacter? {
        if case .answered(.found(let character)) = self { return character }
        return nil
    }

    /// The warning to show, which blocks nothing (R14.30.3): paizo.com doesn't know the character, or knows it as
    /// a first-edition character or one of another game than `game`, the session's or the person's character's.
    /// Without a game to expect, only the first two are checked.
    public func warning(for numbers: CharacterNumbers, expecting game: Game?) -> String? {
        guard case .answered(let answer) = self else { return nil }
        let number = numbers.characterNumber
        switch answer {
        case .unknown:
            return "paizo.com doesn't know character \(number) for this Org Play ID"
        case .found(let character) where character.isFirstEdition:
            return "paizo.com has character \(number) as a first-edition character (\(character.type))"
        case .found(let character):
            guard let game, character.game != game else { return nil }
            return "paizo.com has character \(number) as \(Self.described(character)), not \(Self.society(game))"
        }
    }

    /// "paizo.com: PF Character 12", when paizo.com's name isn't the one typed (R14.30.2). The typed name stays.
    public func otherName(than typed: String) -> String? {
        guard let found, !found.name.isEmpty, !PaizoNames.isBlank(typed),
              !PaizoNames.areSame(found.name, typed) else { return nil }
        return "paizo.com: \(found.name)"
    }

    private static func described(_ character: PaizoCharacter) -> String {
        character.game.map { "a \(society($0)) character" } ?? "“\(character.type)”"
    }

    private static func society(_ game: Game) -> String {
        game == .starfinder ? "Starfinder Society" : "Pathfinder Society"
    }
}

public extension PaizoCharacter {
    /// The name to fill in: paizo.com's where none is typed; nil where one is, which is never written over.
    func nameToFill(over typed: String) -> String? {
        PaizoNames.isBlank(typed) && !name.isEmpty ? name : nil
    }

    /// The faction to fill in: paizo.com's where none is picked and it gave one of the six; nil otherwise.
    func factionToFill(over picked: String) -> String? {
        picked.isEmpty && !faction.isEmpty ? faction : nil
    }
}

public extension CharacterDraft {
    /// Takes a looked-up character's name and faction where the GM has entered none (R14.30.2). Returns whether
    /// anything was filled in.
    @discardableResult
    mutating func fill(from character: PaizoCharacter) -> Bool {
        let filledName = character.nameToFill(over: name)
        let filledFaction = character.factionToFill(over: faction)
        name = filledName ?? name
        faction = filledFaction ?? faction
        return filledName != nil || filledFaction != nil
    }
}

public extension NewPlayer {
    /// Takes a looked-up character's name and faction where the GM has entered none (R14.30.2).
    mutating func fill(from character: PaizoCharacter) {
        characterName = character.nameToFill(over: characterName) ?? characterName
        faction = character.factionToFill(over: faction) ?? faction
    }

    /// The numbers typed so far, once they are complete enough to look up.
    var numbers: CharacterNumbers? {
        CharacterNumbers(societyID: societyID, characterNumber: characterNumber)
    }
}

public extension Seat {
    /// The seat's numbers, once they are complete enough to look up; never a Table Buddy's, which is no one's.
    var numbers: CharacterNumbers? {
        isTableBuddy ? nil : CharacterNumbers(societyID: societyID, characterNumber: characterNumber)
    }
}
