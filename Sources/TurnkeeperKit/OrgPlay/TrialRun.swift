import Foundation

// A trial run: a fight of a Society scenario run for no session, during prep (R14.25).

public extension Scenario {
    /// The ID of the stand-in table a trial run of this scenario uses: the same every time and on every device, so
    /// a trial fight finds its table again when it is resumed.
    var trialTableID: UUID { UUID(seed: "trial run table \(id.uuidString)") }
}

public extension Library {
    /// How many stand-in characters a trial run seats.
    static let trialTableSize = 4

    /// The name of a trial run's stand-in.
    static func trialStandInName(number: Int) -> String { "Character \(number)" }

    /// A trial run's stand-in table: four characters at the scenario's lowest level, else 1. It lives in memory
    /// only and is never saved; it is the same table each time, so the board sees one table.
    func trialTable(for scenario: Scenario) -> Party {
        let level = ChallengePoints.lowestLevel(in: scenario.levelRange) ?? 1
        let members = (1...Self.trialTableSize).map { number in
            var member = PartyMember(name: Self.trialStandInName(number: number))
            member.id = UUID(seed: "trial run member \(number) \(scenario.id.uuidString)")
            return member
        }
        var table = Party(campaignID: scenario.campaignID, name: "Trial run", level: level, members: members)
        table.id = scenario.trialTableID
        table.seating = members.map(\.id)
        table.modifiedAt = .distantPast
        return table
    }

    /// The trial table with this ID, of a live Society scenario; nil for any other ID.
    func trialTable(_ id: UUID?) -> Party? {
        trialTable(id, in: trialTableIndex)
    }

    /// The trial table with this ID, found through an index built from these scenarios, which callers that look
    /// often keep (see `TrialTableIndex`).
    func trialTable(_ id: UUID?, in index: TrialTableIndex) -> Party? {
        guard let id, let scenarioID = index.scenarioIDsByTrialTableID[id] else { return nil }
        return scenarios.first { $0.id == scenarioID && !$0.isDeleted && isSociety($0.campaignID) }
            .map(trialTable(for:))
    }

    /// Whether a table is a trial run's, which is never saved.
    func isTrialTable(_ id: UUID) -> Bool {
        trialTableIndex.isTrialTable(id)
    }

    /// Every scenario by its trial table's ID, deleted ones too.
    var trialTableIndex: TrialTableIndex { TrialTableIndex(scenarios) }

    /// A session's own unfinished fight of an encounter at a difficulty, which Run goes back to for its table.
    func unfinishedFight(encounterID: UUID, variantLabel: String, of session: OrgPlaySession) -> CombatSession? {
        fights(of: session).inProgress.first { $0.encounterID == encounterID && $0.variantLabel == variantLabel }
    }

    /// The unfinished fight of an encounter a trial run takes up, the newest: one of the event's Other fights, run
    /// with the trial table or with a table from before sessions, which no Society page offers anymore, so closing
    /// the board never strands it. A session's fight is never taken up by a trial run. A nil difficulty takes any.
    func unfinishedTrialFight(encounterID: UUID, variantLabel: String?, table: Party) -> CombatSession? {
        otherFights(in: table.campaignID).first { fight in
            !fight.isFinished && fight.encounterID == encounterID
                && (variantLabel == nil || fight.variantLabel == variantLabel)
        }
    }

    /// The table of the scenario's session still being played whose unfinished fight of an encounter is the newest:
    /// where the encounter's page starts, so Resume finds that fight even when Run for would start on another
    /// session. A fight of a session the GM is done playing is left out: Done Playing doesn't end fights, and the
    /// next slot's GM must not land in it. Nil when no such session has one.
    func sessionTableID(resuming encounterID: UUID, in scenario: Scenario) -> UUID? {
        let playing = orgPlaySessions(of: scenario).filter { $0.step == .playing }
        let openFights = playing.flatMap { session in
            fights(of: session).inProgress.filter { $0.encounterID == encounterID }.map { (session, $0) }
        }
        return openFights.max { $0.1.modifiedAt < $1.1.modifiedAt }?.0.tableID
    }
}

/// Which scenario each trial table belongs to, by the table's ID. Built once for a list of scenarios, deleted ones
/// included, so looking up a table doesn't seed a trial table ID for every scenario each time.
public struct TrialTableIndex: Sendable {
    public private(set) var scenarioIDsByTrialTableID: [UUID: UUID] = [:]

    public init(_ scenarios: [Scenario] = []) {
        for scenario in scenarios { scenarioIDsByTrialTableID[scenario.trialTableID] = scenario.id }
    }

    /// Whether a table is a trial run's.
    public func isTrialTable(_ id: UUID) -> Bool {
        scenarioIDsByTrialTableID[id] != nil
    }
}
