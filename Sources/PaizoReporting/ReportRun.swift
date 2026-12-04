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

    public private(set) var phase = Phase.editing
    /// The record of the report paizo.com took, to keep in the library.
    public private(set) var record: SessionReport?
    @ObservationIgnored private let page: any ReportPage
    @ObservationIgnored private let reporter: PaizoReporter
    @ObservationIgnored private var draft: ReportDraft?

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

    /// Sends the report. `fresh` is the account just typed in.
    public func submit(_ draft: ReportDraft, signingInWith fresh: Credentials? = nil) async {
        guard !isWorking else { return }
        self.draft = draft
        phase = .working(ReportStep.signingIn.title)
        take(await reporter.report(draft.submission(), signingInWith: fresh), of: draft)
    }

    /// Sends the report whose characters paizo.com didn't know.
    public func sendAnyway() async {
        guard case .unknownCharacters = phase, let draft else { return }
        phase = .working(ReportStep.saving.title)
        take(await reporter.sendAnyway(), of: draft)
    }

    /// Back to the sheet, after a stop or a warning the GM didn't send past.
    public func edit() {
        if !isWorking { phase = .editing }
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

/// paizo.com for the demo and the UI tests: every step goes through at once, every character is known, and nothing
/// leaves the device.
@MainActor
public final class DemoReportPage: ReportPage {
    public var url: URL? = PaizoReporter.coordinatorPage
    private var isSaved = false

    public init() {}

    public func load(_ url: URL) async throws { self.url = url }

    public func run(_ function: String, input: Data, loads: Bool) async throws -> Data {
        if function == "save" { isSaved = true }
        return Data(answer(to: function).utf8)
    }

    public func takeAlerts() -> [String] { [] }

    private func answer(to function: String) -> String {
        switch function {
        case "page": #"{"kind":"other","captcha":false,"title":"Demo"}"#
        case "findEvent": #"{"found":true,"href":"https://paizo.com/demo"}"#
        case "formState":
            """
            {"hasForm":true,"heading":"Demo New Session","sessionType":"4","sessionTypes":["4","5"],\
            "scenario":"Demo","rows":12,"canAddRow":true,"canSave":true}
            """
        case "matchScenario": #"{"matches":1,"value":"0"}"#
        case "fillHeader": #"{"filled":true}"#
        case "fillPlayer": #"{"filled":true,"name":"Known"}"#
        case "result": #"{"hasForm":true,"heading":"Demo Session # 1","messages":[]}"#
        default: "{}"
        }
    }
}
