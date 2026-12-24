import Foundation
import OrganizedPlay
import Testing
@testable import PaizoReporting
@testable import TurnkeeperKit

@MainActor
@Suite("What a report or a lookup sends paizo.com is counted in total (R13.15)")
struct PaizoCallLimitTests {
    private let waits = RecordedWaits()
    private let account = ReporterFixture.account
    private let nonsense = LookupSite.reply("<html><title>Be right back</title></html>")

    private func reporter(_ page: ScriptedPage, keeping kept: Credentials? = nil,
                          calls: PaizoCalls? = nil) -> PaizoReporter {
        PaizoReporter(page: page, password: .inMemory(keeping: kept), patience: .none, calls: calls ?? waits.calls())
    }

    /// A page that asks to sign in as often as it is opened, and takes the account each time.
    private func alwaysAskingAndAccepting() -> ScriptedPage {
        let page = LookupSite.askingToSignIn(accepts: true)
        page.answers["page"] = (0..<20).flatMap { _ in
            [ScriptedPage.signInForm, ScriptedPage.signedIn, ScriptedPage.signedIn]
        }
        return page
    }

    private func lookup(on page: ScriptedPage) -> PaizoCharacterLookup {
        PaizoCharacterLookup(password: .inMemory(keeping: account), calls: waits.calls(), patience: .none) { page }
    }

    @Test("Nonsense right after a sign-in isn't met with another one, and the next lookups leave it to the GM")
    func nonsenseAfterSigningIn() async throws {
        let page = alwaysAskingAndAccepting()
        page.answers["characterInfo"] = [nonsense]
        let lookup = lookup(on: page)
        #expect(await lookup.lookUp(try LookupSite.numbers()) { _ in } == .notLookedUp(.siteTrouble))
        #expect(page.count(of: "characterInfo") == 1 && page.count(of: "signIn") == 1)
        for number in ["2004", "2005", "2006"] {
            #expect(await lookup.lookUp(try LookupSite.numbers(number)) { _ in } == .notLookedUp(.notSignedIn))
        }
        #expect(page.count(of: "characterInfo") == 1 && page.count(of: "signIn") == 1)
    }

    @Test("Nonsense in a later lookup is met with one new sign-in, unannounced; when it stays, the lookup ends")
    func nonsenseLater() async throws {
        let page = alwaysAskingAndAccepting()
        page.answers["characterInfo"] = [LookupSite.reply(LookupSite.hit), nonsense]
        let lookup = lookup(on: page)
        var told: [CharacterLookupProblem] = []
        #expect(await lookup.lookUp(try LookupSite.numbers()) { told.append($0) } == LookupSite.found)
        #expect(await lookup.lookUp(try LookupSite.numbers("2004")) { told.append($0) } == .notLookedUp(.siteTrouble))
        #expect(page.count(of: "characterInfo") == 3 && page.count(of: "signIn") == 2)
        #expect(told.isEmpty && waits.backoffs == [.seconds(1)])
    }

    @Test("Asking again after a new sign-in counts among the five retries")
    func newSignInIsARetry() async throws {
        let page = LookupSite.signedIn()
        page.answers["characterInfo"] = [nonsense, LookupSite.offline]
        #expect(await lookup(on: page).lookUp(try LookupSite.numbers()) { _ in } == .notLookedUp(.offline))
        #expect(page.count(of: "characterInfo") == 6)
    }

    @Test("A password the GM just typed goes out once, also when its answer is lost")
    func typedPasswordGoesOutOnce() async {
        let page = ScriptedPage.cooperative()
        page.answers["page"] = [ScriptedPage.signInForm]
        page.answers["signIn"] = [#"{"pressed":true}"#]
        page.answers["signInMessage"] = [#"{"message":""}"#]
        page.stumbleOnEvery = 2
        let outcome = await reporter(page).report(ReporterFixture.submission(), signingInWith: account)
        #expect(outcome == .stopped(.unexpectedPage(PaizoReporter.typedPasswordUnanswered)))
        #expect(page.count(of: "signIn") == 1)
    }

    @Test("A typed password whose answer was lost is kept when paizo.com turns out to have taken it")
    func typedPasswordAcceptedAfterAll() async {
        let page = ScriptedPage.cooperative()
        page.answers["page"] = [ScriptedPage.signInForm, ScriptedPage.signedIn]
        page.answers["signIn"] = [#"{"pressed":true}"#]
        page.answers["signInMessage"] = [#"{"message":""}"#]
        page.stumbleOnEvery = 2
        let store = InMemoryCredentialStore()
        let reporter = PaizoReporter(page: page, password: .inMemory(in: store), patience: .none, calls: waits.calls())
        _ = await reporter.report(ReporterFixture.submission(), signingInWith: account)
        #expect(page.count(of: "signIn") == 1)
        #expect(store.load() == account)
    }

    /// A page that takes the typed password, and asks for a sign-in again where the reporting form should be.
    private func signInRunningOut() -> ScriptedPage {
        let page = ScriptedPage.cooperative()
        // One for each look the reporter takes before it gives the form up.
        page.answers["formState"] = [ScriptedPage.noForm, ScriptedPage.noForm] + (page.answers["formState"] ?? [])
        page.answers["page"] = [ScriptedPage.signInForm, ScriptedPage.signedIn, ScriptedPage.signedIn,
                                ScriptedPage.signInForm, ScriptedPage.signInForm, ScriptedPage.signedIn]
        page.answers["signIn"] = [#"{"pressed":true}"#]
        page.answers["signInMessage"] = [#"{"message":""}"#]
        return page
    }

    @Test("When the sign-in runs out after a typed password was taken, the kept one signs the report in again")
    func typedThenKept() async {
        let page = signInRunningOut()
        let outcome = await reporter(page).report(ReporterFixture.submission(), signingInWith: account)
        #expect(outcome == .reported(ScriptedPage.knownReceipt))
        #expect(page.count(of: "signIn") == PaizoReporter.passwordLimit)
    }

    @Test("When the Keychain couldn't keep it, the GM is asked instead: neither it nor an older one is sent")
    func typedAndNotKept() async {
        struct Locked: CredentialStore {
            func load() -> Credentials? { Credentials(email: "old@example.com", password: "battery staple") }
            func save(_ credentials: Credentials) throws {
                throw ReportPageError(operation: "Saving the Paizo account", reason: "the Keychain is locked")
            }
            func delete() throws { /* Nothing to forget. */ }
        }
        let page = signInRunningOut()
        let reporter = PaizoReporter(page: page, password: .inMemory(in: Locked()), patience: .none,
                                     calls: waits.calls())
        let outcome = await reporter.report(ReporterFixture.submission(), signingInWith: account)
        #expect(outcome == .needsCredentials(message: PaizoReporter.signInRanOut))
        #expect(page.count(of: "signIn") == 1)
    }

    @Test("A report whose sign-in runs out goes on with the retries it has left")
    func oneCountPerReport() async {
        let page = ScriptedPage.cooperative()
        // The form is gone once New Session opens, and the page asks to sign in: the report starts again.
        page.answers["formState"] = [ScriptedPage.noForm]
        page.answers["page"] = [ScriptedPage.signedIn, ScriptedPage.signInForm, ScriptedPage.signedIn]
        page.stumbles = [URLError(.timedOut), URLError(.timedOut), URLError(.timedOut)]
        page.onRun = { function in
            // From the second start on, paizo.com can't be reached.
            if function == "formState" { page.loadError = URLError(.timedOut) }
        }
        #expect(ReporterFixture.stop(await reporter(page).report(ReporterFixture.submission())) != nil)
        #expect(waits.backoffs.count == 5)
    }

    @Test("Another call to paizo.com waits until the sign-in is answered")
    func signInHoldsTheQueue() async throws {
        let page = LookupSite.askingToSignIn(accepts: true)
        let events = try await eventsDuringSignIn(on: page)
        #expect(events.first == "read")
        #expect(events.contains("other call"))
    }

    @Test("A sign-in that is never answered lets the next call in when the patience runs out")
    func patienceEndsTheHold() async throws {
        let page = LookupSite.askingToSignIn(accepts: false)
        let events = try await eventsDuringSignIn(on: page)
        #expect(events.prefix(3) == ["read", "read", "other call"])
    }

    @Test("A canceled sign-in lets the next call in at once")
    func cancelingEndsTheHold() async throws {
        let page = LookupSite.askingToSignIn(accepts: false)
        let calls = waits.calls()
        let reporter = reporter(page, calls: calls)
        var signIn: Task<Void, any Error>?
        var reads = 0
        page.onRun = { function in
            guard function == "page", page.count(of: "signIn") == 1 else { return }
            reads += 1
            signIn?.cancel()
        }
        signIn = Task { try await reporter.checkSignIn(self.account) }
        await #expect(throws: CancellationError.self) { try await signIn?.value }
        #expect(reads == 1 && page.loadsAsked == 1)
        #expect(try await calls.queue.run { true })
    }

    @Test("The app's retries: five, after 1 to 5 seconds, and a task canceled during a wait stops there")
    func theAppsRetries() async {
        let rule = PaizoCalls.shared.retry
        #expect(rule.retries == 5 && (1...5).map(rule.wait(before:)) == [1, 2, 3, 4, 5].map(Duration.seconds))
        let canceling = PaizoRetries(retries: 5, step: .seconds(1)) { _ in withUnsafeCurrentTask { $0?.cancel() } }
        var runs = 0
        let task = Task { @MainActor in
            try await canceling.run(retrying: PaizoFailure.isTransient, onRetry: { _, _, _ in }, {
                runs += 1
                throw URLError(.timedOut)
            })
        }
        await #expect(throws: CancellationError.self) { try await task.value }
        #expect(runs == 1)
    }

    /// Signs in while another call waits its turn, asked for as Sign In is pressed. Returns, from the press on, each
    /// look at the page for an answer ("read") and the other call, in order.
    private func eventsDuringSignIn(on page: ScriptedPage) async throws -> [String] {
        let calls = waits.calls()
        var events: [String] = []
        var other: Task<Void, any Error>?
        page.onRun = { function in
            if function == "signIn" {
                other = Task { try await calls.queue.run { events.append("other call") } }
            } else if function == "page", other != nil {
                // Room for the other call to run, if the queue lets it.
                for _ in 0..<50 { await Task.yield() }
                events.append("read")
            }
        }
        try? await reporter(page, calls: calls).checkSignIn(account)
        try await other?.value
        return events
    }
}
