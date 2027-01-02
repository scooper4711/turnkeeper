import Bestiary
import FightRules
import Foundation
import Testing
@testable import TurnkeeperKit

/// Grisk, a Bandit with a name of its own, beside two Bandits without one.
@Suite("Creatures with a name of their own (#73)")
struct CreatureNameTests {
    private var encounter = Encounter(scenarioID: UUID(), name: "Docks")
    private var slots: [EncounterSlot] { encounter.variant("Base").slots }

    init() {
        var variant = EncounterVariant(label: "Base")
        var bandits = EncounterSlot(creatureKey: "bandit")
        bandits.count = 2
        variant.slots = [EncounterSlot(creatureKey: "bandit"), bandits]
        encounter.setVariant(variant)
    }

    private mutating func edit(_ change: (inout EncounterVariant) -> Void) {
        var variant = encounter.variant("Base")
        change(&variant)
        encounter.setVariant(variant)
    }

    private func names(of variant: EncounterVariant) -> [String] {
        CombatSetup.state(for: variant, party: nil) { key in
            BestiaryIndexEntry(creature: Creature(key: key, name: key.capitalized, game: .pathfinder))
        }.combatants.map(\.name)
    }

    // MARK: In a fight

    @Test("A fight uses the name, and numbers the others without it")
    mutating func fight() {
        #expect(names(of: encounter.variant("Base")) == ["Bandit 1", "Bandit 2", "Bandit 3"])
        edit { $0.slots[0].rename(to: "Grisk") }
        #expect(names(of: encounter.variant("Base")) == ["Grisk", "Bandit 1", "Bandit 2"])
        edit { $0.slots[1].rename(to: "Dock Hand") }
        #expect(names(of: encounter.variant("Base")) == ["Grisk", "Dock Hand 1", "Dock Hand 2"])
    }

    @Test("The battle card gives both names of a creature that isn't called what its stat block is", arguments: [
        ("Grisk", "Grisk · Bandit"), ("Grisk 2", "Grisk 2 · Bandit"), ("Bandit Chief", "Bandit Chief · Bandit"),
        ("Bandit", nil), ("Bandit 2", nil)
    ])
    func bothNames(name: String, expected: String?) {
        #expect(Combatant(kind: .creature, name: name).namedStatBlock("Bandit") == expected)
        #expect(Combatant(kind: .playerCharacter, name: name).namedStatBlock("Bandit") == nil)
    }

    // MARK: In the plan

    @Test("A blank name is never stored: it leaves the encounter as it was", arguments: ["", "  ", "\n"])
    mutating func blank(name: String) throws {
        let (digest, format) = (try encounter.contentDigest(), StoredFormat.required(for: encounter))
        edit { $0.slots[0].rename(to: name) }
        #expect(slots[0].ownName == nil)
        #expect(try encounter.contentDigest() == digest && StoredFormat.required(for: encounter) == format)
        edit { $0.slots[0].rename(to: " Grisk ") }
        #expect(slots[0].ownName == "Grisk")
        edit { $0.slots[0].rename(to: name) }
        #expect(try encounter.contentDigest() == digest && StoredFormat.required(for: encounter) == format)
    }

    @Test("Adding the creature again doesn't join a stack with a name")
    mutating func addingAgain() {
        edit {
            $0.slots = [$0.slots[0]]
            $0.slots[0].rename(to: "Grisk")
            $0.addCreature("bandit")
            $0.addCreature("bandit")
        }
        #expect(slots.map(\.ownName) == ["Grisk", nil] && slots.map(\.count) == [1, 2])
    }

    @Test("A copied difficulty and a copied scenario keep the names")
    mutating func copies() throws {
        edit { $0.slots[0].rename(to: "Grisk") }
        encounter.copyVariant(from: "Base", to: "Harder")
        #expect(encounter.variant("Harder").slots.map(\.ownName) == ["Grisk", nil])

        var library = Library()
        let (event, home) = (Campaign(name: "Event", game: .pathfinder), Campaign(name: "Home", game: .pathfinder))
        library.save(event)
        library.save(home)
        let scenario = Scenario(campaignID: event.id, name: "#7-03", variantLabels: ["Base", "Harder"])
        library.save(scenario)
        encounter.scenarioID = scenario.id
        library.save(encounter)
        library.copyScenario(scenario.id, to: home.id)
        let copy = try #require(library.encounters.first { $0.id != encounter.id })
        #expect(copy.variants.map { $0.slots.map(\.ownName) } == [["Grisk", nil], ["Grisk", nil]])
    }

    // MARK: Stored

    /// An encounter as 2.5.0 wrote it, with sorted keys.
    private static let savedBefore = #"{"id":"5A1C3A2E-0000-4000-8000-000000000001","location":"","modifiedAt":0,"#
        + #""name":"Docks","notes":"","scenarioID":"5A1C3A2E-0000-4000-8000-000000000002","sortIndex":0,"variants":["#
        + #"{"events":[],"label":"Base","slots":[{"conditions":[],"count":2,"creatureKey":"bandit","#
        + #""id":"5A1C3A2E-0000-4000-8000-000000000003","side":"enemy","startsOnBench":false,"template":"normal","#
        + #""temporaryHitPoints":0}]}]}"#

    @Test("An encounter without names is written as versions from before them wrote it")
    func unchangedBytes() throws {
        let saved = Data(Self.savedBefore.utf8)
        let encounter = try JSONDecoder().decode(Encounter.self, from: saved)
        #expect(encounter.variants[0].slots[0].ownName == nil)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        #expect(String(bytes: try encoder.encode(encounter), encoding: .utf8) == Self.savedBefore)
    }

    @Test("Only an encounter with a name needs format 8, and its name comes back")
    mutating func format() throws {
        var library = Library()
        library.save(encounter)
        #expect(StoredFormat.required(for: library) == 2)
        edit { $0.slots[0].rename(to: "Grisk") }
        library.save(encounter)
        library.save(Encounter(scenarioID: UUID(), name: "Another"))
        #expect(library.encounters.map(StoredFormat.required(for:)) == [8, 2])
        #expect(StoredFormat.required(for: library) == 8)
        #expect(LibraryPackage(library: library, bestiaryRevision: "1").format == 7)

        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = LibraryFile(url: folder.appendingPathComponent("library.json"))
        try file.save(library)
        #expect(try file.load() == library)
    }
}
