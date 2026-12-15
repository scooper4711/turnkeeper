import Foundation
import OrganizedPlay
import Testing
@testable import PaizoReporting
@testable import TurnkeeperKit

@MainActor
@Suite("Reporting a session: the Paizo sign-in")
struct PaizoSignInTests {
    private let account = ReporterFixture.account

    private func submission(players: Int = 3) -> ReportSubmission { ReporterFixture.submission(players: players) }

    private func reporter(_ page: ScriptedPage, keeping kept: Credentials? = nil)
        -> (reporter: PaizoReporter, store: InMemoryCredentialStore) {
        ReporterFixture.reporter(page, keeping: kept)
    }

    private func stop(_ outcome: ReportOutcome) -> ReportStop? { ReporterFixture.stop(outcome) }

    @Test("Without a kept password, the report asks for one before anything is typed")
    func needsCredentials() async {
        let page = ScriptedPage.cooperative()
        page.answers["page"] = [ScriptedPage.signInForm]
        #expect(await reporter(page).reporter.report(submission()) == .needsCredentials(message: ""))
        #expect(page.count(of: "signIn") == 0)
    }

    @Test("A new password paizo.com accepts is kept, and the report goes on")
    func signsIn() async throws {
        let page = ScriptedPage.cooperative()
        // The sign-in form, still there while paizo.com answers, then gone.
        page.answers["page"] = [ScriptedPage.signInForm, ScriptedPage.signInForm, ScriptedPage.signedIn]
        page.answers["signIn"] = [#"{"pressed":true}"#]
        page.answers["signInMessage"] = [#"{"message":""}"#]
        let (reporter, store) = reporter(page)
        #expect(await reporter.report(submission(), signingInWith: account) == .reported(ScriptedPage.knownReceipt))
        #expect(store.load() == account)
        let typed = try #require(page.inputs["signIn"]?.first)
        #expect(typed.contains("gm@example.com") && typed.contains("correct horse"))
        #expect(page.loaded.prefix(2).allSatisfy { $0 == PaizoReporter.coordinatorPage })
    }

    @Test("A kept password paizo.com refuses in words is forgotten; a new one that is refused was never kept")
    func refused() async {
        let page = ScriptedPage.cooperative()
        page.answers["page"] = [ScriptedPage.signInForm]
        page.answers["signIn"] = [#"{"pressed":true}"#]
        page.answers["signInMessage"] = [#"{"message":""}"#, #"{"message":"That password is not right."}"#]
        let (reporter, store) = reporter(page, keeping: account)
        #expect(await reporter.report(submission()) == .needsCredentials(message: "That password is not right."))
        #expect(store.load() == nil && reporter.keychainProblem == nil)
        // A new one that is refused without a word gets words of its own.
        page.answers["signInMessage"] = [#"{"message":""}"#]
        let again = await reporter.report(submission(), signingInWith: account)
        #expect(again == .needsCredentials(message: "paizo.com didn't accept the email and password."))
        #expect(store.load() == nil)
    }

    @Test("A notice the sign-in page shows before the attempt isn't taken for a refusal")
    func standingNotice() async {
        let page = ScriptedPage.cooperative()
        page.answers["page"] = [ScriptedPage.signInForm]
        page.answers["signIn"] = [#"{"pressed":true}"#]
        page.answers["signInMessage"] = [#"{"message":"Scheduled maintenance tonight."}"#]
        let (reporter, kept) = reporter(page, keeping: account)
        let outcome = await reporter.report(submission())
        #expect(stop(outcome)?.messages.first?.contains("didn't say why") == true)
        #expect(kept.load() == account, "the notice was there before the password was typed")
        // A different message afterward is paizo.com's answer.
        page.answers["signInMessage"] = [#"{"message":"Scheduled maintenance tonight."}"#,
                                         #"{"message":"That password is not right."}"#]
        #expect(await reporter.report(submission()) == .needsCredentials(message: "That password is not right."))
        #expect(kept.load() == nil)
    }

    @Test("A kept password isn't forgotten when paizo.com is slow, silent, or answers with a CAPTCHA")
    func keepsThePassword() async {
        let silent = ScriptedPage.cooperative()
        silent.answers["page"] = [ScriptedPage.signInForm]
        silent.answers["signIn"] = [#"{"pressed":true}"#]
        silent.answers["signInMessage"] = [#"{"message":""}"#]
        let (first, kept) = reporter(silent, keeping: account)
        let outcome = await first.report(submission())
        #expect(stop(outcome)?.messages.first?.contains("didn't say why") == true)
        #expect(kept.load() == account)
        // The form came back with a CAPTCHA on it.
        let guarded = ScriptedPage.cooperative()
        let withCaptcha = #"{"kind":"signIn","captcha":true,"title":"Sign In"}"#
        // As the page opens, while paizo.com answers, and when it is loaded again.
        guarded.answers["page"] = [ScriptedPage.signInForm, ScriptedPage.signInForm, withCaptcha]
        guarded.answers["signIn"] = [#"{"pressed":true}"#]
        guarded.answers["signInMessage"] = [#"{"message":""}"#, #"{"message":"Prove you are human."}"#]
        let (second, alsoKept) = reporter(guarded, keeping: account)
        #expect(stop(await second.report(submission()))?.messages.first?.contains("CAPTCHA") == true)
        #expect(alsoKept.load() == account)
    }

    @Test("A Keychain that won't keep or forget the account is told, and the report goes on")
    func keychainProblems() async {
        struct Refusal: LocalizedError {
            let errorDescription: String?
        }
        struct Locked: CredentialStore {
            let kept: Credentials?
            func load() -> Credentials? { kept }
            func save(_ credentials: Credentials) throws { throw Refusal(errorDescription: "Saving failed") }
            func delete() throws { throw Refusal(errorDescription: "Removing failed") }
        }
        let page = ScriptedPage.cooperative()
        page.answers["page"] = [ScriptedPage.signInForm, ScriptedPage.signInForm, ScriptedPage.signedIn]
        page.answers["signIn"] = [#"{"pressed":true}"#]
        page.answers["signInMessage"] = [#"{"message":""}"#]
        let saving = PaizoReporter(page: page, credentials: Locked(kept: nil), patience: .none, calls: .immediate())
        #expect(await saving.report(submission(), signingInWith: account) == .reported(ScriptedPage.knownReceipt))
        #expect(saving.keychainProblem?.contains("Saving") == true)
        let refusing = ScriptedPage.cooperative()
        refusing.answers["page"] = [ScriptedPage.signInForm]
        refusing.answers["signIn"] = [#"{"pressed":true}"#]
        refusing.answers["signInMessage"] = [#"{"message":""}"#, #"{"message":"That password is not right."}"#]
        let deleting = PaizoReporter(page: refusing, credentials: Locked(kept: account), patience: .none,
                                     calls: .immediate())
        #expect(await deleting.report(submission()) == .needsCredentials(message: "That password is not right."))
        #expect(deleting.keychainProblem?.contains("Removing") == true)
    }

    @Test("The password is typed only on paizo.com's own https page, and never past a CAPTCHA")
    func guardsThePassword() async throws {
        for address in ["https://paizo.com.example.net/signIn", "http://paizo.com/signIn", "https://example.com/"] {
            let page = ScriptedPage.cooperative()
            page.answers["page"] = [ScriptedPage.signInForm]
            page.redirect = URL(string: address)
            let outcome = await reporter(page, keeping: account).reporter.report(submission())
            #expect(stop(outcome)?.messages.first?.contains("doesn't know") == true, "\(address)")
            #expect(page.count(of: "signIn") == 0, "\(address)")
        }
        let page = ScriptedPage.cooperative()
        page.answers["page"] = [#"{"kind":"signIn","captcha":true,"title":"Sign In"}"#]
        let outcome = await reporter(page, keeping: account).reporter.report(submission())
        #expect(stop(outcome)?.messages.first?.contains("CAPTCHA") == true)
        #expect(page.count(of: "signIn") == 0)
        #expect(PaizoReporter.isPaizo(URL(string: "https://secure.paizo.com/x")))
        #expect(!PaizoReporter.isPaizo(nil))
    }

    @Test("A sign-in page without the form the app knows stops the report")
    func signInChanged() async {
        let page = ScriptedPage.cooperative()
        page.answers["page"] = [ScriptedPage.signInForm]
        page.answers["signIn"] = [#"{"pressed":false}"#]
        let outcome = await reporter(page, keeping: account).reporter.report(submission())
        #expect(stop(outcome)?.messages.first?.contains("has changed") == true)
    }
}
