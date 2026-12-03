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

    /// Each stored enum's cases as of `StoredFormat.current`. A new case stops this compiling: raise
    /// `StoredFormat.current`, require it in `StoredFormat.required(for:)` of the records that use the case, then add
    /// the case here. Older builds then hold those records, or refuse the file, instead of dropping them.
    @Test("The stored enums have the cases of the current format")
    func storedCases() {
        #expect(StoredFormat.current == 3, "the switches below list format 3's cases")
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

// Exhaustive switches, with no default: a new stored case is a compile error here.
private extension StoredFormatTests {
    static func name(_ value: DegreeOfSuccess) -> String {
        switch value {
        case .criticalSuccess, .success, .failure, .criticalFailure: value.rawValue
        }
    }

    static func name(_ value: Ending) -> String {
        switch value {
        case .reachedEndPoint, .outOfPoints, .oppositionWon, .outOfRounds, .caught, .escaped, .infiltrated,
             .discovered: value.rawValue
        }
    }

    static func name(_ value: Fact.Kind) -> String {
        switch value {
        case .resistance, .weakness, .bias: value.rawValue
        }
    }

    static func name(_ value: ChaseSettings.Style) -> String {
        switch value {
        case .chaseDown, .runAway, .beatTheClock: value.rawValue
        }
    }

    static func name(_ value: SubsystemKind) -> String {
        switch value {
        case .victoryPoints, .chase, .influence, .infiltration, .research: value.rawValue
        }
    }

    static func name(_ value: ThreatLevel) -> String {
        switch value {
        case .trivial, .low, .moderate, .severe, .extreme: value.rawValue
        }
    }

    static func name(_ value: CombatPhase) -> String {
        switch value {
        case .setup, .active: value.rawValue
        }
    }

    static func name(_ value: CombatantKind) -> String {
        switch value {
        case .playerCharacter, .creature, .hazard: value.rawValue
        }
    }

    static func name(_ value: Side) -> String {
        switch value {
        case .enemy, .ally: value.rawValue
        }
    }

    static func name(_ value: PadPlace) -> String {
        switch value {
        case .ladder, .delaying, .bench: value.rawValue
        }
    }

    static func name(_ value: Magnet) -> String {
        switch value {
        case .red, .blue, .green, .gray: value.rawValue
        }
    }

    static func name(_ value: InfiltrationDetails.Role) -> String {
        switch value {
        case .obstacle, .complication, .opportunity: value.rawValue
        }
    }

    static func name(_ value: InfiltrationDetails.Scope) -> String {
        switch value {
        case .group, .individual: value.rawValue
        }
    }

    static func name(_ value: TrackRole) -> String {
        switch value {
        case .party, .opposition, .awareness: value.rawValue
        }
    }

    static func name(_ value: PointGauge.Warning) -> String {
        switch value {
        case .never, .whenLow, .whenNearlyFull: value.rawValue
        }
    }

    static func name(_ value: CharacterLink.Source) -> String {
        switch value {
        case .demiplane, .pregen: value.rawValue
        }
    }

    static func name(_ value: TurnAction) -> String {
        switch value {
        case .check: "check"
        case .automatic: "automatic"
        case .pass: "pass"
        case .discover: "discover"
        }
    }

    static func name(_ value: PointPlace) -> String {
        switch value {
        case .track: "track"
        case .target: "target"
        case .targetFor: "targetFor"
        }
    }

    static func name(_ value: EventTrigger) -> String {
        switch value {
        case .initiative: "initiative"
        case .startOfRound: "startOfRound"
        case .endOfRound: "endOfRound"
        case .turnStart: "turnStart"
        case .turnEnd: "turnEnd"
        case .endOfCombat: "endOfCombat"
        }
    }

    static func name(_ value: EventOccurrence) -> String {
        switch value {
        case .everyRound: "everyRound"
        case .onlyRound: "onlyRound"
        case .every: "every"
        }
    }
}
