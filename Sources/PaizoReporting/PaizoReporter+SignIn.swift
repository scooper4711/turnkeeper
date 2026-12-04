import Foundation
import OrganizedPlay

/// Signing in to paizo.com: the one place the Paizo password is typed.
extension PaizoReporter {
    func signIn(_ fresh: Credentials?) async throws {
        try await page.load(Self.coordinatorPage)
        var state: PageState = try await page.call("page", NoInput())
        guard state.kind == .signIn else { return }
        // The password goes to paizo.com's own page and nowhere else, wherever a redirect led.
        guard Self.isPaizo(page.url) else {
            throw Halt(.unexpectedPage("paizo.com sent the sign-in to a page Turnkeeper doesn't know."))
        }
        guard !state.captcha else {
            throw Halt(.unexpectedPage("paizo.com asks for a CAPTCHA to sign in. Open the page and sign in there."))
        }
        guard let account = fresh ?? credentials.load(), account.isComplete else {
            throw Halt(outcome: .needsCredentials(message: ""))
        }
        // Whatever the page says before the attempt isn't an answer to it.
        let before: SignInMessage? = try? await page.call("signInMessage", NoInput())
        let input = SignInInput(email: account.email, password: account.password)
        let pressed: SignInPressed = try await page.call("signIn", input)
        guard pressed.pressed else {
            throw Halt(.unexpectedPage("paizo.com's sign-in page has changed. Open the page and sign in there."))
        }
        let said = await signInAnswer(ignoring: before?.message ?? "")
        try await page.load(Self.coordinatorPage)
        state = try await page.call("page", NoInput())
        guard state.kind == .signIn else {
            if let fresh { keepAccepted(fresh) }
            return
        }
        try refuse(said: said, isFresh: fresh != nil, captcha: state.captcha)
    }

    /// The sign-in form is still there after signing in. Only a refusal paizo.com put into words costs a kept
    /// password: a CAPTCHA in answer, a slow or troubled site, or a message Turnkeeper can't find must not delete an
    /// account that also syncs to the GM's other devices.
    private func refuse(said: String, isFresh: Bool, captcha: Bool) throws -> Never {
        if captcha {
            throw Halt(.unexpectedPage("paizo.com asks for a CAPTCHA to sign in. Open the page and sign in there."))
        }
        if isFresh {
            let message = said.isEmpty ? "paizo.com didn't accept the email and password." : said
            throw Halt(outcome: .needsCredentials(message: message))
        }
        guard !said.isEmpty else {
            throw Halt(.unexpectedPage(
                "paizo.com didn't take the sign-in, and didn't say why. Try again in a moment. If your Paizo "
                + "password has changed, choose Sign Out in the report sheet and submit again."))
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
