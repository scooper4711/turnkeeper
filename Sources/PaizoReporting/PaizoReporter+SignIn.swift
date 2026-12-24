import Foundation
import OrganizedPlay
import TablesideAccounts

/// Signing in to paizo.com: the one place the Paizo password is typed.
extension PaizoReporter {
    /// Signs a report in, if paizo.com asks: with the account the GM just typed, kept once paizo.com accepts it, or
    /// else with the kept one.
    ///
    /// The typed password goes out once, whatever is tried again. If its answer got lost, the page says next time
    /// whether paizo.com took it: signed in, it is kept; asked to sign in again, the report stops.
    func signIn(_ fresh: Credentials?) async throws {
        let asksToSignIn = try await openSignIn()
        guard let fresh else {
            if asksToSignIn { try await signInForReport() }
            return
        }
        switch typedPassword {
        case .unsent:
            guard asksToSignIn else { return }
            try await sendTyped(fresh)
        case .sent:
            guard !asksToSignIn else { throw Halt(.unexpectedPage(Self.typedPasswordUnanswered)) }
            await keepAccepted(fresh)
        case .kept:
            // The sign-in ran out since: the account is a kept one like any other.
            if asksToSignIn { try await signInForReport() }
        case .notKept:
            if asksToSignIn { throw Halt(outcome: .needsCredentials(message: Self.signInRanOut)) }
        }
    }

    private func sendTyped(_ account: Credentials) async throws {
        guard account.isComplete else { throw Halt(outcome: .needsCredentials(message: "")) }
        try countPassword()
        typedPassword = .sent
        try await typeFresh(account)
        await keepAccepted(account)
    }

    /// Checks an account for Accounts, on a page of its own that is signed in to nothing, so no earlier sign-in
    /// can pass for this one. Keeps and forgets nothing: the caller keeps the account once this returns. Throws
    /// `PaizoSignInError` with paizo.com's reason when it isn't accepted.
    public func checkSignIn(_ account: Credentials) async throws {
        do {
            // Opening the page types nothing, so it is tried again when paizo.com stumbles; the sign-in itself
            // never is.
            try await retrying { try await self.open(Self.coordinatorPage) }
            let state: PageState = try await page.call("page", NoInput())
            guard state.kind == .signIn else {
                throw Halt(.unexpectedPage("paizo.com didn't ask to sign in, so the password wasn't checked. "
                                           + "Try again in a moment."))
            }
            try checkSignInPage(state)
            try await typeFresh(account)
        } catch let halt as Halt {
            throw PaizoSignInError(reason: halt.lines.joined(separator: " "))
        }
    }

    /// Signs in for a character lookup, in the background (R14.30.4), with the kept password and without a word to the
    /// GM. Throws `KeptPasswordError` when that may not be sent or was refused.
    /// Returns whether the password was sent, which a page that is signed in already doesn't ask for.
    func signInQuietly() async throws -> Bool {
        guard try await openSignIn() else { return false }
        try await signInWithKeptPassword()
        return true
    }

    /// Opens the coordinator's page and says whether it asks to sign in, on a page the password may be typed on.
    private func openSignIn() async throws -> Bool {
        try await open(Self.coordinatorPage)
        let state: PageState = try await page.call("page", NoInput())
        guard state.kind == .signIn else { return false }
        try checkSignInPage(state)
        return true
    }

    private func signInForReport() async throws {
        try countPassword()
        do {
            try await signInWithKeptPassword()
        } catch KeptPasswordError.noAccount {
            throw Halt(outcome: .needsCredentials(message: ""))
        } catch KeptPasswordError.refused(let words) {
            throw Halt(outcome: .needsCredentials(message: words.isEmpty ? Self.refusedBefore : words))
        } catch KeptPasswordError.unanswered {
            throw Halt(.unexpectedPage(Self.keepsAskingToSignIn))
        } catch is CancellationError where !Task.isCancelled {
            throw Halt(.unexpectedPage(Self.accountChanged))
        }
    }

    /// Types the kept password on this page, when the kit's rule allows it. Each page has cookies of its own: a
    /// sign-in paizo.com accepted on another page, which this one waited for, doesn't sign this one in. So it takes
    /// its own turn then, a few times at most.
    private func signInWithKeptPassword() async throws {
        for _ in 0..<Self.signInTurns {
            isKeptPasswordTyped = false
            try await password.signIn { try await self.answer(to: $0) }
            if isKeptPasswordTyped { return }
        }
        throw Halt(.unexpectedPage(Self.keepsAskingToSignIn))
    }

    /// Types the kept account and says what paizo.com answered. Only a refusal paizo.com put into words is one; after
    /// a CAPTCHA, or the form come back without a word, nobody knows, so it throws.
    private func answer(to account: Credentials) async throws -> SignInAnswer {
        isKeptPasswordTyped = true
        let answer = try await attempt(account)
        if answer.isAccepted { return .accepted }
        if answer.captcha { throw Self.captchaHalt }
        guard !answer.said.isEmpty else { throw Halt(.unexpectedPage(Self.saidNothing)) }
        return .refused(saying: answer.said)
    }

    /// Types an account the GM just entered, and throws unless paizo.com accepts it.
    private func typeFresh(_ account: Credentials) async throws {
        let answer = try await attempt(account)
        guard !answer.isAccepted else { return }
        if answer.captcha { throw Self.captchaHalt }
        throw Halt(outcome: .needsCredentials(message: answer.said.isEmpty ? Self.notAccepted : answer.said))
    }

    /// How often a page waits for another page's sign-in before it gives up: there are the lookups' page and the
    /// report's, and one to spare.
    private static let signInTurns = 3

    /// What a refused sign-in says when paizo.com puts it in no words of its own.
    static let notAccepted = "paizo.com didn't accept the email and password."

    /// What the report's sign-in form says when paizo.com refused the kept password earlier.
    static let refusedBefore = "paizo.com no longer accepts the password kept on this device. Sign in again."

    /// What a report says when the answer to the password just typed was lost, and paizo.com asks for it again.
    static let typedPasswordUnanswered = "paizo.com didn't answer the sign-in, and still asks for one. Turnkeeper "
        + "sent the password you typed once and doesn't send it again by itself. Nothing was saved. Submit again to "
        + "try once more."

    /// What the sign-in form says when the sign-in ran out and the Keychain couldn't keep the password.
    static let signInRanOut = "The sign-in to paizo.com ran out. Sign in again."

    private static let accountChanged = "The Paizo account was changed in Accounts while Turnkeeper signed in. "
        + "Nothing was saved. Submit again."

    private static let saidNothing = "paizo.com didn't take the sign-in, and didn't say why. Try again in a moment. "
        + "If your Paizo password has changed, choose Update Password… in Accounts and submit again."

    private static let captchaHalt = Halt(.unexpectedPage(
        "paizo.com asks for a CAPTCHA to sign in. Open the page and sign in there."))

    /// The password goes to paizo.com's own page and nowhere else, wherever a redirect led, and never past a
    /// CAPTCHA.
    private func checkSignInPage(_ state: PageState) throws {
        guard Self.isPaizo(page.url) else {
            throw Halt(.unexpectedPage("paizo.com sent the sign-in to a page Turnkeeper doesn't know."))
        }
        guard !state.captcha else { throw Self.captchaHalt }
    }

    /// Types the account into the sign-in form and reads paizo.com's answer: whether the form went away, what it
    /// said, and whether it came back with a CAPTCHA.
    private func attempt(_ account: Credentials) async throws -> FormAnswer {
        // Whatever the page says before the attempt isn't an answer to it.
        let before: SignInMessage? = try? await page.call("signInMessage", NoInput())
        let input = SignInInput(email: account.email, password: account.password)
        // One call, from the press to the answer: nothing else is asked of paizo.com while it signs in.
        let said = try await calls.queue.run {
            try Task.checkCancellation()
            let pressed: SignInPressed = try await self.page.call("signIn", input)
            guard pressed.pressed else {
                throw Halt(.unexpectedPage("paizo.com's sign-in page has changed. Open the page and sign in there."))
            }
            return try await self.signInAnswer(ignoring: before?.message ?? "")
        }
        try await open(Self.coordinatorPage)
        let state: PageState = try await page.call("page", NoInput())
        return FormAnswer(isAccepted: state.kind != .signIn, said: said, captcha: state.captcha)
    }

    private func keepAccepted(_ account: Credentials) async {
        do {
            try await password.keep(account)
            typedPassword = .kept
        } catch {
            // The report goes on: paizo.com took the sign-in. The GM is told the password wasn't kept.
            keychainProblem = error.localizedDescription
            typedPassword = .notKept
        }
    }

    /// Waits for paizo.com's answer to the sign-in: the form going away, or a message beside it that wasn't there
    /// before. The page may be loading while this asks, so a question that fails is asked again.
    /// Throws only when the task is canceled.
    private func signInAnswer(ignoring before: String) async throws -> String {
        for _ in 0..<patience.signInChecks {
            try await Task.sleep(for: patience.interval)
            guard let state: PageState = try? await page.call("page", NoInput()) else { continue }
            guard state.kind == .signIn else { return "" }
            if let said: SignInMessage = try? await page.call("signInMessage", NoInput()),
               !said.message.isEmpty, said.message != before {
                return said.message
            }
        }
        return ""
    }
}

/// What became of the password the GM typed for a report, which goes to paizo.com once (R13.15.3).
enum TypedPassword {
    case unsent
    /// Sent, and no answer has come yet.
    case sent
    /// Accepted, and in the Keychain.
    case kept
    /// Accepted, but the Keychain couldn't keep it.
    case notKept
}

/// paizo.com's answer to a sign-in.
private struct FormAnswer {
    let isAccepted: Bool
    let said: String
    let captcha: Bool
}

/// Why paizo.com didn't take an account Accounts checked, in its own words where it gave any.
public struct PaizoSignInError: Error, Equatable, LocalizedError {
    public let reason: String

    public var errorDescription: String? { reason }
}
