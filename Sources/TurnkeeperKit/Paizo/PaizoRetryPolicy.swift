import Foundation

/// How a step on paizo.com is tried again when the site stumbles (R13.15, #334): at most five more times, after
/// one, two, three, four and five seconds. Which failures may pass is the caller's to say, as is which steps are
/// safe to do twice: never a rejected password, and never a step that may have saved something on paizo.com,
/// opening a New Session included, which paizo.com keeps (#339).
public struct PaizoRetryPolicy: Sendable {
    /// At most this many tries after the first.
    public let retries: Int
    /// The wait before the first retry; each one after waits a step longer.
    public let step: Duration
    private let sleep: @Sendable (Duration) async -> Void

    /// The suite's rule for paizo.com: at most 5 retries, after 1, 2, 3, 4 and 5 seconds.
    public static let standard = PaizoRetryPolicy(retries: 5, step: .seconds(1))
    /// No retries, for a failure wanted at once.
    public static let none = PaizoRetryPolicy(retries: 0, step: .zero)

    /// `sleep` waits out the backoff; tests pass one that only records it.
    public init(retries: Int, step: Duration,
                sleep: @escaping @Sendable (Duration) async -> Void = { try? await Task.sleep(for: $0) }) {
        self.retries = retries
        self.step = step
        self.sleep = sleep
    }

    /// The same policy with at most `retries` retries, as for what is left of them.
    public func limited(to retries: Int) -> PaizoRetryPolicy {
        PaizoRetryPolicy(retries: min(self.retries, retries), step: step, sleep: sleep)
    }

    /// The wait before retry number `retry` (from 1).
    public func wait(before retry: Int) -> Duration {
        step * retry
    }

    /// Runs `body`, and runs it again after a wait for each failure `isTransient` passes, at most `retries` more
    /// times. `onRetry` hears of each retry before its wait, with its number and the failure it follows. A task
    /// canceled during a wait stops there.
    @MainActor
    public func run<Value>(
        retrying isTransient: (any Error) -> Bool,
        onRetry: (_ retry: Int, _ failure: any Error) -> Void = { _, _ in },
        _ body: @MainActor () async throws -> Value
    ) async throws -> Value {
        var retry = 0
        while true {
            do {
                return try await body()
            } catch where retry < retries && isTransient(error) {
                retry += 1
                onRetry(retry, error)
                await sleep(wait(before: retry))
                try Task.checkCancellation()
            }
        }
    }
}
