import Foundation
import Testing
@testable import PaizoReporting
@testable import TurnkeeperKit

/// A stand-in for paizo.com's lookups: answers from a list, and can hold an answer back until the test lets it go.
@MainActor
private final class ScriptedLookup: CharacterLookingUp {
    var outcomes: [CharacterLookupOutcome] = [LookupSite.found]
    /// Told to the row before each answer, as when a lookup is tried again.
    var problems: [CharacterLookupProblem] = []
    private(set) var asked: [CharacterNumbers] = []
    private var held: CheckedContinuation<Void, Never>?
    var holds = false

    func lookUp(_ numbers: CharacterNumbers,
                onRetry: @escaping @MainActor (CharacterLookupProblem) -> Void) async -> CharacterLookupOutcome {
        asked.append(numbers)
        problems.forEach(onRetry)
        if holds { await withCheckedContinuation { held = $0 } }
        return outcomes.count > 1 ? outcomes.removeFirst() : outcomes[0]
    }

    func letGo() {
        held?.resume()
        held = nil
    }
}

@MainActor
@Suite("The numbers typed in the app are looked up once, a pause after typing (R14.30.1)")
struct CharacterLookupsTests {
    private let client = ScriptedLookup()

    private func lookups(pause: Duration = .zero) -> CharacterLookups {
        CharacterLookups(client: client, pause: pause)
    }

    @Test("Complete numbers are looked up by themselves, and the row can read the answer")
    func looksUp() async throws {
        let lookups = lookups()
        let numbers = try LookupSite.numbers()
        #expect(lookups.state(of: numbers) == nil && lookups.state(of: nil) == nil)
        lookups.typed(numbers, in: "row")
        await lookups.settle()
        #expect(lookups.state(of: numbers) == .answered(.found(PaizoCharacter(name: "PF Coop 359", factionCode: "VS",
                                                                              type: "PFS(2ed)"))))
        #expect(client.asked == [numbers])
    }

    @Test("Numbers still being typed are not looked up")
    func incomplete() async {
        let lookups = lookups()
        lookups.typed(nil, in: "row")
        await lookups.settle()
        #expect(client.asked.isEmpty && lookups.states.isEmpty)
    }

    @Test("Typing on within the pause looks up only what stands at its end")
    func waitsForAPauseInTyping() async throws {
        let lookups = lookups(pause: .milliseconds(40))
        lookups.typed(try LookupSite.numbers("2003"), in: "row")
        lookups.typed(nil, in: "row")
        lookups.typed(try LookupSite.numbers("2004"), in: "row")
        await lookups.settle()
        #expect(client.asked == [try LookupSite.numbers("2004")])
        #expect(CharacterLookups.typingPause == .milliseconds(800))
    }

    @Test("The spinner shows while it runs, and the note while it is tried again")
    func progress() async throws {
        let lookups = lookups()
        let numbers = try LookupSite.numbers()
        client.holds = true
        lookups.typed(numbers, in: "row")
        while client.asked.isEmpty { await Task.yield() }
        #expect(lookups.state(of: numbers) == .looking)
        client.letGo()
        await lookups.settle()
        client.problems = [.offline]
        client.outcomes = [.notLookedUp(.offline)]
        let other = try LookupSite.numbers("2004")
        lookups.typed(other, in: "row")
        while client.asked.count < 2 { await Task.yield() }
        #expect(lookups.state(of: other) == .tryingAgain(.offline))
        client.letGo()
        await lookups.settle()
        #expect(lookups.state(of: other) == .notLookedUp(.offline))
    }

    @Test("Two rows with the same numbers share one lookup, and an answer is never asked for again")
    func sharedAndKept() async throws {
        let lookups = lookups()
        let numbers = try LookupSite.numbers()
        lookups.typed(numbers, in: "seat")
        lookups.typed(numbers, in: "card")
        await lookups.settle()
        lookups.typed(numbers, in: "card")
        await lookups.settle()
        #expect(client.asked == [numbers])
    }

    @Test("A lookup under way runs to its end when its row's numbers change")
    func runsToItsEnd() async throws {
        let lookups = lookups()
        let numbers = try LookupSite.numbers()
        client.holds = true
        lookups.typed(numbers, in: "row")
        while client.asked.isEmpty { await Task.yield() }
        lookups.typed(nil, in: "row")
        client.letGo()
        await lookups.settle()
        #expect(lookups.state(of: numbers)?.found?.name == "PF Coop 359")
    }

    @Test("Numbers that weren't looked up are asked for again when they are typed again")
    func asksAgain() async throws {
        let lookups = lookups()
        let numbers = try LookupSite.numbers()
        client.outcomes = [.notLookedUp(.offline), LookupSite.found]
        lookups.typed(numbers, in: "row")
        await lookups.settle()
        #expect(lookups.state(of: numbers) == .notLookedUp(.offline))
        lookups.typed(numbers, in: "row")
        await lookups.settle()
        #expect(lookups.state(of: numbers)?.found != nil && client.asked.count == 2)
    }
}
