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
        /// The report stopped, with what to tell the GM. `mayBeSaved`: it stopped after Save was pressed, so the
        /// session may exist on paizo.com.
        case stopped([String], mayBeSaved: Bool)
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

    public init(page: any ReportPage, password: PaizoPassword, patience: PaizoReporter.Patience = .standard,
                calls: PaizoCalls = .shared) {
        self.page = page
        reporter = PaizoReporter(page: page, password: password, patience: patience, calls: calls)
        reporter.onStep = { [weak self] step in self?.phase = .working(step.title) }
    }

    /// The page as a web view, for Open Browser; nil for a stand-in page, which has nothing to show.
    public var webPage: WebReportPage? { page as? WebReportPage }

    /// What the Keychain said when it couldn't keep the Paizo account.
    public var keychainProblem: String? { reporter.keychainProblem }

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
        case .reported(let receipt):
            var report = draft.report(unknownPlayers: Set(players(receipt.unknownPlayers).map(\.id)))
            report.keepNames(gm: receipt.gmName, players: receipt.playerNames)
            record = report
            phase = .reported
        case .needsCredentials(let message):
            phase = .needsSignIn(message: message)
        case .unknownCharacters(let rows):
            phase = .unknownCharacters(players(rows).map(\.name))
        case .stopped(let stop):
            phase = .stopped(stop.messages, mayBeSaved: stop.mayBeSaved)
        case .canceled:
            startedFromAttention = false
            phase = .editing
        }
    }
}
