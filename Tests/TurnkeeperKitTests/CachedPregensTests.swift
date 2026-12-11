import Foundation
import Testing
@testable import TurnkeeperKit

/// Counts how often each pregen and its levels are looked up, to show a cache builds each once.
private final class CountingPregens: PregenSource, @unchecked Sendable {
    private let lock = NSLock()
    private var counts: [String: Int] = [:]

    func lookups(_ name: String) -> Int { lock.withLock { counts[name] ?? 0 } }

    func levels(of key: String) -> [Int] {
        lock.withLock { counts["levels \(key)", default: 0] += 1 }
        return FakePregens().levels(of: key)
    }

    func pregen(_ key: String, level: Int) -> Pregen? {
        lock.withLock { counts[key, default: 0] += 1 }
        return FakePregens().pregen(key, level: level)
    }
}

@Suite("Table Buddies: cached pregens")
struct CachedPregensTests {
    @Test("A second lookup of a pregen at a level reuses the sheet built the first time; another level is built")
    func reuses() {
        let counting = CountingPregens()
        let cached = CachedPregens(counting)
        #expect(cached.pregen("ezren", level: 3)?.sheet.defenses.armorClass == 3)
        #expect(cached.pregen("ezren", level: 3) == FakePregens().pregen("ezren", level: 3))
        #expect(counting.lookups("ezren") == 1)
        #expect(cached.pregen("ezren", level: 5)?.level == 5)
        #expect(counting.lookups("ezren") == 2)
    }

    @Test("A missing pregen and a pregen's levels are looked up once too")
    func missingAndLevels() {
        let counting = CountingPregens()
        let cached = CachedPregens(counting)
        #expect(cached.pregen("nobody", level: 1) == nil)
        #expect(cached.pregen("nobody", level: 1) == nil)
        #expect(counting.lookups("nobody") == 1)
        #expect(cached.levels(of: "ezren") == [1, 3, 5])
        #expect(cached.levels(of: "ezren") == [1, 3, 5])
        #expect(counting.lookups("levels ezren") == 1)
    }

    @Test("A session's table dressed twice from the cache builds its Table Buddy's sheet once")
    func sessionTable() {
        var library = Library()
        let campaign = Campaign(name: "Society", game: .pathfinder)
        library.save(campaign)
        var session = OrgPlaySession(campaignID: campaign.id, scenarioID: UUID(), day: "2026-12-10")
        library.save(session)
        let counting = CountingPregens()
        let cached = CachedPregens(counting)
        library.seatTableBuddy("ezren", from: cached, in: &session)
        let first = library.table(for: session).dressingTableBuddySeats(from: cached)
        let second = library.table(for: session).dressingTableBuddySeats(from: cached)
        #expect(first.members.first?.sheet != nil && first.members.map(\.sheet) == second.members.map(\.sheet))
        #expect(counting.lookups("ezren") == 1)
    }
}
