import Foundation
import OrganizedPlay
import TurnkeeperKit

/// Reports a session on paizo.com's reporting form: signs in, checks that the account may report the event, opens
/// a new session, chooses the type and the scenario, fills in the GM and the players, and saves. It decides; the
/// page (`ReportPage`) reads and writes. Nothing is saved on paizo.com before the last step, and a report that
/// stops leaves the page as it is, for the GM to look at.
@MainActor
public final class PaizoReporter {
    // swiftlint:disable:next force_unwrapping
    static let coordinatorPage = URL(string:
        "https://paizo.com/cgi-bin/WebObjects/Store.woa/wa/browse?path=organizedPlay/myAccount/coord")!

    private let page: any ReportPage
    private let credentials: any CredentialStore
    private let patience: Patience
    /// Told each step as it starts.
    public var onStep: (ReportStep) -> Void = { _ in }
    /// The report whose form is filled in and waits for `sendAnyway()`.
    private var waiting: Waiting?

    private struct Waiting {
        let submission: ReportSubmission
        let unknown: [Int]
    }

    public init(page: any ReportPage, credentials: any CredentialStore, patience: Patience = .standard) {
        self.page = page
        self.credentials = credentials
        self.patience = patience
    }

    /// Fills in and saves the report. `fresh` is the account just typed in, kept only if paizo.com accepts it;
    /// without it, the kept one is used.
    public func report(_ submission: ReportSubmission, signingInWith fresh: Credentials? = nil) async -> ReportOutcome {
        waiting = nil
        return await outcome {
            do {
                return try await self.fillIn(submission, fresh: fresh)
            } catch is SignedOut {
                // The sign-in ran out partway, and the form's state with it: once more from the start.
                return try await self.fillIn(submission, fresh: fresh)
            }
        }
    }

    /// Saves the report whose characters paizo.com didn't know, with Turnkeeper's names for them.
    public func sendAnyway() async -> ReportOutcome {
        guard let waiting else { return .stopped(.unexpectedPage("There is no report waiting to be sent.")) }
        self.waiting = nil
        return await outcome {
            for index in waiting.unknown {
                let name = waiting.submission.players[index].name
                let _: Done = try await self.page.call("setName", NameInput(index: index, name: name))
            }
            return try await self.save(waiting.submission, unknown: waiting.unknown)
        }
    }

    // MARK: The steps

    private func fillIn(_ submission: ReportSubmission, fresh: Credentials?) async throws -> ReportOutcome {
        onStep(.signingIn)
        try await signIn(fresh)
        onStep(.findingEvent(submission.eventID))
        try await openNewSession(for: submission.eventID)
        onStep(.choosingScenario)
        try await chooseSessionType(submission.sessionType)
        try await chooseScenario(submission.scenarioNeedle)
        try await addRows(for: submission.players.count)
        onStep(.fillingIn)
        let unknown = try await fillForm(submission)
        guard unknown.isEmpty else {
            waiting = Waiting(submission: submission, unknown: unknown)
            return .unknownCharacters(unknown)
        }
        return try await save(submission, unknown: [])
    }

    private func signIn(_ fresh: Credentials?) async throws {
        try await page.load(Self.coordinatorPage)
        var state: PageState = try await page.call("page", NoInput())
        guard state.kind == .signIn else { return }
        // The password goes to paizo.com's own page and nowhere else, wherever a redirect led.
        guard Self.isPaizo(page.url) else {
            throw Halt(.unexpectedPage("paizo.com sent the sign-in to a page Turnkeeper doesn't know."))
        }
        guard !state.captcha else {
            throw Halt(.unexpectedPage("paizo.com asks for a CAPTCHA to sign in. Open the page and sign in there."))
        }
        guard let account = fresh ?? credentials.load(), account.isComplete else {
            throw Halt(outcome: .needsCredentials(message: ""))
        }
        let input = SignInInput(email: account.email, password: account.password)
        let pressed: SignInPressed = try await page.call("signIn", input)
        guard pressed.pressed else {
            throw Halt(.unexpectedPage("paizo.com's sign-in page has changed. Open the page and sign in there."))
        }
        let said = await signInAnswer()
        try await page.load(Self.coordinatorPage)
        state = try await page.call("page", NoInput())
        guard state.kind != .signIn else {
            // A kept password paizo.com no longer takes is forgotten, so it is asked for again.
            if fresh == nil { try? credentials.delete() }
            let message = said.isEmpty ? "paizo.com didn't accept the email and password." : said
            throw Halt(outcome: .needsCredentials(message: message))
        }
        if let fresh { try? credentials.save(fresh) }
    }

    /// Waits for paizo.com's answer to the sign-in: the form going away, or a message beside it. The page may be
    /// loading while this asks, so a question that fails is asked again.
    private func signInAnswer() async -> String {
        for _ in 0..<patience.signInChecks {
            try? await Task.sleep(for: patience.interval)
            guard let state: PageState = try? await page.call("page", NoInput()) else { continue }
            guard state.kind == .signIn else { return "" }
            if let said: SignInMessage = try? await page.call("signInMessage", NoInput()), !said.message.isEmpty {
                return said.message
            }
        }
        return ""
    }

    private func openNewSession(for eventID: String) async throws {
        let event: EventLink = try await page.call("findEvent", EventInput(eventID: eventID))
        guard event.found, let link = URL(string: event.href), Self.isPaizo(link) else {
            throw Halt(.notAuthorized(eventID: eventID))
        }
        try await page.load(link)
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
        let _: Done = try await page.call("chooseSessionType", ValueInput(value: wanted), loads: true)
        form = try await waitForForm()
        guard form.sessionType == wanted else {
            throw Halt(.unexpectedPage("paizo.com didn't take the session type."))
        }
    }

    private func chooseScenario(_ needle: String) async throws {
        let match: ScenarioMatch = try await page.call("matchScenario", NeedleInput(needle: needle))
        guard match.matches == 1 else { throw Halt(.scenarioNotListed(needle: needle, matches: match.matches)) }
        let _: Done = try await page.call("chooseScenario", ValueInput(value: match.value), loads: true)
        let form = try await waitForForm()
        guard !form.scenario.isEmpty else { throw Halt(.unexpectedPage("paizo.com didn't take the scenario.")) }
    }

    /// The form starts with six rows; Add Extra Character posts back for each one more.
    private func addRows(for players: Int) async throws {
        var form = try await waitForForm()
        while form.rows < players {
            let before = form.rows
            guard form.canAddRow else {
                throw Halt(.unexpectedPage("paizo.com's form has room for \(before) players, not \(players)."))
            }
            let _: Done = try await page.call("addRow", NoInput(), loads: true)
            form = try await waitForForm()
            guard form.rows > before else {
                throw Halt(.unexpectedPage("paizo.com's form didn't add a row for player \(before + 1)."))
            }
        }
    }

    /// Fills in the form and returns the rows whose character paizo.com doesn't know.
    private func fillForm(_ submission: ReportSubmission) async throws -> [Int] {
        _ = page.takeAlerts()
        let header: HeaderFilled = try await page.call("fillHeader", HeaderInput(submission))
        guard header.filled else { throw Halt(.unexpectedPage("paizo.com's form has no place for the GM.")) }
        var unknown: [Int] = []
        for (index, player) in submission.players.enumerated() {
            let row: PlayerFilled = try await page.call("fillPlayer", PlayerInput(index: index, player: player))
            guard row.filled else {
                throw Halt(.unexpectedPage("paizo.com's form has no row for player \(index + 1)."))
            }
            if row.name.isEmpty { unknown.append(index) }
        }
        let alerts = page.takeAlerts()
        guard alerts.isEmpty else { throw Halt(.siteMessages(alerts)) }
        return unknown
    }

    private func save(_ submission: ReportSubmission, unknown: [Int]) async throws -> ReportOutcome {
        onStep(.saving)
        guard try await waitForForm().canSave else {
            throw Halt(.unexpectedPage("paizo.com's form has no Save This Session button."))
        }
        let _: Done = try await page.call("save", NoInput(), loads: true)
        _ = try await waitForForm()
        let result: SaveResult = try await page.call("result", RowsInput(rows: submission.players.count))
        let said = page.takeAlerts() + result.messages
        guard said.isEmpty else { return .stopped(.siteMessages(said)) }
        // A saved session has a number in its heading; a new one still says "New Session".
        guard result.heading.contains("Session #") else {
            return .stopped(.unexpectedPage(
                "paizo.com showed no message, but gave the session no number either. Open the page to see "
                + "whether it was saved."))
        }
        return .reported(unknownPlayers: unknown)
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
        throw Halt(.unexpectedPage("paizo.com showed “\(state.title)” where its reporting form should be."))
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
        } catch let halt as Halt {
            return halt.outcome
        } catch is SignedOut {
            return .stopped(.unexpectedPage("paizo.com keeps asking to sign in. Open the page and sign in there."))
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
private struct Halt: Error {
    let outcome: ReportOutcome

    init(outcome: ReportOutcome) { self.outcome = outcome }
    init(_ stop: ReportStop) { outcome = .stopped(stop) }
}

/// paizo.com asked to sign in where the form should be.
private struct SignedOut: Error {}
