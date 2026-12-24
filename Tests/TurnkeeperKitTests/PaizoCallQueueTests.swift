import Foundation
import Testing
@testable import TurnkeeperKit

/// A clock for tests: a wait only moves it on and is written down, so nothing really waits.
final class ManualPaizoClock: @unchecked Sendable {
    private let lock = NSLock()
    private var instant = ContinuousClock.now
    private var recorded: [Duration] = []

    /// The waits asked for, in order.
    var waits: [Duration] { lock.withLock { recorded } }

    var clock: PaizoClock {
        PaizoClock(now: { self.lock.withLock { self.instant } }, sleep: { self.advance(by: $0, recording: true) })
    }

    /// Time passing without a wait, as while a call is under way.
    func pass(_ duration: Duration) {
        advance(by: duration, recording: false)
    }

    private func advance(by duration: Duration, recording: Bool) {
        lock.withLock {
            instant += duration
            if recording { recorded.append(duration) }
        }
    }
}

private struct Stumble: Error {}

@MainActor
@Suite("paizo.com gets one call at a time, half a second apart (R13.15)")
struct PaizoCallQueueTests {
    @Test("The first call goes at once; the next waits out the pause since the one before finished")
    func pausesBetweenCalls() async {
        let time = ManualPaizoClock()
        let queue = PaizoCallQueue(clock: time.clock)
        #expect(await queue.run { 1 } == 1)
        #expect(time.waits.isEmpty)
        #expect(await queue.run { 2 } == 2)
        #expect(time.waits == [.milliseconds(500)])
    }

    @Test("Only what is left of the pause is waited, and nothing once it has passed")
    func waitsOnlyWhatIsLeft() async {
        let time = ManualPaizoClock()
        let queue = PaizoCallQueue(clock: time.clock)
        await queue.run {}
        time.pass(.milliseconds(200))
        await queue.run {}
        #expect(time.waits == [.milliseconds(300)])
        time.pass(.seconds(2))
        await queue.run {}
        #expect(time.waits == [.milliseconds(300)])
    }

    @Test("The pause counts from a call's end, however long the call took")
    func pauseCountsFromTheEnd() async {
        let time = ManualPaizoClock()
        let queue = PaizoCallQueue(clock: time.clock)
        await queue.run { time.pass(.seconds(3)) }
        await queue.run {}
        #expect(time.waits == [.milliseconds(500)])
    }

    @Test("Calls asked for together run one after the other, in the order asked")
    func oneAtATime() async {
        let queue = PaizoCallQueue(pause: .zero)
        var log: [String] = []
        let tasks = (1...3).map { number in
            Task { @MainActor in
                await queue.run {
                    log.append("start \(number)")
                    // Gives the others every chance to cut in.
                    for _ in 0..<5 { await Task.yield() }
                    log.append("end \(number)")
                }
            }
        }
        for task in tasks { await task.value }
        #expect(log == ["start 1", "end 1", "start 2", "end 2", "start 3", "end 3"])
    }

    @Test("A call that fails gives its turn up like any other, and its failure to the caller")
    func aFailedCallLeaves() async {
        let time = ManualPaizoClock()
        let queue = PaizoCallQueue(clock: time.clock)
        await #expect(throws: Stumble.self) { try await queue.run { throw Stumble() } }
        #expect(await queue.run { "next" } == "next")
        #expect(time.waits == [.milliseconds(500)])
    }

    @Test("Without a pause nothing waits")
    func unpaced() async {
        let time = ManualPaizoClock()
        let queue = PaizoCallQueue(pause: .zero, clock: time.clock)
        await queue.run {}
        await queue.run {}
        #expect(time.waits.isEmpty)
    }
}
