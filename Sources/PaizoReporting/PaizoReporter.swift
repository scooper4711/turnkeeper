import Foundation
import OrganizedPlay
import TurnkeeperKit

/// Reports a session on paizo.com's reporting form: signs in, checks that the account may report the event, opens
/// a new session, chooses the type and the scenario, fills in the GM and the players, and saves. It decides; the
/// page (`ReportPage`) reads and writes. The report is saved in the last step, but paizo.com keeps the session from
/// the moment its form is started (#339): a report that stops leaves the page as it is, for the GM to finish or delete.
@MainActor
public final class PaizoReporter {
    // swiftlint:disable:next force_unwrapping
    static let coordinatorPage = URL(string:
        "https://paizo.com/cgi-bin/WebObjects/Store.woa/wa/browse?path=organizedPlay/myAccount/coord")!

    /// What a report says when it stops with its form open: paizo.com's Cancel doesn't remove the session either.
    static let sessionKept = "The report wasn't saved, but paizo.com keeps the session it opened. In Open Browser you "
        + "can finish it, or press Delete this Session."

    let page: any ReportPage
    let password: PaizoPassword
    let patience: Patience
    /// The queue every call to paizo.com waits in, and the retries a step gets (R13.15).
    let calls: PaizoCalls
    /// Told each step as it starts.
    public var onStep: (ReportStep) -> Void = { _ in }
    /// The report whose form is filled in and waits for `sendAnyway()`.
    private var waiting: Waiting?
    /// What the Keychain said when it couldn't keep the Paizo account, to tell the GM.
    public internal(set) var keychainProblem: String?
    /// How often this report typed a password into paizo.com's sign-in page (see `passwordLimit`).
    var passwordsTyped = 0
    /// What became of the password the GM typed for this report.
    var typedPassword = TypedPassword.unsent
    /// How many retries this report has used, of the ones it gets in all.
    var retriesUsed = 0
    /// Whether the kept password was typed on this page in the sign-in under way, not on another one.
    var isKeptPasswordTyped = false

    private struct Waiting {
        let submission: ReportSubmission
        let receipt: ReportReceipt
    }

    public init(page: any ReportPage, password: PaizoPassword, patience: Patience = .standard,
                calls: PaizoCalls = .shared) {
        self.page = page
        self.password = password
        self.patience = patience
        self.calls = calls
    }

    /// Fills in and saves the report. `fresh` is the account just typed in, kept only if paizo.com accepts it;
    /// without it, the kept one is used.
    public func report(_ submission: ReportSubmission, signingInWith fresh: Credentials? = nil) async -> ReportOutcome {
        waiting = nil
        passwordsTyped = 0
        typedPassword = .unsent
        retriesUsed = 0
        await password.userAsked()
        return await outcome {
            let receipt: ReportReceipt
            do {
                receipt = try await self.prepare(submission, fresh: fresh)
            } catch is SignedOut {
                // The sign-in ran out before anything was saved, and the form's state with it: once more from the
                // start. After Save is pressed nothing is ever tried again.
                receipt = try await self.prepare(submission, fresh: fresh)
            }
            guard receipt.unknownPlayers.isEmpty else {
                self.waiting = Waiting(submission: submission, receipt: receipt)
                return .unknownCharacters(receipt.unknownPlayers)
            }
            return try await self.save(submission, receipt: receipt)
        }
    }

    /// Saves the report whose characters paizo.com didn't know, with Turnkeeper's names for them.
    public func sendAnyway() async -> ReportOutcome {
        guard let waiting else { return .stopped(.unexpectedPage("There is no report waiting to be sent.")) }
        self.waiting = nil
        return await outcome {
            for index in waiting.receipt.unknownPlayers {
                let name = waiting.submission.players[index].name
                let named: NameSet = try await self.page.call("setName", NameInput(index: index, name: name))
                guard named.set else {
                    throw Halt(.unexpectedPage("paizo.com's form has no name field for player \(index + 1). "
                                               + Self.sessionKept))
                }
            }
            return try await self.save(waiting.submission, receipt: waiting.receipt)
        }
    }

    // MARK: The steps

    /// Everything up to the filled-in form. Returns what the form showed: the rows whose character paizo.com
    /// doesn't know, and its names for the rest. Only the sign-in and finding the event are tried again after a
    /// failure that may pass: paizo.com keeps a session once it is opened (#339), so the rest is done once.
    private func prepare(_ submission: ReportSubmission, fresh: Credentials?) async throws -> ReportReceipt {
        let link = try await retrying { try await self.newSessionLink(for: submission.eventID, fresh: fresh) }
        try await openNewSession(link)
        onStep(.choosingScenario)
        try await chooseSessionType(submission.sessionType)
        try await chooseScenario(submission.scenarioNeedle)
        try await addRows(for: submission.players.count)
        onStep(.fillingIn)
        return try await fillForm(submission)
    }

    /// Signs in and finds the event's New Session link, which opens nothing yet.
    private func newSessionLink(for eventID: String, fresh: Credentials?) async throws -> URL {
        onStep(.signingIn)
        try await signIn(fresh)
        onStep(.findingEvent(eventID))
        let event: EventLink = try await page.call("findEvent", EventInput(eventID: eventID))
        guard event.found, let link = URL(string: event.href), Self.isPaizo(link) else {
            throw Halt(.notAuthorized(eventID: eventID))
        }
        return link
    }

    private func openNewSession(_ link: URL) async throws {
        try await open(link)
        let form = try await waitForForm()
        guard form.heading.contains("New Session") else {
            throw Halt(.unexpectedPage("paizo.com opened “\(form.heading)”, not a new session."))
        }
    }

    private func chooseSessionType(_ wanted: String) async throws {
        var form = try await waitForForm()
        guard form.sessionType != wanted else { return }
        guard form.sessionTypes.contains(wanted) else {
            throw Halt(.unexpectedPage("paizo.com's form doesn't offer this game's session type."))
        }
        let _: Done = try await send("chooseSessionType", ValueInput(value: wanted), loads: true)
        form = try await waitForForm()
        guard form.sessionType == wanted else {
            throw Halt(.unexpectedPage("paizo.com didn't take the session type."))
        }
    }

    private func chooseScenario(_ needle: String) async throws {
        let match: ScenarioMatch = try await page.call("matchScenario", NeedleInput(needle: needle))
        guard match.matches == 1 else { throw Halt(.scenarioNotListed(needle: needle, matches: match.matches)) }
        let _: Done = try await send("chooseScenario", ValueInput(value: match.value), loads: true)
        let form = try await waitForForm()
        guard !form.scenario.isEmpty else {
            throw Halt(.unexpectedPage("paizo.com didn't take the scenario. " + Self.sessionKept))
        }
    }

    /// The form starts with six rows; Add Extra Character posts back for each one more.
    private func addRows(for players: Int) async throws {
        var form = try await waitForForm()
        while form.rows < players {
            let before = form.rows
            guard form.canAddRow else {
                throw Halt(.unexpectedPage(
                    "paizo.com's form has room for \(before) players, not \(players). " + Self.sessionKept))
            }
            let _: Done = try await send("addRow", NoInput(), loads: true)
            form = try await waitForForm()
            guard form.rows > before else {
                throw Halt(.unexpectedPage(
                    "paizo.com's form didn't add a row for player \(before + 1). " + Self.sessionKept))
            }
        }
    }

    /// Fills in the form and returns what it showed: the GM's name and each character's as paizo.com filled them
    /// in, and the rows whose character it doesn't know. A value the form has no place for, or didn't keep, stops
    /// the report here, before it is saved.
    private func fillForm(_ submission: ReportSubmission) async throws -> ReportReceipt {
        _ = page.takeAlerts()
        let header: HeaderFilled = try await send("fillHeader", HeaderInput(submission))
        guard header.filled else {
            throw Halt(.unexpectedPage("paizo.com's form didn't take \(header.problem). " + Self.sessionKept))
        }
        var receipt = ReportReceipt(gmName: header.gmName ?? "")
        for (index, player) in submission.players.enumerated() {
            let row: PlayerFilled = try await send("fillPlayer", PlayerInput(index: index, player: player))
            guard row.filled else {
                throw Halt(.unexpectedPage(
                    "paizo.com's form didn't take \(row.problem) for player \(index + 1). " + Self.sessionKept))
            }
            receipt.playerNames.append(row.name)
            if row.name.isEmpty { receipt.unknownPlayers.append(index) }
        }
        let alerts = page.takeAlerts()
        guard alerts.isEmpty else { throw Halt(.siteMessages(alerts)) }
        return receipt
    }

    /// Presses Save This Session and reads what comes back. From the press on, the session may exist on paizo.com:
    /// nothing is tried again, and whatever isn't a clean save is told as one that may have been saved. A report
    /// canceled while Save waited its turn was never sent, and isn't told as one.
    private func save(_ submission: ReportSubmission, receipt: ReportReceipt) async throws -> ReportOutcome {
        onStep(.saving)
        guard try await waitForForm().canSave else {
            throw Halt(.unexpectedPage("paizo.com's form has no Save This Session button. " + Self.sessionKept))
        }
        var isSavePressed = false
        do {
            let _: Done = try await calls.queue.run {
                isSavePressed = true
                return try await self.page.call("save", NoInput(), loads: true)
            }
            _ = try await waitForForm()
            let result: SaveResult = try await page.call("result", RowsInput(rows: submission.players.count))
            let said = page.takeAlerts() + result.messages
            guard said.isEmpty else { return .stopped(.afterSave(said)) }
            // A saved session has a number in its heading; a new one still says "New Session".
            guard result.heading.contains("Session #") else {
                return .stopped(.afterSave(["paizo.com showed no message, but gave the session no number either."]))
            }
            return .reported(receipt)
        } catch let canceled as CancellationError {
            guard isSavePressed else { throw canceled }
            return .stopped(.afterSave(["The report was canceled before paizo.com's answer came."]))
        } catch is SignedOut {
            return .stopped(.afterSave(["paizo.com asked to sign in again right after the save."]))
        } catch let halt as Halt {
            return .stopped(.afterSave(halt.lines))
        } catch {
            return .stopped(.afterSave([error.localizedDescription]))
        }
    }

    /// The reporting form takes a moment to appear after its page has loaded.
    private func waitForForm() async throws -> FormState {
        for _ in 0..<patience.formChecks {
            let form: FormState = try await page.call("formState", NoInput())
            if form.hasForm { return form }
            try await Task.sleep(for: patience.interval)
        }
        let state: PageState = try await page.call("page", NoInput())
        if state.kind == .signIn { throw SignedOut() }
        throw UnreadablePage(message: "paizo.com showed “\(state.title)” where its reporting form should be.")
    }

    // MARK: Helpers

    /// Whether an address is paizo.com's own, over https.
    static func isPaizo(_ url: URL?) -> Bool {
        guard let url, url.scheme == "https", let host = url.host()?.lowercased() else { return false }
        return host == "paizo.com" || host.hasSuffix(".paizo.com")
    }

    /// Runs the steps and turns what stopped them into an outcome.
    private func outcome(_ steps: @MainActor () async throws -> ReportOutcome) async -> ReportOutcome {
        do {
            return try await steps()
        } catch is CancellationError where Task.isCancelled {
            return .canceled
        } catch let halt as Halt {
            return halt.outcome
        } catch is SignedOut {
            return .stopped(.unexpectedPage(Self.keepsAskingToSignIn))
        } catch let unreadable as UnreadablePage {
            return .stopped(.unexpectedPage(unreadable.message))
        } catch let error as URLError {
            return .stopped(.network(error.localizedDescription))
        } catch {
            return .stopped(.unexpectedPage(error.localizedDescription))
        }
    }

    /// How long to wait for paizo.com. Tests wait for nothing.
    public struct Patience: Sendable {
        var signInChecks: Int
        var formChecks: Int
        var interval: Duration

        /// Up to 15 seconds for a sign-in's answer and 10 for the form to appear.
        public static let standard = Patience(signInChecks: 30, formChecks: 20, interval: .milliseconds(500))
        static let none = Patience(signInChecks: 2, formChecks: 2, interval: .zero)
    }
}

/// A step that ends the report with an outcome.
struct Halt: Error {
    let outcome: ReportOutcome

    /// What the outcome says, as lines.
    var lines: [String] {
        switch outcome {
        case .stopped(let stop): stop.messages
        case .needsCredentials(let message): [message]
        case .reported, .unknownCharacters, .canceled: []
        }
    }

    init(outcome: ReportOutcome) { self.outcome = outcome }
    init(_ stop: ReportStop) { outcome = .stopped(stop) }
}

/// paizo.com asked to sign in where the form should be.
struct SignedOut: Error {}
