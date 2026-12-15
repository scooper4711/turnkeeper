import Foundation

/// The time the app's calls to paizo.com wait by: the system's in the app; tests pass one that only records.
public struct PaizoClock: Sendable {
    public var now: @Sendable () -> ContinuousClock.Instant
    public var sleep: @Sendable (Duration) async -> Void

    public init(now: @escaping @Sendable () -> ContinuousClock.Instant,
                sleep: @escaping @Sendable (Duration) async -> Void) {
        self.now = now
        self.sleep = sleep
    }

    public static let system = PaizoClock(now: { ContinuousClock.now }, sleep: { try? await Task.sleep(for: $0) })
}

/// The one queue for every call the app makes to paizo.com's Organized Play pages (R13.15, #334): a report's page
/// loads and lookups, a sign-in check and a character lookup. paizo.com's WebObjects servers get one call at a
/// time, in the order they were asked for, each a short pause after the one before finished.
@MainActor
public final class PaizoCallQueue {
    /// The pause between one call's end and the next call, as in Chronicle Keeper.
    public static let standardPause: Duration = .milliseconds(500)

    private let pause: Duration
    private let clock: PaizoClock
    private var isBusy = false
    private var waiting: [CheckedContinuation<Void, Never>] = []
    private var lastFinished: ContinuousClock.Instant?

    public init(pause: Duration = PaizoCallQueue.standardPause, clock: PaizoClock = .system) {
        self.pause = pause
        self.clock = clock
    }

    /// Runs one call to paizo.com when its turn comes: after the calls asked for before it, and the pause.
    public func run<Value>(_ call: @MainActor () async throws -> Value) async rethrows -> Value {
        await enter()
        defer { leave() }
        return try await call()
    }

    /// Waits for the calls ahead to finish, then for what is left of the pause after the last of them.
    private func enter() async {
        if isBusy {
            await withCheckedContinuation { waiting.append($0) }
        } else {
            isBusy = true
        }
        guard let lastFinished else { return }
        let left = lastFinished + pause - clock.now()
        if left > .zero { await clock.sleep(left) }
    }

    /// Notes when the call finished, and lets the next one in.
    private func leave() {
        lastFinished = clock.now()
        if waiting.isEmpty {
            isBusy = false
        } else {
            waiting.removeFirst().resume()
        }
    }
}
