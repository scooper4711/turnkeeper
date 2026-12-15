import Foundation

/// The reporter's calls to paizo.com (R13.15, #334): each waits its turn in the app's one queue, and the steps
/// that save nothing are tried again when the site stumbles.
extension PaizoReporter {
    /// A report types the password at most this often: once, and once more when the sign-in ran out or its answer
    /// was lost on the way. A retry never becomes a row of sign-in attempts, which could lock the account.
    static let passwordLimit = 2

    static let keepsAskingToSignIn = "paizo.com keeps asking to sign in. Open the page and sign in there."

    /// Opens a page, as one call to paizo.com.
    func open(_ url: URL) async throws {
        try await calls.queue.run { try await self.page.load(url) }
    }

    /// Runs a function of the script that calls paizo.com: a button or a form posting back, or a change paizo.com
    /// answers with a lookup. The functions that only read the page are asked directly (`page.call`).
    func send<Input: Encodable, Output: Decodable>(
        _ function: String, _ input: Input, loads: Bool = false, as output: Output.Type = Output.self
    ) async throws -> Output {
        try await calls.queue.run { try await self.page.call(function, input, loads: loads) }
    }

    /// Runs steps that leave nothing behind on paizo.com, and again from their start after a failure that may pass:
    /// at most five more times, a second longer each time. Never used from opening a New Session on, since paizo.com
    /// keeps a session once it is opened (#339).
    func retrying<Value>(_ steps: @MainActor () async throws -> Value) async throws -> Value {
        let retries = calls.retry.retries
        return try await calls.retry.run(retrying: PaizoFailure.isTransient, onRetry: { retry, _ in
            self.onStep(.tryingAgain(retry, of: retries))
        }, steps)
    }

    /// Counts a password about to be typed, and stops the report rather than type it a third time.
    func countPassword() throws {
        guard passwordsTyped < Self.passwordLimit else { throw Halt(.unexpectedPage(Self.keepsAskingToSignIn)) }
        passwordsTyped += 1
    }
}
