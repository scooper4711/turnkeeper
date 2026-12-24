import Foundation
import OrganizedPlay
import TablesideAccounts
import TablesideAccountsTestSupport
import TablesideShared
import Testing
@testable import PaizoReporting
@testable import TurnkeeperKit

extension PaizoPassword {
    /// The app's password over a test's own store, with settings in memory.
    static func inMemory(in store: any CredentialStore) -> PaizoPassword {
        PaizoPassword(store: store, settings: InMemorySettingsStorage())
    }

    static func inMemory(keeping account: Credentials?) -> PaizoPassword {
        inMemory(in: InMemoryCredentialStore(account))
    }
}

/// The one password the reports, the lookups and Accounts share (R13.15.3, #395).
@MainActor
@Suite("The kept Paizo password: sent by one rule, across launches")
struct PaizoPasswordTests {
    private let store = DatedCredentialStore(LookupSite.account)
    private let settings = InMemorySettingsStorage()
    private let fresh = Credentials(email: "player@example.com", password: "battery staple")

    /// The password as the app makes it at a launch, from what the device keeps.
    private func launch() -> PaizoPassword { PaizoPassword(store: store, settings: settings) }

    private func lookUp(on page: ScriptedPage, with password: PaizoPassword) async -> CharacterLookupOutcome {
        guard let numbers = CharacterNumbers(societyID: "123456", characterNumber: "2003") else {
            return .notLookedUp(.siteTrouble)
        }
        let lookup = PaizoCharacterLookup(password: password, calls: RecordedWaits().calls(), patience: .none) { page }
        return await lookup.lookUp(numbers) { _ in }
    }

    private func report(on page: ScriptedPage, with password: PaizoPassword,
                        signingInWith account: Credentials? = nil) async -> ReportOutcome {
        await PaizoReporter(page: page, password: password, patience: .none, calls: RecordedWaits().calls())
            .report(ReporterFixture.submission(), signingInWith: account)
    }

    /// How often each of three launches types the password on `page`, when `start` is what the app or the GM does.
    private func typedPerLaunch(
        on page: ScriptedPage, _ start: @escaping @MainActor @Sendable (PaizoPassword) async -> Void
    ) async -> [Int] {
        let counted: @MainActor @Sendable () -> Int = { page.count(of: "signIn") }
        let launch: @MainActor @Sendable () async -> Void = { await start(self.launch()) }
        return await signInsPerLaunch(counted: counted, launch: launch)
    }

    /// A page whose sign-in form comes back after each attempt with a CAPTCHA on it.
    private func captchaPage() -> ScriptedPage {
        let page = LookupSite.askingToSignIn(accepts: false)
        let withCaptcha = #"{"kind":"signIn","captcha":true,"title":"Sign In"}"#
        page.answers["page"] = [ScriptedPage.signInForm, ScriptedPage.signInForm, ScriptedPage.signInForm, withCaptcha]
        return page
    }

    @Test("A refused password is typed at the first launch and at none after it, by lookups or reports")
    func refusedOnce() async {
        let lookups = LookupSite.refusing()
        #expect(await typedPerLaunch(on: lookups) { password in
            _ = await self.lookUp(on: lookups, with: password)
            _ = await self.lookUp(on: lookups, with: password)
        } == [1, 0, 0])
        settings.removeObject(forKey: PaizoPassword.refusalKey)
        let reports = LookupSite.refusing()
        #expect(await typedPerLaunch(on: reports) { password in
            _ = await self.report(on: reports, with: password)
        } == [1, 0, 0])
        #expect(store.load() == LookupSite.account, "the password stays kept")
    }

    @Test("Refused in a report, no lookup types it; refused in a lookup, no report does")
    func refusalIsShared() async {
        let password = launch()
        #expect(await report(on: LookupSite.refusing(), with: password)
                == .needsCredentials(message: "That password is not right."))
        let page = LookupSite.refusing()
        #expect(await lookUp(on: page, with: password) == .notLookedUp(.notSignedIn))
        #expect(page.loadsAsked == 0)
        let other = PaizoPassword.inMemory(keeping: LookupSite.account)
        _ = await lookUp(on: LookupSite.refusing(), with: other)
        let form = LookupSite.refusing()
        #expect(await report(on: form, with: other) == .needsCredentials(message: PaizoReporter.refusedBefore))
        #expect(form.count(of: "signIn") == 0)
    }

    @Test("A new password ends the refusal only once paizo.com took it")
    func freshPassword() async {
        let password = launch()
        _ = await lookUp(on: LookupSite.refusing(), with: password)
        _ = await report(on: LookupSite.refusing(), with: password, signingInWith: fresh)
        #expect(password.isRefused && store.load() == LookupSite.account)
        let page = ScriptedPage.cooperative()
        page.answers["page"] = [ScriptedPage.signInForm, ScriptedPage.signInForm, ScriptedPage.signedIn]
        page.answers["signIn"] = [#"{"pressed":true}"#]
        page.answers["signInMessage"] = [#"{"message":""}"#]
        #expect(await report(on: page, with: password, signingInWith: fresh) == .reported(ScriptedPage.knownReceipt))
        #expect(!password.isRefused && store.load() == fresh)
    }

    @Test("Sign Out ends the refusal with the account")
    func signOut() async throws {
        let password = launch()
        _ = await lookUp(on: LookupSite.refusing(), with: password)
        try await PaizoOrganizedPlayAccount(password: password, calls: .immediate()) { ScriptedPage() }.signOut()
        #expect(settings.object(forKey: PaizoPassword.refusalKey) == nil && store.load() == nil)
    }

    @Test("After a CAPTCHA, or a form that comes back without a word, lookups type nothing more in that launch")
    func lookupsPause() async {
        for page in [captchaPage(), LookupSite.askingToSignIn(accepts: false)] {
            let password = launch()
            #expect(await lookUp(on: page, with: password) == .notLookedUp(.siteTrouble))
            let loads = page.loadsAsked
            #expect(await lookUp(on: page, with: password) == .notLookedUp(.notSignedIn))
            #expect(page.count(of: "signIn") == 1 && page.loadsAsked == loads)
            #expect(!password.isRefused, "nobody said the password is wrong")
        }
        let silent = LookupSite.askingToSignIn(accepts: false)
        #expect(await typedPerLaunch(on: silent) { password in
            _ = await self.lookUp(on: silent, with: password)
            _ = await self.lookUp(on: silent, with: password)
        } == [1, 1, 1])
    }

    @Test("A sign-in that works lets the lookups sign in again")
    func lookupsGoOn() async throws {
        let password = launch()
        _ = await lookUp(on: captchaPage(), with: password)
        #expect(password.isPausedInBackground)
        try await password.keep(fresh)
        #expect(await lookUp(on: LookupSite.askingToSignIn(accepts: true), with: password) == LookupSite.found)
    }

    @Test("A sign-in without an answer counts for reports and lookups together, and Submit buys one more")
    func sharedCount() async {
        let password = launch()
        let page = LookupSite.askingToSignIn(accepts: false)
        page.stumbleOnEvery = 2
        _ = await lookUp(on: page, with: password)
        #expect(page.count(of: "signIn") == 2)
        let form = LookupSite.askingToSignIn(accepts: false)
        form.stumbleOnEvery = 2
        _ = await report(on: form, with: password)
        #expect(form.count(of: "signIn") == 1)
    }

    @Test("Two pages signing in at once are both signed in, each by typing once")
    func twoPages() async {
        let password = launch()
        let first = LookupSite.askingToSignIn(accepts: true)
        let second = LookupSite.askingToSignIn(accepts: true)
        async let one = lookUp(on: first, with: password)
        async let other = lookUp(on: second, with: password)
        #expect(await one == LookupSite.found)
        #expect(await other == LookupSite.found)
        #expect(first.count(of: "signIn") == 1 && second.count(of: "signIn") == 1)
    }

    @Test("An account changed while the old one signs in: the lookup tries the new one, the report says so")
    func changedMeanwhile() async throws {
        let password = launch()
        let page = LookupSite.askingToSignIn(accepts: true)
        page.onRun = { function in
            guard function == "signIn", page.count(of: "signIn") == 1 else { return }
            try? await password.keep(self.fresh)
        }
        #expect(await lookUp(on: page, with: password) == LookupSite.found)
        let form = LookupSite.askingToSignIn(accepts: true)
        form.onRun = { function in
            if function == "signIn" { try? await password.forget() }
        }
        let outcome = await report(on: form, with: password)
        #expect(ReporterFixture.stop(outcome)?.messages.first?.contains("was changed in Accounts") == true)
    }
}
