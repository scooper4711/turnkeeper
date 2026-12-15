import TurnkeeperKit

// What goes into and comes out of `PaizoScript`'s functions, as JSON. The names are the script's.

struct PageState: Decodable {
    enum Kind: String, Decodable {
        case signIn, form, other
    }

    var kind: Kind
    var captcha: Bool
    var title: String
}

struct SignInInput: Encodable {
    var email: String
    var password: String
}

struct SignInPressed: Decodable {
    var pressed: Bool
}

struct SignInMessage: Decodable {
    var message: String
}

struct EventInput: Encodable {
    var eventID: String
}

struct EventLink: Decodable {
    var found: Bool
    var href: String
}

struct FormState: Decodable {
    var hasForm: Bool
    var heading: String
    var sessionType: String
    var sessionTypes: [String]
    var scenario: String
    var rows: Int
    var canAddRow: Bool
    var canSave: Bool
}

struct ValueInput: Encodable {
    var value: String
}

struct NeedleInput: Encodable {
    var needle: String
}

struct ScenarioMatch: Decodable {
    var matches: Int
    var value: String
}

/// The answer of a function that only acts.
struct Done: Decodable {}

struct HeaderInput: Encodable {
    var date: String
    var flags: [Bool]
    var gmNumber: String
    var gmCharacterNumber: String
    var gmReputation: String

    init(_ submission: ReportSubmission) {
        date = submission.date
        flags = submission.flags
        gmNumber = submission.gmNumber
        gmCharacterNumber = submission.gmCharacterNumber
        gmReputation = submission.gmReputation
    }
}

struct HeaderFilled: Decodable {
    var filled: Bool
    /// What the form had no place for, or didn't keep, when not filled: "the date".
    var problem: String
    /// The GM's name as paizo.com filled it in; absent when not filled, empty when it doesn't know the GM.
    var gmName: String?
}

struct PlayerInput: Encodable {
    var index: Int
    var number: String
    var characterNumber: String
    var reputation: String
    var usesReplay: Bool
    var died: Bool

    init(index: Int, player: ReportSubmission.Player) {
        self.index = index
        number = player.number
        characterNumber = player.characterNumber
        reputation = player.reputation
        usesReplay = player.usesReplay
        died = player.died
    }
}

struct PlayerFilled: Decodable {
    var filled: Bool
    /// What the row had no place for, or didn't keep, when not filled: "Died".
    var problem: String
    /// The character's name as paizo.com filled it in; empty when it doesn't know the character.
    var name: String
}

struct NameSet: Decodable {
    var set: Bool
}

struct NameInput: Encodable {
    var index: Int
    var name: String
}

struct LookupInput: Encodable {
    /// The form-encoded numbers (`CharacterNumbers.formBody`).
    var body: String
    /// How long paizo.com gets to answer, in milliseconds.
    var timeout: Int
}

struct LookupReply: Decodable {
    /// Why there is no answer: "network", "timeout", or "page" when the page isn't paizo.com's; empty with one.
    var failure: String
    var status: Int
    /// paizo.com's answer as it came: JSON, or the sign-in page when the sign-in has run out.
    var text: String
}

struct RowsInput: Encodable {
    var rows: Int
}

struct SaveResult: Decodable {
    var hasForm: Bool
    var heading: String
    var messages: [String]
}
