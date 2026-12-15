import Foundation
import OrganizedPlay
import TurnkeeperKit

/// Something that looks characters up: paizo.com in the app, a stand-in in tests.
@MainActor
public protocol CharacterLookingUp: AnyObject {
    /// Looks a character up by its numbers. It never throws and never asks the GM anything: what stood in the way
    /// is in the outcome. `onRetry` hears why each time the lookup failed in passing and is about to be tried again.
    func lookUp(_ numbers: CharacterNumbers,
                onRetry: @escaping @MainActor (CharacterLookupProblem) -> Void) async -> CharacterLookupOutcome
}

/// Looks characters up on paizo.com (R14.30, #332), as its reporting form does for a row: `getCharacterInfo`, asked
/// from a page of its own that is signed in with the account kept in Accounts. The page lasts as long as the app,
/// so one sign-in serves the lookups of the next minutes; its cookies are in memory only.
///
/// Everything happens in the background (R14.30.4). No account kept, or one paizo.com doesn't take, is an outcome
/// and never a sign-in form; a lookup keeps and forgets no password. Each call waits in the app's one queue for
/// paizo.com, and a lookup that fails in passing is tried again by the suite's rule (R13.15).
@MainActor
public final class PaizoCharacterLookup: CharacterLookingUp {
    /// How long paizo.com gets to answer a lookup: a dying con network mustn't hold the queue.
    public static let answerLimit: Duration = .seconds(5)
    /// Up to five seconds for a sign-in's answer, and two for a page to show its form.
    public static let patience = PaizoReporter.Patience(signInChecks: 10, formChecks: 4, interval: .milliseconds(500))

    private let credentials: any CredentialStore
    private let calls: PaizoCalls
    private let patience: PaizoReporter.Patience
    private let makePage: @MainActor () -> any ReportPage
    /// The page the lookups run on, behind a reporter for its sign-in and its place in the queue.
    private var site: PaizoReporter?
    /// The email of the account the page is signed in with; nil while it isn't signed in.
    private var signedInAs: String?
    /// The kept account as last typed, and how often since paizo.com last took it.
    private var typed: (account: Credentials, times: Int)?
    /// One lookup at a time has the page: a sign-in and an answer belong together.
    private let turns = PaizoCallQueue(pause: .zero)

    public init(credentials: any CredentialStore, calls: PaizoCalls = .shared,
                patience: PaizoReporter.Patience = PaizoCharacterLookup.patience,
                makePage: @escaping @MainActor () -> any ReportPage) {
        self.credentials = credentials
        self.calls = calls
        self.patience = patience
        self.makePage = makePage
    }

    public func lookUp(_ numbers: CharacterNumbers,
                       onRetry: @escaping @MainActor (CharacterLookupProblem) -> Void) async -> CharacterLookupOutcome {
        do {
            let answer = try await calls.retry.run(retrying: { LookupFailure($0).isTransient }, onRetry: { _, failure in
                onRetry(LookupFailure(failure).problem)
            }, {
                try await self.turns.run { try await self.ask(numbers) }
            })
            return .answered(answer)
        } catch {
            return .notLookedUp(LookupFailure(error).problem)
        }
    }

    /// One try: signs in if the page isn't, and asks. An answer that isn't one means the sign-in ran out: the
    /// page signs in anew and asks once more. Lookups are the kept account's: without one, paizo.com is asked
    /// nothing, and a page signed in for an account no longer kept goes, with its sign-in.
    private func ask(_ numbers: CharacterNumbers) async throws -> CharacterLookupAnswer {
        guard let account = credentials.load(), account.isComplete else {
            forgetPage()
            throw LookupFailure(.notSignedIn, isTransient: false)
        }
        if let signedInAs, signedInAs != account.email { forgetPage() }
        let site = self.site ?? PaizoReporter(page: makePage(), credentials: credentials, patience: patience,
                                              calls: calls)
        self.site = site
        if signedInAs == nil { try await signIn(account, on: site) }
        do {
            return try await answer(for: numbers, on: site)
        } catch CharacterLookupError.notAnAnswer {
            signedInAs = nil
            try await signIn(account, on: site)
            do {
                return try await answer(for: numbers, on: site)
            } catch CharacterLookupError.notAnAnswer {
                throw LookupFailure(.siteTrouble, isTransient: true)
            }
        }
    }

    private func forgetPage() {
        site = nil
        signedInAs = nil
    }

    private func signIn(_ account: Credentials, on site: PaizoReporter) async throws {
        // An account paizo.com didn't take isn't tried again, and its sign-in page isn't even opened.
        guard canType(account) else { throw LookupFailure(.notSignedIn, isTransient: false) }
        switch try await site.signInQuietly(mayType: mayType) {
        case .signedIn:
            signedInAs = account.email
            typed = nil
        case .refused:
            // Never again with this account: a row of refused sign-ins could lock it.
            typed?.times = PaizoReporter.passwordLimit
            throw LookupFailure(.notSignedIn, isTransient: false)
        case .noAccount:
            throw LookupFailure(.notSignedIn, isTransient: false)
        }
    }

    /// Whether the kept account may be typed into paizo.com's sign-in page: at most twice without paizo.com
    /// taking it, as in a report (R13.15.3), until another account is kept.
    private func canType(_ account: Credentials) -> Bool {
        typed?.account != account || (typed?.times ?? 0) < PaizoReporter.passwordLimit
    }

    /// Counts the account as typed once more, if it may be.
    private func mayType(_ account: Credentials) -> Bool {
        guard canType(account) else { return false }
        typed = (account, typed?.account == account ? (typed?.times ?? 0) + 1 : 1)
        return true
    }

    private func answer(for numbers: CharacterNumbers, on site: PaizoReporter) async throws -> CharacterLookupAnswer {
        let limit = Int(Self.answerLimit.components.seconds) * 1000
        let reply: LookupReply = try await site.send("characterInfo",
                                                     LookupInput(body: numbers.formBody, timeout: limit))
        switch reply.failure {
        case "": break
        case "timeout": throw LookupFailure(.noAnswer, isTransient: true)
        case "network": throw LookupFailure(.offline, isTransient: true)
        // The page isn't paizo.com's any longer: back to its sign-in.
        default: throw CharacterLookupError.notAnAnswer
        }
        guard reply.status < 500 else { throw LookupFailure(.siteTrouble, isTransient: true) }
        return try CharacterLookupAnswer(json: Data(reply.text.utf8))
    }
}

/// Why a lookup failed, and whether a later try may not meet it.
struct LookupFailure: Error, Equatable {
    let problem: CharacterLookupProblem
    let isTransient: Bool

    init(_ problem: CharacterLookupProblem, isTransient: Bool) {
        self.problem = problem
        self.isTransient = isTransient
    }

    /// Reads any failure of a lookup's steps: a slow answer, a missing connection, and for the rest (a CAPTCHA, a
    /// sign-in page Turnkeeper doesn't know, a page that answers oddly) trouble on paizo.com's side that waiting
    /// won't mend.
    init(_ error: any Error) {
        switch error {
        case let failure as LookupFailure:
            self = failure
        case let error as URLError where error.code == .timedOut:
            self.init(.noAnswer, isTransient: true)
        case let error as URLError where PaizoFailure.isTransient(error):
            self.init(.offline, isTransient: true)
        case let error as ReportPageError where error.isTransient:
            self.init(.noAnswer, isTransient: true)
        default:
            self.init(.siteTrouble, isTransient: false)
        }
    }
}
