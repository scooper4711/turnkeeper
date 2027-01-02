import Bestiary
import FightRules
import Foundation
import Testing
@testable import TurnkeeperKit

@Suite("Stored format")
struct StoredFormatTests {
    @Test("A library needs the newest format any of its records needs")
    func libraryFormat() {
        var library = Library()
        #expect(StoredFormat.required(for: library) == 2)
        var encounter = Encounter(scenarioID: UUID(), name: "A. Docks")
        library.save(encounter)
        #expect(StoredFormat.required(for: library) == 2)
        let context = SessionContext(campaignID: UUID(), encounterID: encounter.id, variantLabel: "Base", name: "Run")
        var session = CombatSession(context: context, state: CombatState())
        session.subsystem = SubsystemRun(plan: SubsystemPlan.starting(.chase), participants: [])
        library.save(session)
        #expect(StoredFormat.required(for: library) == 3)
        encounter.subsystemKind = .chase
        #expect(StoredFormat.required(for: encounter) == 3)
    }

    @Test("library.json records its format and reads back")
    func fileRoundTrip() throws {
        let file = try temporaryFile()
        var library = Library()
        var encounter = Encounter(scenarioID: UUID(), name: "A. Docks")
        encounter.subsystemKind = .chase
        library.save(encounter)
        try file.save(library)
        #expect(try savedFormat(of: file) == 3)
        #expect(try file.load() == library)
    }

    @Test("A library.json from before formats were recorded reads as before")
    func fileWithoutFormat() throws {
        let file = try temporaryFile()
        let saved = #"{"campaigns":[{"id":"5A1C3A2E-0000-4000-8000-000000000003","name":"Old","game":"pf2e","#
            + #""modifiedAt":0}]}"#
        try Data(saved.utf8).write(to: file.url)
        #expect(try file.load().campaigns.map(\.name) == ["Old"])
    }

    @Test("A library.json in a later format isn't opened, and is left as it was")
    func newerFile() throws {
        let file = try temporaryFile()
        let saved = Data(#"{"campaigns":[{"unknown":true}],"format":\#(StoredFormat.current + 1)}"#.utf8)
        try saved.write(to: file.url)
        #expect(throws: LibraryFileError.newerFormat("library.json")) { try file.load() }
        #expect(try Data(contentsOf: file.url) == saved)
        #expect(LibraryFileError.newerFormat("library.json").errorDescription?.contains("Update Turnkeeper") == true)
    }

    @Test("A library.json that isn't JSON is reported, not replaced")
    func unreadableFile() throws {
        let file = try temporaryFile()
        try Data("not a library".utf8).write(to: file.url)
        #expect(throws: LibraryFileError.self) { try file.load() }
        let notLibrary = try temporaryFile()
        try Data(#"{"campaigns":"many"}"#.utf8).write(to: notLibrary.url)
        #expect(throws: LibraryFileError.self) { try notLibrary.load() }
    }

    /// Each stored enum's cases as of `StoredFormat.current`: every Codable enum in TurnkeeperKit and in tabletop-kit's
    /// Bestiary (records hold creatures, games and templates), so a kit bump that adds a case stops this compiling
    /// too. Then raise `StoredFormat.current`, require it in `StoredFormat.required(for:)` of the records that use the
    /// case, and add the case here. Older builds then hold those records, or refuse the file, instead of dropping them.
    @Test("The stored enums have the cases of the current format")
    func storedCases() {
        #expect(StoredFormat.current == 8, "the switches below list format 8's cases")
        #expect(DegreeOfSuccess.allCases.map(Self.name).count == 4)
        #expect(Ending.allCases.map(Self.name).count == 8)
        #expect(Fact.Kind.allCases.map(Self.name).count == 3)
        #expect(ChaseSettings.Style.allCases.map(Self.name).count == 3)
        #expect(SubsystemKind.allCases.map(Self.name).count == 5)
        #expect(ThreatLevel.allCases.map(Self.name).count == 5)
        let others: [String] = [CombatPhase.setup, .active].map(Self.name)
            + [CombatantKind.playerCharacter, .creature, .hazard].map(Self.name)
            + [Side.enemy, .ally].map(Self.name) + [PadPlace.ladder, .delaying, .bench].map(Self.name)
            + [Magnet.red, .blue, .green, .gray].map(Self.name)
            + [InfiltrationDetails.Role.obstacle, .complication, .opportunity].map(Self.name)
            + [InfiltrationDetails.Scope.group, .individual].map(Self.name)
            + [TrackRole.party, .opposition, .awareness].map(Self.name)
            + [PointGauge.Warning.never, .whenLow, .whenNearlyFull].map(Self.name)
            + [CharacterLink.Source.demiplane, .pregen].map(Self.name)
            + [TurnAction.check(.success), .automatic(points: 1), .pass, .discover(.success)].map(Self.name)
            + [PointPlace.track(UUID()), .target(UUID()), .targetFor(target: UUID(), participant: UUID())]
                .map(Self.name)
            + [EventTrigger.initiative(1), .startOfRound, .endOfRound, .turnStart(slotID: UUID()),
               .turnEnd(slotID: UUID()), .endOfCombat].map(Self.name)
            + [EventOccurrence.everyRound, .onlyRound(1), .every(interval: 2, start: 1)].map(Self.name)
        #expect(!others.isEmpty)
    }

    @Test("The kit's stored enums have the cases of the current format")
    func storedKitCases() {
        let fromKit: [String] = [Game.pathfinder, .starfinder].map(Self.name)
            + [CreatureTemplate.weak, .normal, .elite].map(Self.name)
            + [TurnMoment.startOfTurn, .endOfTurn].map(Self.name)
            + [CreatureKind.creature, .hazard, .character].map(Self.name)
            + [ActionCost.none, .one, .two, .three, .free, .reaction].map(Self.name)
            + [AbilitySection.interaction, .defensive, .offensive].map(Self.name)
            + [Attribute.strength, .dexterity, .constitution, .intelligence, .wisdom, .charisma].map(Self.name)
            + [ModifierType.status, .circumstance, .item, .untyped].map(Self.name)
            + [SpellRank.Kind.ranked, .cantrips, .constant].map(Self.name)
        #expect(!fromKit.isEmpty)
    }

    // MARK: Helpers

    private func temporaryFile() throws -> LibraryFile {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return LibraryFile(url: folder.appendingPathComponent("library.json"))
    }

    private func savedFormat(of file: LibraryFile) throws -> Int64? {
        let object = try JSONSerialization.jsonObject(with: Data(contentsOf: file.url)) as? [String: Any]
        return object?["format"] as? Int64
    }
}
