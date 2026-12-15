import Foundation
import Observation
import TurnkeeperKit

/// The lookups of the numbers typed in the app (R14.30): where each pair of numbers stands, for the rows that
/// show them. A pair is looked up once, a short pause after it was last typed, whichever rows show it; a pair
/// that wasn't looked up is asked for again when it is typed again. Nothing is stored: it lasts as long as the app.
@MainActor
@Observable
public final class CharacterLookups {
    /// The pause in typing after which complete numbers are looked up.
    public static let typingPause: Duration = .milliseconds(800)

    public private(set) var states: [CharacterNumbers: CharacterLookupState] = [:]
    @ObservationIgnored private let client: any CharacterLookingUp
    @ObservationIgnored private let pause: Duration
    /// The pause each row waits out before its numbers are looked up; typing in the row again cancels it.
    @ObservationIgnored private var waiting: [AnyHashable: Task<Void, Never>] = [:]
    /// The lookups under way.
    @ObservationIgnored private var running: [CharacterNumbers: Task<Void, Never>] = [:]

    public init(client: any CharacterLookingUp, pause: Duration = CharacterLookups.typingPause) {
        self.client = client
        self.pause = pause
    }

    /// Where the lookup of a row's numbers stands; nil for numbers not complete or never looked up.
    public func state(of numbers: CharacterNumbers?) -> CharacterLookupState? {
        numbers.flatMap { states[$0] }
    }

    /// A row's numbers were typed. Complete ones are looked up after the pause, unless the row's numbers change
    /// again first, a lookup of them is under way, or paizo.com has answered for them already.
    public func typed(_ numbers: CharacterNumbers?, in row: AnyHashable) {
        waiting.removeValue(forKey: row)?.cancel()
        guard let numbers, isWorthAsking(numbers) else { return }
        waiting[row] = Task { [weak self, pause] in
            try? await Task.sleep(for: pause)
            guard !Task.isCancelled else { return }
            self?.lookUp(numbers)
        }
    }

    /// Waits for the pauses and the lookups to end. For tests.
    func settle() async {
        for task in Array(waiting.values) { await task.value }
        while let task = running.values.first { await task.value }
    }

    private func isWorthAsking(_ numbers: CharacterNumbers) -> Bool {
        states[numbers]?.canBeAskedAgain ?? true
    }

    /// Starts a lookup, which runs to its end whatever is typed meanwhile: its answer is for its numbers.
    private func lookUp(_ numbers: CharacterNumbers) {
        guard isWorthAsking(numbers) else { return }
        states[numbers] = .looking
        running[numbers] = Task { [weak self, client] in
            let outcome = await client.lookUp(numbers) { problem in
                self?.states[numbers] = .tryingAgain(problem)
            }
            self?.states[numbers] = CharacterLookupState(outcome)
            self?.running[numbers] = nil
        }
    }
}
