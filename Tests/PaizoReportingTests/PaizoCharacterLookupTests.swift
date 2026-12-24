import Foundation
import OrganizedPlay
import Testing
@testable import PaizoReporting
@testable import TurnkeeperKit

/// What the lookup's tests share: the numbers, paizo.com's answers with stand-in names, and a signed-in page.
@MainActor
enum LookupSite {
    static let account = Credentials(email: "player@example.com", password: "correct horse")
    static let hit = #"{\"playerNum\":\"0\",\"characterName\":\"PF Character 12\",\"faction\":\"VS\","#
        + #"\"characterType\":\"PFS(2ed)\",\"canReplay\":false}"#
    static let found = CharacterLookupOutcome.answered(
        .found(PaizoCharacter(name: "PF Character 12", factionCode: "VS", type: "PFS(2ed)")))
    static let offline = reply(failure: "network")

    static func numbers(_ characterNumber: String = "2003") throws -> CharacterNumbers {
        try #require(CharacterNumbers(societyID: "123456", characterNumber: characterNumber))
    }

    /// The script's answer: paizo.com's text with its status, or why there is none.
    static func reply(_ text: String = "", status: Int = 200, failure: String = "") -> String {
        #"{"failure":"\#(failure)","status":\#(failure.isEmpty ? status : 0),"text":"\#(text)"}"#
    }

    /// A page that is signed in and knows the character.
    static func signedIn() -> ScriptedPage {
        let page = ScriptedPage()
        page.answers = ["page": [ScriptedPage.signedIn], "characterInfo": [reply(hit)]]
        return page
    }

    /// A page that asks to sign in, and refuses the account in words.
    static func refusing() -> ScriptedPage {
        let page = askingToSignIn(accepts: false)
        page.answers["signInMessage"] = [#"{"message":""}"#, #"{"message":"That password is not right."}"#]
        return page
    }

    /// A page that asks to sign in, and takes the account or doesn't.
    static func askingToSignIn(accepts: Bool) -> ScriptedPage {
        let page = signedIn()
        page.answers["page"] = accepts ? [ScriptedPage.signInForm, ScriptedPage.signedIn] : [ScriptedPage.signInForm]
        page.answers["signIn"] = [#"{"pressed":true}"#]
        page.answers["signInMessage"] = [#"{"message":""}"#]
        return page
    }
}

@MainActor
@Suite("Looking a character up on paizo.com, in the background (R14.30)")
struct PaizoCharacterLookupTests {
    private let waits = RecordedWaits()
    /// An account is kept in Accounts, unless a test says otherwise.
    private let store = InMemoryCredentialStore(LookupSite.account)

    private func lookup(on page: ScriptedPage, retrying: Bool = false,
                        keeping store: InMemoryCredentialStore? = nil) -> PaizoCharacterLookup {
        PaizoCharacterLookup(password: .inMemory(in: store ?? self.store),
                             calls: retrying ? waits.calls() : .immediate(), patience: .none) { page }
    }

    private func outcome(on page: ScriptedPage) async throws -> CharacterLookupOutcome {
        await lookup(on: page).lookUp(try LookupSite.numbers()) { _ in }
    }

    @Test("A hit: the numbers go to paizo.com as its form posts them, and the character comes back")
    func hit() async throws {
        let page = LookupSite.signedIn()
        #expect(try await outcome(on: page) == LookupSite.found)
        #expect(page.loaded == [PaizoReporter.coordinatorPage])
        let sent = try #require(page.inputs["characterInfo"]?.first)
        #expect(sent.contains(#""body":"playerID=123456&characterID=2003&playerNum=0&canReplay=false""#))
        #expect(sent.contains(#""timeout":5000"#))
    }

    @Test("A character paizo.com doesn't know is an answer too")
    func unknown() async throws {
        let page = LookupSite.signedIn()
        page.answers["characterInfo"] = [LookupSite.reply("{}")]
        #expect(try await outcome(on: page) == .answered(.unknown))
    }

    @Test("The page stays signed in: the next lookup just asks")
    func staysSignedIn() async throws {
        let page = LookupSite.signedIn()
        let lookup = lookup(on: page)
        _ = await lookup.lookUp(try LookupSite.numbers()) { _ in }
        _ = await lookup.lookUp(try LookupSite.numbers("2004")) { _ in }
        #expect(page.loaded.count == 1 && page.count(of: "characterInfo") == 2)
    }

    @Test("With an account kept in Accounts it signs in quietly, and keeps the account as it is")
    func signsInQuietly() async throws {
        let page = LookupSite.askingToSignIn(accepts: true)
        #expect(try await outcome(on: page) == LookupSite.found)
        #expect(page.count(of: "signIn") == 1)
        #expect(page.inputs["signIn"]?.first?.contains("player@example.com") == true)
        #expect(store.load() == LookupSite.account)
    }

    @Test("Without an account it isn't looked up, says so, and asks paizo.com nothing at all")
    func noAccount() async throws {
        let page = LookupSite.askingToSignIn(accepts: true)
        let lookup = lookup(on: page, keeping: InMemoryCredentialStore())
        #expect(await lookup.lookUp(try LookupSite.numbers()) { _ in } == .notLookedUp(.notSignedIn))
        #expect(page.loadsAsked == 0 && page.calls.isEmpty)
    }

    @Test("Signing out in Accounts ends the lookups, and another account gets a page of its own")
    func followsTheAccount() async throws {
        var pages: [ScriptedPage] = []
        let lookup = PaizoCharacterLookup(password: .inMemory(in: store), calls: .immediate(), patience: .none) {
            pages.append(LookupSite.signedIn())
            return pages[pages.count - 1]
        }
        #expect(await lookup.lookUp(try LookupSite.numbers()) { _ in } == LookupSite.found)
        try store.delete()
        #expect(await lookup.lookUp(try LookupSite.numbers("2004")) { _ in } == .notLookedUp(.notSignedIn))
        #expect(pages.count == 1 && pages[0].count(of: "characterInfo") == 1)
        try store.save(LookupSite.account)
        _ = await lookup.lookUp(try LookupSite.numbers("2004")) { _ in }
        try store.save(Credentials(email: "other@example.com", password: "correct horse"))
        #expect(await lookup.lookUp(try LookupSite.numbers("2005")) { _ in } == LookupSite.found)
        #expect(pages.count == 3 && pages[2].count(of: "characterInfo") == 1)
    }

    @Test("An account paizo.com doesn't take is kept, never typed again, and typed anew once it is changed")
    func refused() async throws {
        let page = LookupSite.refusing()
        let password = PaizoPassword.inMemory(in: store)
        let lookup = PaizoCharacterLookup(password: password, calls: waits.calls(), patience: .none) { page }
        #expect(await lookup.lookUp(try LookupSite.numbers()) { _ in } == .notLookedUp(.notSignedIn))
        #expect(await lookup.lookUp(try LookupSite.numbers("2004")) { _ in } == .notLookedUp(.notSignedIn))
        #expect(page.count(of: "signIn") == 1 && waits.backoffs.isEmpty)
        #expect(page.loadsAsked == 2, "the page isn't opened again for an account it didn't take")
        #expect(store.load() == LookupSite.account)
        try await password.keep(Credentials(email: "player@example.com", password: "battery staple"))
        _ = await lookup.lookUp(try LookupSite.numbers()) { _ in }
        #expect(page.count(of: "signIn") == 2)
    }

    @Test("A sign-in whose answer keeps getting lost types the password twice at most")
    func passwordTypedTwiceAtMost() async throws {
        let page = LookupSite.askingToSignIn(accepts: false)
        page.stumbleOnEvery = 2
        let lookup = lookup(on: page, retrying: true)
        #expect(await lookup.lookUp(try LookupSite.numbers()) { _ in } == .notLookedUp(.notSignedIn))
        #expect(page.count(of: "signIn") == PaizoReporter.passwordLimit)
    }

    @Test("A sign-in that ran out is made again, once, as one of the retries")
    func signInRanOut() async throws {
        let page = LookupSite.signedIn()
        page.answers["characterInfo"] = [LookupSite.reply("<html><title>Sign In</title></html>"),
                                         LookupSite.reply(LookupSite.hit)]
        #expect(await lookup(on: page, retrying: true).lookUp(try LookupSite.numbers()) { _ in } == LookupSite.found)
        #expect(page.loaded.count == 2 && waits.backoffs == [.seconds(1)])
        let lost = LookupSite.signedIn()
        lost.answers["characterInfo"] = [LookupSite.reply("<html></html>")]
        #expect(await lookup(on: lost, retrying: true).lookUp(try LookupSite.numbers()) { _ in }
                == .notLookedUp(.siteTrouble))
        #expect(lost.count(of: "characterInfo") == 2)
        let elsewhere = LookupSite.signedIn()
        elsewhere.answers["characterInfo"] = [LookupSite.reply(failure: "page")]
        #expect(try await outcome(on: elsewhere) == .notLookedUp(.siteTrouble))
    }

    @Test("Offline, it is tried again in the background, and the row hears why meanwhile")
    func triesAgain() async throws {
        let page = LookupSite.signedIn()
        page.answers["characterInfo"] = [LookupSite.offline, LookupSite.offline, LookupSite.reply(LookupSite.hit)]
        var told: [CharacterLookupProblem] = []
        let outcome = await lookup(on: page, retrying: true).lookUp(try LookupSite.numbers()) { told.append($0) }
        #expect(outcome == LookupSite.found && told == [.offline, .offline])
        #expect(waits.backoffs == [.seconds(1), .seconds(2)])
    }

    @Test("When the retries run out it wasn't looked up, and says why")
    func retriesRunOut() async throws {
        let page = LookupSite.signedIn()
        page.answers["characterInfo"] = [LookupSite.offline]
        let outcome = await lookup(on: page, retrying: true).lookUp(try LookupSite.numbers()) { _ in }
        #expect(outcome == .notLookedUp(.offline))
        #expect(page.count(of: "characterInfo") == 6)
        #expect(waits.backoffs == [1, 2, 3, 4, 5].map(Duration.seconds))
    }

    @Test("An answer that takes too long, a server error and a page that won't open each have their note")
    func otherProblems() async throws {
        let slow = LookupSite.signedIn()
        slow.answers["characterInfo"] = [LookupSite.reply(failure: "timeout")]
        #expect(try await outcome(on: slow) == .notLookedUp(.noAnswer))
        let broken = LookupSite.signedIn()
        broken.answers["characterInfo"] = [LookupSite.reply("Service Unavailable", status: 503)]
        #expect(try await outcome(on: broken) == .notLookedUp(.siteTrouble))
        let unreachable = LookupSite.signedIn()
        unreachable.loadError = URLError(.notConnectedToInternet)
        #expect(try await outcome(on: unreachable) == .notLookedUp(.offline))
        let stalled = LookupSite.signedIn()
        stalled.loadError = URLError(.timedOut)
        #expect(try await outcome(on: stalled) == .notLookedUp(.noAnswer))
    }

    @Test("A CAPTCHA is never typed past, nor tried again")
    func captcha() async throws {
        let page = LookupSite.askingToSignIn(accepts: true)
        page.answers["page"] = [#"{"kind":"signIn","captcha":true,"title":"Sign In"}"#]
        let outcome = await lookup(on: page, retrying: true).lookUp(try LookupSite.numbers()) { _ in }
        #expect(outcome == .notLookedUp(.siteTrouble))
        #expect(page.count(of: "signIn") == 0 && waits.backoffs.isEmpty)
    }

    @Test("Lookups asked for together take the page in turn")
    func oneAtATime() async throws {
        let page = LookupSite.signedIn()
        let lookup = lookup(on: page)
        let first = try LookupSite.numbers()
        let second = try LookupSite.numbers("2004")
        async let one = lookup.lookUp(first) { _ in }
        async let other = lookup.lookUp(second) { _ in }
        #expect(await one == LookupSite.found)
        #expect(await other == LookupSite.found)
        #expect(page.loaded.count == 1)
    }

    @Test("What a failure means for the row, and whether waiting may mend it")
    func failures() {
        #expect(LookupFailure(URLError(.timedOut)) == LookupFailure(.noAnswer, isTransient: true))
        #expect(LookupFailure(URLError(.networkConnectionLost)) == LookupFailure(.offline, isTransient: true))
        #expect(LookupFailure(URLError(.serverCertificateUntrusted))
                == LookupFailure(.siteTrouble, isTransient: false))
        let noAnswer = ReportPageError(operation: "Opening paizo.com", reason: "paizo.com didn't answer",
                                       isTransient: true)
        #expect(LookupFailure(noAnswer) == LookupFailure(.noAnswer, isTransient: true))
        #expect(LookupFailure(Halt(.unexpectedPage("A CAPTCHA."))) == LookupFailure(.siteTrouble, isTransient: false))
        #expect(LookupFailure(LookupFailure(.notSignedIn, isTransient: false)).problem == .notSignedIn)
    }

    @Test("The demo's stand-in page reaches nothing, so the demo's lookups find no network")
    func demo() async throws {
        let lookup = PaizoCharacterLookup(password: .inMemory(in: store), calls: .immediate(), patience: .none) {
            DemoReportPage()
        }
        #expect(await lookup.lookUp(try LookupSite.numbers()) { _ in } == .notLookedUp(.offline))
        let signedOut = PaizoCharacterLookup(password: .inMemory(), calls: .immediate()) {
            DemoReportPage()
        }
        #expect(await signedOut.lookUp(try LookupSite.numbers()) { _ in } == .notLookedUp(.notSignedIn))
    }
}
