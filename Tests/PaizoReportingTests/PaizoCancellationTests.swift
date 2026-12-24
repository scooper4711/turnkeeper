import Foundation
import OrganizedPlay
import Testing
@testable import PaizoReporting
@testable import TurnkeeperKit

/// Every caller of the app's queue for paizo.com, canceled: a call that never went out is no error for the GM, and
/// never a report that failed or may have been saved.
@MainActor
@Suite("A canceled call to paizo.com is no error (R13.15.5)")
struct PaizoCancellationTests {
    private let waits = RecordedWaits()
    private let account = ReporterFixture.account

    /// Runs `work` in a task that is canceled while `function` runs on the page.
    private func canceling<Value: Sendable>(
        during function: String, on page: ScriptedPage, _ work: @escaping @MainActor () async -> Value
    ) async -> Value {
        var task: Task<Value, Never>?
        page.onRun = { if $0 == function { task?.cancel() } }
        let running = Task { await work() }
        task = running
        return await running.value
    }

    private func report(on page: ScriptedPage, canceledDuring function: String,
                        keeping kept: Credentials? = nil) async -> ReportOutcome {
        let reporter = PaizoReporter(page: page, password: .inMemory(keeping: kept), patience: .none,
                                     calls: waits.calls())
        return await canceling(during: function, on: page) { await reporter.report(ReporterFixture.submission()) }
    }

    @Test("A report canceled at any step before Save ends as canceled and saves nothing",
          arguments: ["page", "findEvent", "chooseSessionType", "matchScenario", "chooseScenario", "fillHeader",
                      "fillPlayer"])
    func reportBeforeSaving(step: String) async {
        let page = ScriptedPage.cooperative()
        #expect(await report(on: page, canceledDuring: step) == .canceled)
        #expect(page.count(of: "save") == 0 && waits.backoffs.isEmpty)
    }

    @Test("A report canceled during its sign-in ends as canceled, and types no second password")
    func reportSigningIn() async {
        let page = LookupSite.askingToSignIn(accepts: true)
        #expect(await report(on: page, canceledDuring: "signIn", keeping: account) == .canceled)
        #expect(page.count(of: "signIn") == 1)
    }

    @Test("A report canceled while Save waits its turn was never sent, so it isn't said to be saved perhaps")
    func reportWaitingToSave() async {
        let page = ScriptedPage.cooperative()
        // The clock stands still, so a busy Mac can't use up that pause and let Save go out.
        let queue = PaizoQueue(now: { [start = ContinuousClock.now] in start }, sleep: { _ in
            // The pause before Save is the last one: every row is filled in by then.
            guard await page.count(of: "fillPlayer") == 3 else { return }
            withUnsafeCurrentTask { $0?.cancel() }
        })
        let calls = PaizoCalls(queue: queue, retry: .none)
        let run = ReportRun(page: page, password: .inMemory(), patience: .none, calls: calls)
        await Task { await run.submit(ReportRunTests().draft) }.value
        #expect(run.phase == .editing && !run.needsAttention && run.record == nil)
        #expect(page.count(of: "fillPlayer") == 3 && page.count(of: "save") == 0)
    }

    @Test("Once Save is pressed the session may exist, canceled or not, and the GM is told so")
    func reportAfterSave() async {
        let page = ScriptedPage.cooperative()
        page.failing["save"] = CancellationError()
        let stop = ReporterFixture.stop(await report(on: page, canceledDuring: "save"))
        #expect(stop?.mayBeSaved == true)
        #expect(stop?.messages.last == "The report was canceled before paizo.com's answer came.")
        #expect(page.count(of: "save") == 1)
    }

    @Test("A canceled lookup leaves no note, and the numbers can be asked for again")
    func lookup() async throws {
        let page = LookupSite.signedIn()
        let lookup = PaizoCharacterLookup(password: .inMemory(keeping: account), calls: waits.calls(),
                                          patience: .none) { page }
        let numbers = try LookupSite.numbers()
        let outcome = await canceling(during: "page", on: page) { await lookup.lookUp(numbers) { _ in } }
        #expect(outcome == .canceled && CharacterLookupState(outcome) == nil)
        #expect(page.count(of: "characterInfo") == 0)
        page.onRun = { _ in }
        #expect(await lookup.lookUp(numbers) { _ in } == LookupSite.found)
    }

    @Test("Accounts' check, canceled in its form, throws only the cancellation and keeps nothing")
    func accountCheck() async {
        let page = LookupSite.askingToSignIn(accepts: true)
        let password = PaizoPassword.inMemory()
        let provider = PaizoOrganizedPlayAccount(password: password, patience: .none, calls: waits.calls()) { page }
        let isCancellation = await canceling(during: "signIn", on: page) {
            do {
                try await provider.signIn(self.account)
                return false
            } catch {
                return error is CancellationError
            }
        }
        #expect(isCancellation && password.email == nil && page.count(of: "signIn") == 1)
    }
}
