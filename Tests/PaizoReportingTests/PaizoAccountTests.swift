import Foundation
import OrganizedPlay
import Testing
@testable import PaizoReporting

/// The Paizo Organized Play account in Accounts (R13.7.1, R13.7.2): a check on a page of its own, kept only when
/// paizo.com accepts it.
@MainActor
@Suite("Accounts: the Paizo Organized Play account")
struct PaizoAccountTests {
    private let account = Credentials(email: "player@example.com", password: "new horse")
    private let kept = ReporterFixture.account

    /// A sign-in page that answers with `message` after the attempt, and goes away when `accepts`.
    private func signInPage(accepts: Bool, message: String = "") -> ScriptedPage {
        let page = ScriptedPage.cooperative()
        page.answers["page"] = [ScriptedPage.signInForm, accepts ? ScriptedPage.signedIn : ScriptedPage.signInForm]
        page.answers["signIn"] = [#"{"pressed":true}"#]
        page.answers["signInMessage"] = [#"{"message":""}"#, #"{"message":"\#(message)"}"#]
        return page
    }

    /// An account on a store, whose checks each get the next of `pages`.
    private func provider(keeping stored: Credentials?, pages: [ScriptedPage]) -> Subject {
        let store = InMemoryCredentialStore(stored)
        let queue = PageQueue(pages)
        let account = PaizoOrganizedPlayAccount(password: .inMemory(in: store), patience: .none,
                                                calls: .immediate()) { queue.next() }
        return Subject(account: account, store: store, pages: queue)
    }

    /// The account under test, its store, and the pages its checks were given.
    private struct Subject {
        let account: PaizoOrganizedPlayAccount
        let store: InMemoryCredentialStore
        let pages: PageQueue
    }

    @MainActor
    private final class PageQueue {
        private var remaining: [ScriptedPage]
        private(set) var made = 0

        init(_ pages: [ScriptedPage]) { remaining = pages }

        func next() -> ScriptedPage {
            made += 1
            return remaining.isEmpty ? ScriptedPage.cooperative() : remaining.removeFirst()
        }
    }

    @Test("An account kept before Accounts shows signed in, and is the one the form starts with")
    func readsTheKeptAccount() {
        let subject = provider(keeping: kept, pages: [])
        #expect(subject.account.state == .signedIn(email: kept.email))
        #expect(subject.account.suggestedEmail == kept.email)
        #expect(subject.account.serviceName == "Paizo Organized Play")
        #expect(subject.account.signOutMessage.contains("Keychain"))
        #expect(subject.pages.made == 0, "nothing reaches paizo.com until a sign-in")
        let empty = provider(keeping: nil, pages: []).account
        #expect(empty.state == .signedOut && empty.suggestedEmail.isEmpty)
    }

    @Test("An account paizo.com accepts is kept, checked on a new page that was asked to sign in")
    func keepsAnAcceptedAccount() async throws {
        let page = signInPage(accepts: true)
        let subject = provider(keeping: nil, pages: [page])
        try await subject.account.signIn(account)
        #expect(subject.store.load() == account)
        #expect(subject.account.state == .signedIn(email: account.email))
        #expect(subject.pages.made == 1)
        let typed = try #require(page.inputs["signIn"]?.first)
        #expect(typed.contains("player@example.com"))
        #expect(page.loaded.first == PaizoReporter.coordinatorPage)
    }

    @Test("A refused password throws paizo.com's reason and leaves the kept account as it was")
    func refusedKeepsTheOldAccount() async {
        let subject = provider(keeping: kept, pages: [
            signInPage(accepts: false, message: "That password is not right."), signInPage(accepts: false)
        ])
        await #expect(throws: PaizoSignInError(reason: "That password is not right.")) {
            try await subject.account.signIn(account)
        }
        #expect(subject.store.load() == kept && subject.account.state == .signedIn(email: kept.email))
        // Refused without a word, it gets words of its own.
        await #expect(throws: PaizoSignInError(reason: PaizoReporter.notAccepted)) {
            try await subject.account.signIn(account)
        }
        #expect(subject.store.load() == kept)
    }

    @Test("A page that is already signed in can't pass the check, and nothing is typed or kept")
    func signedInPageFails() async throws {
        let page = ScriptedPage.cooperative()
        let subject = provider(keeping: kept, pages: [page])
        let error = await #expect(throws: PaizoSignInError.self) { try await subject.account.signIn(account) }
        #expect(try #require(error).reason.contains("didn't ask to sign in"))
        #expect(page.count(of: "signIn") == 0)
        #expect(subject.store.load() == kept)
    }

    @Test("A CAPTCHA, or a page that isn't paizo.com's, stops the check before the password is typed")
    func guardsThePassword() async {
        let captcha = ScriptedPage.cooperative()
        captcha.answers["page"] = [#"{"kind":"signIn","captcha":true,"title":"Sign In"}"#]
        let elsewhere = signInPage(accepts: true)
        elsewhere.redirect = URL(string: "https://paizo.com.example.net/signIn")
        let subject = provider(keeping: nil, pages: [captcha, elsewhere])
        for _ in 0..<2 {
            await #expect(throws: PaizoSignInError.self) { try await subject.account.signIn(account) }
        }
        #expect(captcha.count(of: "signIn") == 0 && elsewhere.count(of: "signIn") == 0)
        #expect(subject.store.load() == nil && subject.account.state == .signedOut)
    }

    @Test("A check canceled while paizo.com answered keeps nothing")
    func canceledKeepsNothing() async {
        let subject = provider(keeping: nil, pages: [signInPage(accepts: true)])
        let attempt = Task { @MainActor in
            withUnsafeCurrentTask { $0?.cancel() }
            try await subject.account.signIn(account)
        }
        await #expect(throws: CancellationError.self) { try await attempt.value }
        #expect(subject.store.load() == nil && subject.account.state == .signedOut)
    }

    @Test("Sign Out forgets the account; a Keychain that won't throws and the account stays shown")
    func signsOut() async throws {
        let subject = provider(keeping: kept, pages: [])
        try await subject.account.signOut()
        #expect(subject.store.load() == nil && subject.account.state == .signedOut)
        struct Refusal: Error {}
        struct Locked: CredentialStore {
            let kept: Credentials?
            func load() -> Credentials? { kept }
            func save(_ credentials: Credentials) throws { throw Refusal() }
            func delete() throws { throw Refusal() }
        }
        let locked = PaizoOrganizedPlayAccount(password: .inMemory(in: Locked(kept: kept)), calls: .immediate()) {
            ScriptedPage.cooperative()
        }
        await #expect(throws: Refusal.self) { try await locked.signOut() }
        #expect(locked.state == .signedIn(email: kept.email))
    }

    @Test("An account a report kept, or another device, shows in Accounts after a refresh")
    func refreshes() {
        let subject = provider(keeping: nil, pages: [])
        try? subject.store.save(kept)
        subject.account.refresh()
        #expect(subject.account.state == .signedIn(email: kept.email))
    }

    @Test("Only Sign Out counts as a sign-out; an account another device removed doesn't")
    func countsSignOuts() async throws {
        let subject = provider(keeping: kept, pages: [])
        try subject.store.delete()
        subject.account.refresh()
        #expect(subject.account.state == .signedOut && subject.account.signOuts == 0)
        try subject.store.save(kept)
        subject.account.refresh()
        try await subject.account.signOut()
        #expect(subject.account.signOuts == 1)
    }

    @Test("A sign-in while a report is being sent checks nothing, and works again once it is done")
    func waitsForTheReport() async throws {
        let page = signInPage(accepts: true)
        let subject = provider(keeping: nil, pages: [page])
        await subject.account.sendingReport {
            await #expect(throws: PaizoSignInError(reason: PaizoOrganizedPlayAccount.reportInProgress)) {
                try await subject.account.signIn(account)
            }
        }
        #expect(subject.pages.made == 0 && subject.store.load() == nil)
        try await subject.account.signIn(account)
        #expect(subject.store.load() == account)
    }
}
