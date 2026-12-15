import Foundation
import OrganizedPlay

/// Signing in to paizo.com: the one place the Paizo password is typed.
extension PaizoReporter {
    func signIn(_ fresh: Credentials?) async throws {
        try await open(Self.coordinatorPage)
        let state: PageState = try await page.call("page", NoInput())
        guard state.kind == .signIn else { return }
        try checkSignInPage(state)
        guard let account = fresh ?? credentials.load(), account.isComplete else {
            throw Halt(outcome: .needsCredentials(message: ""))
        }
        try countPassword()
        let answer = try await attempt(account)
        guard answer.isAccepted else {
            try refuse(said: answer.said, isFresh: fresh != nil, captcha: answer.captcha)
        }
        if let fresh { keepAccepted(fresh) }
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
            let answer = try await attempt(account)
            guard answer.isAccepted else {
                if answer.captcha { throw Self.captchaHalt }
                throw Halt(outcome: .needsCredentials(message: answer.said.isEmpty ? Self.notAccepted : answer.said))
            }
        } catch let halt as Halt {
            throw PaizoSignInError(reason: halt.lines.joined(separator: " "))
        }
    }

    /// Signs in for a character lookup, in the background (R14.30.4): with the kept account, when `mayType` allows
    /// typing it once more, and without a word to the GM. It keeps and forgets nothing, unlike a report's sign-in:
    /// a lookup never costs the GM a kept password.
    func signInQuietly(mayType: (Credentials) -> Bool) async throws -> QuietSignIn {
        try await open(Self.coordinatorPage)
        let state: PageState = try await page.call("page", NoInput())
        guard state.kind == .signIn else { return .signedIn }
        try checkSignInPage(state)
        guard let account = credentials.load(), account.isComplete, mayType(account) else { return .noAccount }
        return try await attempt(account).isAccepted ? .signedIn : .refused
    }

    /// What a refused sign-in says when paizo.com puts it in no words of its own.
    static let notAccepted = "paizo.com didn't accept the email and password."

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
    private func attempt(_ account: Credentials) async throws -> SignInAnswer {
        // Whatever the page says before the attempt isn't an answer to it.
        let before: SignInMessage? = try? await page.call("signInMessage", NoInput())
        let input = SignInInput(email: account.email, password: account.password)
        let pressed: SignInPressed = try await send("signIn", input)
        guard pressed.pressed else {
            throw Halt(.unexpectedPage("paizo.com's sign-in page has changed. Open the page and sign in there."))
        }
        let said = await signInAnswer(ignoring: before?.message ?? "")
        try await open(Self.coordinatorPage)
        let state: PageState = try await page.call("page", NoInput())
        return SignInAnswer(isAccepted: state.kind != .signIn, said: said, captcha: state.captcha)
    }

    /// The sign-in form is still there after signing in. Only a refusal paizo.com put into words costs a kept
    /// password: a CAPTCHA in answer, a slow or troubled site, or a message Turnkeeper can't find must not delete an
    /// account that also syncs to the GM's other devices.
    private func refuse(said: String, isFresh: Bool, captcha: Bool) throws -> Never {
        if captcha { throw Self.captchaHalt }
        if isFresh {
            let message = said.isEmpty ? Self.notAccepted : said
            throw Halt(outcome: .needsCredentials(message: message))
        }
        guard !said.isEmpty else {
            throw Halt(.unexpectedPage(
                "paizo.com didn't take the sign-in, and didn't say why. Try again in a moment. If your Paizo "
                + "password has changed, choose Change Password… in Accounts and submit again."))
        }
        do {
            try credentials.delete()
        } catch {
            keychainProblem = error.localizedDescription
        }
        throw Halt(outcome: .needsCredentials(message: said))
    }

    private func keepAccepted(_ account: Credentials) {
        do {
            try credentials.save(account)
        } catch {
            // The report goes on: paizo.com took the sign-in. The GM is told the password wasn't kept.
            keychainProblem = error.localizedDescription
        }
    }

    /// Waits for paizo.com's answer to the sign-in: the form going away, or a message beside it that wasn't there
    /// before. The page may be loading while this asks, so a question that fails is asked again.
    private func signInAnswer(ignoring before: String) async -> String {
        for _ in 0..<patience.signInChecks {
            try? await Task.sleep(for: patience.interval)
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

/// How a lookup's sign-in in the background ended.
enum QuietSignIn {
    /// The page is signed in: it was already, or paizo.com took the kept account.
    case signedIn
    /// No account is kept, or it may not be typed again.
    case noAccount
    /// paizo.com didn't take the kept account.
    case refused
}

/// paizo.com's answer to a sign-in.
private struct SignInAnswer {
    let isAccepted: Bool
    let said: String
    let captcha: Bool
}

/// Why paizo.com didn't take an account Accounts checked, in its own words where it gave any.
public struct PaizoSignInError: Error, Equatable, LocalizedError {
    public let reason: String

    public var errorDescription: String? { reason }
}
