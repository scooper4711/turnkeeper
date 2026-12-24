import Foundation

/// What a report is doing, for the progress line.
public enum ReportStep: Sendable, Equatable {
    case signingIn
    case findingEvent(String)
    case choosingScenario
    case fillingIn
    case saving
    /// paizo.com stumbled before anything was saved: the steps so far start again after a wait (R13.15).
    case tryingAgain(Int, of: Int)

    public var title: String {
        switch self {
        case .tryingAgain(let retry, let retries): "paizo.com didn't answer. Trying again (\(retry) of \(retries))…"
        case .signingIn: "Signing in to paizo.com…"
        case .findingEvent(let eventID): "Finding event \(eventID)…"
        case .choosingScenario: "Choosing the scenario…"
        case .fillingIn: "Filling in the players…"
        case .saving: "Saving…"
        }
    }
}

/// How a report ended, or what it needs before it can go on.
public enum ReportOutcome: Sendable, Equatable {
    /// paizo.com took the report.
    case reported(ReportReceipt)
    /// The Paizo email and password are needed: none are kept, or paizo.com refused them, with what it said.
    case needsCredentials(message: String)
    /// paizo.com doesn't know the characters in these rows. The form is filled in and waits: the one warning a
    /// GM may send past (`PaizoReporter.sendAnyway()`).
    case unknownCharacters([Int])
    /// The report stopped. The page stays as it is, so the GM can open it.
    case stopped(ReportStop)
    /// The report's task was canceled before Save was pressed, so nothing was saved and there is nothing to tell.
    case canceled
}

/// What paizo.com's form showed of a report it took: who it didn't know, and what it called the rest.
public struct ReportReceipt: Sendable, Equatable {
    /// The rows sent although paizo.com didn't know the character.
    public var unknownPlayers: [Int]
    /// The GM's name as paizo.com filled it in from the ID; empty when it gave none.
    public var gmName: String
    /// Each row's character name as paizo.com filled it in, in the order sent; empty for one it didn't know.
    public var playerNames: [String]

    public init(unknownPlayers: [Int] = [], gmName: String = "", playerNames: [String] = []) {
        self.unknownPlayers = unknownPlayers
        self.gmName = gmName
        self.playerNames = playerNames
    }
}

/// Why a report stopped.
public enum ReportStop: Sendable, Equatable {
    /// The event isn't among those the Paizo account may report.
    case notAuthorized(eventID: String)
    /// paizo.com's list has no entry for the scenario, or more than one.
    case scenarioNotListed(needle: String, matches: Int)
    /// What paizo.com said: under a player's row after saving, or in an alert.
    case siteMessages([String])
    /// A page Turnkeeper doesn't know what to do with, such as a CAPTCHA.
    case unexpectedPage(String)
    /// paizo.com couldn't be reached.
    case network(String)
    /// Something went wrong after Save This Session was pressed, so the session may exist on paizo.com.
    case afterSave([String])

    /// Whether the session may have been saved on paizo.com, so reporting again could make a second one.
    public var mayBeSaved: Bool {
        if case .afterSave = self { return true }
        return false
    }

    /// What to tell the GM, a line each.
    public var messages: [String] {
        switch self {
        case .notAuthorized(let eventID):
            ["This Paizo account can't report event \(eventID).",
             "The event must be listed on My Organized Play, under Coordinator. An event marked completely "
             + "reported can't be reported anymore."]
        case .scenarioNotListed(let needle, let matches):
            [matches == 0 ? "paizo.com doesn't list a scenario with “\(needle)”."
                          : "paizo.com lists \(matches) scenarios with “\(needle)”.",
             "Open the page and pick the scenario there."]
        case .siteMessages(let messages): messages
        case .unexpectedPage(let what): [what]
        case .network(let what): ["paizo.com couldn't be reached.", what]
        case .afterSave(let what):
            ["paizo.com may have saved this session. Look at the page, or at the event's Sessions on paizo.com, "
             + "before reporting it again."] + what
        }
    }
}
