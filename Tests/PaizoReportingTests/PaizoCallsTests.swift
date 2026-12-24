import Foundation
import OrganizedPlay
import Testing
@testable import PaizoReporting
@testable import TurnkeeperKit

/// The waits a test's queue and retries asked for; nothing really waits.
final class RecordedWaits: @unchecked Sendable {
    private let lock = NSLock()
    private var recorded: [Duration] = []

    var all: [Duration] { lock.withLock { recorded } }
    /// The backoffs: whole seconds, where the queue's pauses are fractions of one.
    var backoffs: [Duration] { all.filter { $0 >= .seconds(1) } }
    var pauses: [Duration] { all.filter { $0 < .seconds(1) } }

    func record(_ wait: Duration) {
        lock.withLock { recorded.append(wait) }
    }

    /// The app's pacing and retries, with waits that are only written down. The queue's clock stands still, so a
    /// busy Mac can't use up a pause between two calls.
    @MainActor
    func calls() -> PaizoCalls {
        PaizoCalls(queue: PaizoQueue(now: { [start = ContinuousClock.now] in start }, sleep: { self.record($0) }),
                   retry: PaizoRetries(retries: 5, step: .seconds(1), sleep: { self.record($0) }))
    }
}

@MainActor
@Suite("A report's calls to paizo.com are paced and tried again (R13.15)")
struct PaizoCallsTests {
    private let waits = RecordedWaits()
    private let account = ReporterFixture.account
    private let timeout = ReportPageError(operation: "Opening paizo.com", reason: "paizo.com didn't answer",
                                          isTransient: true)

    private func reporter(_ page: ScriptedPage, keeping kept: Credentials? = nil) -> PaizoReporter {
        PaizoReporter(page: page, password: .inMemory(keeping: kept), patience: .none, calls: waits.calls())
    }

    private func submission() -> ReportSubmission { ReporterFixture.submission() }

    @Test("Every call waits its turn: a pause before each but the first, none for reading the page")
    func paced() async {
        let page = ScriptedPage.cooperative()
        #expect(await reporter(page).report(submission()) == .reported(ScriptedPage.knownReceipt))
        // Two page loads, the type and the scenario posting back, the GM, three players and Save.
        #expect(waits.pauses.count == 8)
        #expect(waits.pauses.allSatisfy { $0 > .zero && $0 <= PaizoQueue.standardPause })
        #expect(waits.backoffs.isEmpty)
    }

    @Test("paizo.com stumbling before New Session opens is tried again, and said in the progress line")
    func triesAgain() async {
        let page = ScriptedPage.cooperative()
        page.stumbles = [URLError(.timedOut), timeout]
        let reporter = reporter(page)
        var steps: [ReportStep] = []
        reporter.onStep = { steps.append($0) }
        #expect(await reporter.report(submission()) == .reported(ScriptedPage.knownReceipt))
        #expect(waits.backoffs == [.seconds(1), .seconds(2)])
        #expect(steps.prefix(5) == [.signingIn, .tryingAgain(1, of: 5), .signingIn, .tryingAgain(2, of: 5),
                                    .signingIn])
        #expect(ReportStep.tryingAgain(2, of: 5).title == "paizo.com didn't answer. Trying again (2 of 5)…")
        #expect(page.count(of: "save") == 1)
    }

    @Test("Once New Session is open nothing is opened again: an error page where the form should be stops the report")
    func unreadablePage() async {
        let page = ScriptedPage.cooperative()
        page.answers["formState"] = [ScriptedPage.noForm]
        let outcome = await reporter(page).report(submission())
        #expect(ReporterFixture.stop(outcome)?.messages.first?.contains("where its reporting form should be") == true)
        #expect(waits.backoffs.isEmpty, "paizo.com keeps a session once it is opened (#339)")
        #expect(page.count(of: "findEvent") == 1 && page.loadsAsked == 2, "the sign-in page and one New Session")
        #expect(page.count(of: "save") == 0)
    }

    @Test("A failure after New Session opened is not tried again, so no second session is started")
    func neverOpensASecondSession() async {
        let page = ScriptedPage.cooperative()
        page.failing["chooseScenario"] = timeout
        let outcome = await reporter(page).report(submission())
        #expect(ReporterFixture.stop(outcome) != nil)
        #expect(waits.backoffs.isEmpty && page.count(of: "findEvent") == 1 && page.loadsAsked == 2)
    }

    @Test("Out of reach for good: the report stops after the last retry and says so")
    func givesUp() async {
        let page = ScriptedPage.cooperative()
        page.loadError = URLError(.notConnectedToInternet)
        let outcome = await reporter(page).report(submission())
        #expect(ReporterFixture.stop(outcome)?.messages.first == "paizo.com couldn't be reached.")
        #expect(page.loadsAsked == 6)
    }

    @Test("What paizo.com said in so many words is never tried again")
    func neverRetriesAnAnswer() async {
        let page = ScriptedPage.cooperative()
        page.answers["findEvent"] = [#"{"found":false,"href":"","events":2}"#]
        #expect(await reporter(page).report(submission()) == .stopped(.notAuthorized(eventID: "7654321")))
        #expect(waits.backoffs.isEmpty && page.count(of: "findEvent") == 1)
    }

    @Test("A rejected password is never tried again")
    func neverRetriesARejectedPassword() async {
        let page = ScriptedPage.cooperative()
        page.answers["page"] = [ScriptedPage.signInForm]
        page.answers["signIn"] = [#"{"pressed":true}"#]
        page.answers["signInMessage"] = [#"{"message":""}"#, #"{"message":"That password is not right."}"#]
        let outcome = await reporter(page).report(submission(), signingInWith: account)
        #expect(outcome == .needsCredentials(message: "That password is not right."))
        #expect(page.count(of: "signIn") == 1 && waits.backoffs.isEmpty)
    }

    @Test("A sign-in whose answer keeps getting lost types the password twice at most")
    func passwordTypedTwiceAtMost() async {
        let page = ScriptedPage.cooperative()
        page.answers["page"] = [ScriptedPage.signInForm]
        page.answers["signIn"] = [#"{"pressed":true}"#]
        page.answers["signInMessage"] = [#"{"message":""}"#]
        // Each sign-in page opens; the look after each press never comes back.
        page.stumbleOnEvery = 2
        let outcome = await reporter(page, keeping: account).report(submission())
        #expect(ReporterFixture.stop(outcome)?.messages.first?.contains("keeps asking to sign in") == true)
        #expect(page.count(of: "signIn") == PaizoReporter.passwordLimit)
    }

    @Test("From Save This Session on nothing is tried again")
    func neverRetriesTheSave() async {
        let page = ScriptedPage.cooperative()
        page.failing["save"] = timeout
        let outcome = await reporter(page).report(submission())
        #expect(ReporterFixture.stop(outcome)?.mayBeSaved == true)
        #expect(page.count(of: "save") == 1 && waits.backoffs.isEmpty)
    }

    @Test("Send Anyway saves, so it is never tried again either")
    func neverRetriesSendAnyway() async {
        let page = ScriptedPage.cooperative()
        page.answers["fillPlayer"] = [ScriptedPage.row(name: "")]
        let reporter = reporter(page)
        #expect(await reporter.report(submission()) == .unknownCharacters([0, 1, 2]))
        page.failing["save"] = URLError(.networkConnectionLost)
        #expect(ReporterFixture.stop(await reporter.sendAnyway())?.mayBeSaved == true)
        #expect(page.count(of: "save") == 1 && waits.backoffs.isEmpty)
    }

    @Test("Accounts' check opens the sign-in page again when paizo.com stumbles, and types the password once")
    func checkSignIn() async throws {
        let page = ScriptedPage.cooperative()
        page.answers["page"] = [ScriptedPage.signInForm, ScriptedPage.signedIn]
        page.answers["signIn"] = [#"{"pressed":true}"#]
        page.answers["signInMessage"] = [#"{"message":""}"#]
        page.stumbles = [URLError(.networkConnectionLost)]
        try await reporter(page).checkSignIn(account)
        #expect(waits.backoffs == [.seconds(1)])
        #expect(page.count(of: "signIn") == 1)
    }

    @Test("Which failures may pass: connections, timeouts and server errors; a page that isn't the form never")
    func transientFailures() {
        let passing: [any Error] = [
            URLError(.timedOut), URLError(.networkConnectionLost), URLError(.notConnectedToInternet),
            URLError(.cannotConnectToHost), URLError(.cannotFindHost), URLError(.dnsLookupFailed),
            URLError(.badServerResponse), timeout
        ]
        #expect(passing.allSatisfy(PaizoFailure.isTransient))
        let staying: [any Error] = [
            URLError(.cancelled), URLError(.serverCertificateUntrusted), SignedOut(), CancellationError(),
            UnreadablePage(message: "paizo.com showed an error page."),
            ReportPageError(operation: "Reading paizo.com's page (page)", reason: "the page gave no answer"),
            Halt(outcome: .needsCredentials(message: "That password is not right.")),
            Halt(.notAuthorized(eventID: "7654321"))
        ]
        #expect(!staying.contains(where: PaizoFailure.isTransient))
        #expect(UnreadablePage(message: "An error page.").localizedDescription == "An error page.")
    }

    @Test("The demo and tests wait for nothing and try nothing again")
    func immediate() async {
        let calls = PaizoCalls.immediate()
        #expect(calls.retry.retries == 0)
        #expect(PaizoCalls.shared.retry.retries == 5)
        let page = ScriptedPage.cooperative()
        page.stumbles = [URLError(.timedOut)]
        let reporter = PaizoReporter(page: page, password: .inMemory(), patience: .none,
                                     calls: calls)
        #expect(ReporterFixture.stop(await reporter.report(submission()))?.messages.first
                == "paizo.com couldn't be reached.")
    }
}
