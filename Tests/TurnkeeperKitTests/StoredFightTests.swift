import Foundation
import Testing
@testable import TurnkeeperKit

/// Fights, plans and runs as Turnkeeper 2.5.0 wrote them, byte for byte: each reads, and is written the same again.
/// A difference would make every device send its records again, or lose what it can't read.
/// The fixture was written by the release itself (tag v2.5.0), from made-up fights. Never write it again with newer
/// code: then it would prove nothing.
struct StoredFightTests {
    private struct Stored: Decodable, Sendable, CustomTestStringConvertible {
        var name: String
        var type: String
        var json: String
        var digest: String

        var testDescription: String { name }
    }

    private static let stored: [Stored] = {
        guard let url = Bundle.module.url(forResource: "stored-fights-2.5.0", withExtension: "json",
                                          subdirectory: "Fixtures"),
              let data = try? Data(contentsOf: url) else { return [] }
        return (try? JSONDecoder().decode([Stored].self, from: data)) ?? []
    }()

    @Test("The fixture holds a fight, and a plan of every kind of subsystem")
    func fixtureIsComplete() {
        #expect(Self.stored.count == 4 + SubsystemKind.allCases.count)
        #expect(Set(Self.stored.map(\.type)) == ["Encounter", "CombatSession"])
    }

    @Test("A record from 2.5.0 is written again byte for byte, with the same digest", arguments: stored)
    private func unchanged(_ stored: Stored) throws {
        switch stored.type {
        case "Encounter": try expectUnchanged(Encounter.self, stored)
        default: try expectUnchanged(CombatSession.self, stored)
        }
    }

    private func expectUnchanged<Record: LibraryRecord>(_ type: Record.Type, _ stored: Stored) throws {
        let record = try JSONDecoder().decode(type, from: Data(stored.json.utf8))
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        #expect(try encoder.encode(record) == Data(stored.json.utf8))
        #expect(try record.contentDigest() == stored.digest)
    }
}
