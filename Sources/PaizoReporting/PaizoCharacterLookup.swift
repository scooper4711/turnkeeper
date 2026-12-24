import Foundation
import OrganizedPlay
import TablesideAccounts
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

    private let password: PaizoPassword
    private let calls: PaizoCalls
    private let patience: PaizoReporter.Patience
    private let makePage: @MainActor () -> any ReportPage
    /// The page the lookups run on, behind a reporter for its sign-in and its place in the queue.
    private var site: PaizoReporter?
    /// The email of the account the page is signed in with; nil while it isn't signed in.
    private var signedInAs: String?
    /// One lookup at a time has the page: a sign-in and an answer belong together.
    private let turns = PaizoQueue(pause: .zero)

    public init(password: PaizoPassword, calls: PaizoCalls = .shared,
                patience: PaizoReporter.Patience = PaizoCharacterLookup.patience,
                makePage: @escaping @MainActor () -> any ReportPage) {
        self.password = password
        self.calls = calls
        self.patience = patience
        self.makePage = makePage
    }

    public func lookUp(_ numbers: CharacterNumbers,
                       onRetry: @escaping @MainActor (CharacterLookupProblem) -> Void) async -> CharacterLookupOutcome {
        var hasSignedIn = false
        do {
            let answer = try await calls.retry.run(
                retrying: { LookupFailure($0).isTransient },
                onRetry: { _, _, failure in
                    // Signing in anew is no trouble to tell: the spinner is enough.
                    if !(failure is SignInRanOut) { onRetry(LookupFailure(failure).problem) }
                }, {
                    try await self.turns.run { try await self.ask(numbers, hasSignedIn: &hasSignedIn) }
                })
            return .answered(answer)
        } catch is CancellationError where Task.isCancelled {
            return .canceled
        } catch {
            return .notLookedUp(LookupFailure(error).problem)
        }
    }

    /// One try: signs in if the page isn't, and asks. An answer that isn't one means the sign-in ran out: the next
    /// try, which counts like any other, signs in anew. When this lookup has signed in already, the sign-in isn't the
    /// trouble, and this lookup and the ones after it send no more passwords.
    /// Lookups are the kept account's: without one, paizo.com is asked nothing, and a page signed in for an account
    /// no longer kept goes, with its sign-in.
    private func ask(
        _ numbers: CharacterNumbers, hasSignedIn: inout Bool
    ) async throws -> CharacterLookupAnswer {
        guard let account = password.email else {
            forgetPage()
            throw LookupFailure(.notSignedIn, isTransient: false)
        }
        if let signedInAs, signedInAs != account { forgetPage() }
        let site = self.site ?? PaizoReporter(page: makePage(), password: password, patience: patience,
                                              calls: calls)
        self.site = site
        if signedInAs == nil, try await signIn(account, on: site) { hasSignedIn = true }
        do {
            return try await answer(for: numbers, on: site)
        } catch CharacterLookupError.notAnAnswer {
            signedInAs = nil
            guard !hasSignedIn else {
                password.pauseInBackground()
                throw LookupFailure(.siteTrouble, isTransient: false)
            }
            hasSignedIn = true
            throw SignInRanOut()
        }
    }

    private func forgetPage() {
        site = nil
        signedInAs = nil
    }

    /// Signs in with the kept password, unless paizo.com refused it, now or earlier: then its sign-in page isn't even
    /// opened. After an answer Turnkeeper can't act on, or none, the lookups leave the sign-in to the GM.
    /// Returns whether the password was sent: a page that is signed in already doesn't ask for it.
    private func signIn(_ account: String, on site: PaizoReporter) async throws -> Bool {
        guard !password.isRefused, !password.isPausedInBackground else {
            throw LookupFailure(.notSignedIn, isTransient: false)
        }
        do {
            let isPasswordSent = try await site.signInQuietly()
            signedInAs = account
            return isPasswordSent
        } catch let error as KeptPasswordError {
            if error == .unanswered { password.pauseInBackground() }
            throw LookupFailure(.notSignedIn, isTransient: false)
        } catch let halt as Halt {
            password.pauseInBackground()
            throw halt
        } catch is CancellationError where !Task.isCancelled {
            // The GM signed in or out meanwhile: the next try is the new account's.
            throw LookupFailure(.noAnswer, isTransient: true)
        }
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

/// paizo.com answered a lookup with something else, as when the sign-in ran out: the next try signs in anew.
private struct SignInRanOut: Error {}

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
        case is SignInRanOut:
            self.init(.siteTrouble, isTransient: true)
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
