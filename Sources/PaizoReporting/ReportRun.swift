import Foundation
import Observation
import OrganizedPlay
import TurnkeeperKit

/// One report sheet's dealings with paizo.com: where the report stands, for the sheet to show, and the record once
/// paizo.com has taken it. The page it runs on lasts as long as the sheet, so a stopped report can be looked at.
@MainActor
@Observable
public final class ReportRun {
    public enum Phase: Equatable, Sendable {
        /// The GM is filling in the sheet.
        case editing
        /// The report is under way, with what it is doing.
        case working(String)
        /// The Paizo email and password are needed, with what paizo.com said of the last ones.
        case needsSignIn(message: String)
        /// paizo.com doesn't know these characters; the filled-in form waits for the GM's word.
        case unknownCharacters([String])
        /// The report stopped, with what to tell the GM.
        case stopped([String])
        /// paizo.com took the report.
        case reported
    }

    public private(set) var phase = Phase.editing {
        didSet { onPhase(phase) }
    }
    /// Told each phase as it begins. For tests.
    @ObservationIgnored var onPhase: (Phase) -> Void = { _ in }
    /// The record of the report paizo.com took, to keep in the library.
    public private(set) var record: SessionReport?
    @ObservationIgnored private let page: any ReportPage
    @ObservationIgnored private let reporter: PaizoReporter
    @ObservationIgnored private var draft: ReportDraft?
    /// Whether the work under way was started from the sheet that asked for the GM.
    private var startedFromAttention = false

    public init(page: any ReportPage, credentials: any CredentialStore, patience: PaizoReporter.Patience = .standard) {
        self.page = page
        reporter = PaizoReporter(page: page, credentials: credentials, patience: patience)
        reporter.onStep = { [weak self] step in self?.phase = .working(step.title) }
    }

    /// The page as a web view, for Open Browser; nil for a stand-in page, which has nothing to show.
    public var webPage: WebReportPage? { page as? WebReportPage }

    public var isWorking: Bool {
        if case .working = phase { return true }
        return false
    }

    /// Whether the sheet over the report's own is up: for a sign-in, a warning or a stop, and for as long as work
    /// started from it goes on, to its end. It doesn't close and open again between two steps, which an iPad's
    /// sheets don't survive.
    public var needsAttention: Bool {
        switch phase {
        case .needsSignIn, .unknownCharacters, .stopped: true
        case .working, .reported: startedFromAttention
        case .editing: false
        }
    }

    /// Sends the report. `fresh` is the account just typed in.
    public func submit(_ draft: ReportDraft, signingInWith fresh: Credentials? = nil) async {
        guard !isWorking else { return }
        self.draft = draft
        startedFromAttention = needsAttention
        phase = .working(ReportStep.signingIn.title)
        take(await reporter.report(draft.submission(), signingInWith: fresh), of: draft)
    }

    /// Sends the report whose characters paizo.com didn't know.
    public func sendAnyway() async {
        guard case .unknownCharacters = phase, let draft else { return }
        startedFromAttention = true
        phase = .working(ReportStep.saving.title)
        take(await reporter.sendAnyway(), of: draft)
    }

    /// Back to the sheet, after a stop or a warning the GM didn't send past.
    public func edit() {
        guard !isWorking, phase != .reported else { return }
        startedFromAttention = false
        phase = .editing
    }

    private func take(_ outcome: ReportOutcome, of draft: ReportDraft) {
        // Rows of the form are the draft's players, in order.
        func players(_ rows: [Int]) -> [ReportedPlayer] {
            rows.filter(draft.players.indices.contains).map { draft.players[$0] }
        }
        switch outcome {
        case .reported(let unknown):
            record = draft.report(unknownPlayers: Set(players(unknown).map(\.id)))
            phase = .reported
        case .needsCredentials(let message):
            phase = .needsSignIn(message: message)
        case .unknownCharacters(let rows):
            phase = .unknownCharacters(players(rows).map(\.name))
        case .stopped(let stop):
            phase = .stopped(stop.messages)
        }
    }
}

/// paizo.com for the demo and the UI tests: every step goes through at once and nothing leaves the device. It can
/// be made to ask to sign in first, taking any email and password, and not to know the first player's character,
/// so the sheets for both can be seen.
@MainActor
public final class DemoReportPage: ReportPage {
    public var url: URL? = PaizoReporter.coordinatorPage
    private let knowsEveryone: Bool
    private var isSignedIn: Bool

    public init(asksToSignIn: Bool = false, knowsEveryone: Bool = true) {
        self.knowsEveryone = knowsEveryone
        isSignedIn = !asksToSignIn
    }

    public func load(_ url: URL) async throws { self.url = url }

    public func run(_ function: String, input: Data, loads: Bool) async throws -> Data {
        if function == "signIn" { isSignedIn = true }
        return Data(answer(to: function, input: input).utf8)
    }

    public func takeAlerts() -> [String] { [] }

    private func answer(to function: String, input: Data) -> String {
        switch function {
        case "page": #"{"kind":"\#(isSignedIn ? "other" : "signIn")","captcha":false,"title":"Demo"}"#
        case "signIn": #"{"pressed":true}"#
        case "signInMessage": #"{"message":""}"#
        case "findEvent": #"{"found":true,"href":"https://paizo.com/demo"}"#
        case "formState":
            """
            {"hasForm":true,"heading":"Demo New Session","sessionType":"4","sessionTypes":["4","5"],\
            "scenario":"Demo","rows":12,"canAddRow":true,"canSave":true}
            """
        case "matchScenario": #"{"matches":1,"value":"0"}"#
        case "fillHeader": #"{"filled":true}"#
        case "fillPlayer": #"{"filled":true,"name":"\#(isUnknown(input) ? "" : "Known")"}"#
        case "result": #"{"hasForm":true,"heading":"Demo Session # 1","messages":[]}"#
        default: "{}"
        }
    }

    /// Whether a player's row is the first one, when the page doesn't know everyone.
    private func isUnknown(_ player: Data) -> Bool {
        guard !knowsEveryone, let row = try? JSONDecoder().decode(Row.self, from: player) else { return false }
        return row.index == 0
    }

    private struct Row: Decodable {
        var index: Int
    }
}
