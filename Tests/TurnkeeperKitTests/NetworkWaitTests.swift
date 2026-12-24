import Testing
@testable import TurnkeeperKit

/// The seconds of a wait, given one by one instead of by the clock.
@MainActor
private final class Seconds {
    private var waiting: [CheckedContinuation<Void, Never>] = []

    func next() async {
        await withCheckedContinuation { waiting.append($0) }
    }

    /// Lets this many seconds pass, for every wait that is counting.
    func pass(_ count: Int) async {
        for _ in 0..<count {
            await settle()
            let passed = waiting
            waiting = []
            passed.forEach { $0.resume() }
        }
        await settle()
    }

    /// Lets everything already started on the main actor run up to its next wait.
    private func settle() async {
        for _ in 0..<20 { await Task.yield() }
    }
}

/// An answer from the network that the test gives when it wants to.
@MainActor
private final class Answer {
    private var asked: CheckedContinuation<Bool, Never>?

    func value() async -> Bool {
        await withCheckedContinuation { asked = $0 }
    }

    func give(_ isFound: Bool) {
        asked?.resume(returning: isFound)
        asked = nil
    }
}

@Suite("Waiting for something on the local network")
@MainActor
struct NetworkWaitTests {
    private let seconds = Seconds()
    private let wait: NetworkWait

    init() {
        wait = NetworkWait { [seconds] in await seconds.next() }
    }

    @Test("It is too long after ten seconds, not before")
    func tooLongAfterTheLimit() async {
        wait.start()
        await seconds.pass(9)
        #expect(!wait.isTooLong)
        await seconds.pass(1)
        #expect(wait.isTooLong)
    }

    @Test("A table found in time ends the wait")
    func foundInTime() async {
        let answer = Answer()
        wait.start { await answer.value() }
        await seconds.pass(3)
        answer.give(true)
        await seconds.pass(20)
        #expect(!wait.isTooLong)
    }

    @Test("A table found late takes the warning away")
    func foundLate() async {
        let answer = Answer()
        wait.start { await answer.value() }
        await seconds.pass(10)
        #expect(wait.isTooLong)
        answer.give(true)
        await seconds.pass(1)
        #expect(!wait.isTooLong)
    }

    @Test("A search that ends without finding anything, as when the listener fails, leaves the wait going")
    func searchEndsWithNothing() async {
        let answer = Answer()
        wait.start { await answer.value() }
        await seconds.pass(3)
        answer.give(false)
        await seconds.pass(7)
        #expect(wait.isTooLong)
    }

    @Test("Stopping during the wait leaves nothing behind", arguments: [3, 9, 10])
    func stopped(after passed: Int) async {
        wait.start()
        await seconds.pass(passed)
        wait.stop()
        #expect(!wait.isTooLong)
        await seconds.pass(20)
        #expect(!wait.isTooLong)
    }

    @Test("Starting again counts from the beginning, and an answer to the first start doesn't end the second")
    func startedAgain() async {
        let old = Answer()
        wait.start { await old.value() }
        await seconds.pass(8)
        wait.start()
        await seconds.pass(5)
        old.give(true)
        await seconds.pass(4)
        #expect(!wait.isTooLong)
        await seconds.pass(1)
        #expect(wait.isTooLong)
    }

    @Test("Time while the system's question covers the app doesn't count")
    func pausedByTheSystem() async {
        wait.start()
        await seconds.pass(4)
        wait.isCounting = false
        await seconds.pass(30)
        #expect(!wait.isTooLong)
        wait.isCounting = true
        await seconds.pass(5)
        #expect(!wait.isTooLong)
        await seconds.pass(1)
        #expect(wait.isTooLong)
    }
}
