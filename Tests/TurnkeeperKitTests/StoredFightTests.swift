import Foundation
import Testing
@testable import TurnkeeperKit

/// Fights, plans and runs as released builds of Turnkeeper wrote them, byte for byte: each reads, and is written the
/// same again. A difference would make every device send its records again, or lose what it can't read.
/// Each fixture was written by its own version (2.5.0: tag v2.5.0; 2.6.0: build 1417), from made-up fights. Never write
/// one again with newer code: then it would prove nothing. A new version with new fields gets a fixture of its own.
struct StoredFightTests {
    private struct Stored: Decodable, Sendable, CustomTestStringConvertible {
        var name: String
        var type: String
        var json: String
        var digest: String

        var testDescription: String { name }
    }

    private static let versions = ["2.5.0", "2.6.0"]

    private static func stored(by version: String) -> [Stored] {
        guard let url = Bundle.module.url(forResource: "stored-fights-\(version)", withExtension: "json",
                                          subdirectory: "Fixtures"),
              let data = try? Data(contentsOf: url) else { return [] }
        return (try? JSONDecoder().decode([Stored].self, from: data)) ?? []
    }

    /// The kinds of subsystem are named here, not counted from the code: one that comes later isn't in these versions.
    @Test("A version's fixture holds its fights, and a plan of every kind of subsystem it had", arguments: versions)
    func fixtureIsComplete(_ version: String) {
        let kinds = ["victoryPoints", "chase", "influence", "infiltration", "research"]
        #expect(Self.stored(by: version).map(\.name).sorted() == (kinds.map { "A new plan: \($0)" } + [
            "A planned fight", "A running fight", "Every field of a plan", "Every field of a run"
        ]).sorted())
    }

    @Test("2.6.0's fixture has what that version added: a creature's own name")
    func holdsCreatureNames() {
        #expect(Self.stored(by: "2.6.0").contains { $0.json.contains(#""ownName":"Grisk""#) })
    }

    @Test("A released version's record is written again byte for byte, with the same digest",
          arguments: versions.flatMap(stored))
    private func unchanged(_ stored: Stored) throws {
        switch stored.type {
        case "Encounter": try expectUnchanged(Encounter.self, stored)
        default: try expectUnchanged(CombatSession.self, stored)
        }
    }

    /// Encodes as the library's file and the sync do (`LibraryFile`, `CampaignSync`).
    private func expectUnchanged<Record: LibraryRecord>(_ type: Record.Type, _ stored: Stored) throws {
        let record = try JSONDecoder().decode(type, from: Data(stored.json.utf8))
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        #expect(try encoder.encode(record) == Data(stored.json.utf8))
        #expect(try record.contentDigest() == stored.digest)
    }
}
