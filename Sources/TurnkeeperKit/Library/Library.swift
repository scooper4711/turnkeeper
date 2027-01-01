import Foundation

/// Everything the GM has planned and every saved fight. Records are never removed, only marked deleted,
/// so merges with another device can carry deletions across.
public struct Library: Codable, Sendable, Hashable {
    public var campaigns: [Campaign] = []
    public var parties: [Party] = []
    public var scenarios: [Scenario] = []
    public var encounters: [Encounter] = []
    public var sessions: [CombatSession] = []
    public var customCreatures: [CustomCreature] = []
    public var customArt: [CustomArt] = []
    public var handouts: [Handout] = []
    public var creatureNotes: [CreatureNote] = []
    /// The sessions reported to Paizo.
    public var reports: [SessionReport] = []
    /// The Society sessions played (R14), not to be confused with fights (`sessions`).
    public var orgPlaySessions: [OrgPlaySession] = []
    /// The people seated at Society sessions, the UI's People.
    public var orgPlayPlayers: [OrgPlayPlayer] = []
    /// The sessions' kept reporting forms (R14.28).
    public var orgPlayForms: [OrgPlayForm] = []
    /// The GM's own order of the campaigns, one record per game. No exported file has it, and no import changes it.
    public var campaignOrders: [CampaignOrder] = []

    public init() {}

    private enum CodingKeys: String, CodingKey {
        case campaigns, parties, scenarios, encounters, sessions, customCreatures, customArt, handouts, creatureNotes
        case reports, orgPlaySessions, orgPlayPlayers, orgPlayForms, campaignOrders
    }

    /// Reads each kind of record leniently: a kind missing from an older library reads as empty, and a
    /// record that can't be read is skipped rather than losing the whole library.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        campaigns = try container.lossyArray(forKey: .campaigns)
        parties = try container.lossyArray(forKey: .parties)
        scenarios = try container.lossyArray(forKey: .scenarios)
        encounters = try container.lossyArray(forKey: .encounters)
        sessions = try container.lossyArray(forKey: .sessions)
        customCreatures = try container.lossyArray(forKey: .customCreatures)
        customArt = try container.lossyArray(forKey: .customArt)
        handouts = try container.lossyArray(forKey: .handouts)
        creatureNotes = try container.lossyArray(forKey: .creatureNotes)
        reports = try container.lossyArray(forKey: .reports)
        orgPlaySessions = try container.lossyArray(forKey: .orgPlaySessions)
        orgPlayPlayers = try container.lossyArray(forKey: .orgPlayPlayers)
        orgPlayForms = try container.lossyArray(forKey: .orgPlayForms)
        campaignOrders = try container.lossyArray(forKey: .campaignOrders)
    }

    /// Sessions, people, kept forms and orders are left out while there are none, so such a library is written as
    /// before them.
    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(campaigns, forKey: .campaigns)
        try container.encode(parties, forKey: .parties)
        try container.encode(scenarios, forKey: .scenarios)
        try container.encode(encounters, forKey: .encounters)
        try container.encode(sessions, forKey: .sessions)
        try container.encode(customCreatures, forKey: .customCreatures)
        try container.encode(customArt, forKey: .customArt)
        try container.encode(handouts, forKey: .handouts)
        try container.encode(creatureNotes, forKey: .creatureNotes)
        try container.encode(reports, forKey: .reports)
        if !orgPlaySessions.isEmpty { try container.encode(orgPlaySessions, forKey: .orgPlaySessions) }
        if !orgPlayPlayers.isEmpty { try container.encode(orgPlayPlayers, forKey: .orgPlayPlayers) }
        if !orgPlayForms.isEmpty { try container.encode(orgPlayForms, forKey: .orgPlayForms) }
        if !campaignOrders.isEmpty { try container.encode(campaignOrders, forKey: .campaignOrders) }
    }

    // MARK: Queries (deleted records left out)

    /// The campaign with this ID while it is still active, else the first active one.
    public func activeCampaign(preferring id: UUID?) -> Campaign? {
        activeCampaigns.first { $0.id == id } ?? activeCampaigns.first
    }

    public func parties(in campaignID: UUID) -> [Party] {
        parties.filter { $0.campaignID == campaignID && !$0.isDeleted }.sorted { $0.name < $1.name }
    }

    public func scenarios(in campaignID: UUID) -> [Scenario] {
        scenarios.filter { $0.campaignID == campaignID && !$0.isDeleted }
            .sorted { ($0.sortIndex, $0.name) < ($1.sortIndex, $1.name) }
    }

    public func encounters(in scenarioID: UUID) -> [Encounter] {
        encounters.filter { $0.scenarioID == scenarioID && !$0.isDeleted }
            .sorted { ($0.sortIndex, $0.name) < ($1.sortIndex, $1.name) }
    }

    /// The fight or subsystem for an encounter at a difficulty that hasn't ended, newest first if there are
    /// several. One from before the encounter changed its type is passed over.
    /// The research of an encounter that is open at another difficulty, for Run to offer instead of starting anew:
    /// research is kept for months, and the GM rarely means a second one.
    public func researchInProgress(encounterID: UUID, otherThan variantLabel: String) -> CombatSession? {
        sessions.filter {
            $0.encounterID == encounterID && $0.variantLabel != variantLabel && !$0.isDeleted && !$0.isFinished
                && $0.subsystem?.plan.kind == .research
        }
        .max { $0.modifiedAt < $1.modifiedAt }
    }

    public func unfinishedSession(encounterID: UUID, variantLabel: String) -> CombatSession? {
        let encounter = encounters.first { $0.id == encounterID }
        return sessions.filter { $0.encounterID == encounterID && $0.variantLabel == variantLabel }
            .filter { !$0.isDeleted && !$0.isFinished && encounter?.matches($0) != false }
            .max { $0.modifiedAt < $1.modifiedAt }
    }

    /// The difficulty of the scenario's most recent fight, else the one older versions saved on the scenario.
    public func lastRunVariantLabel(in scenario: Scenario) -> String {
        let encounterIDs = Set(encounters(in: scenario.id).map(\.id))
        let latest = sessions.filter { encounterIDs.contains($0.encounterID) && !$0.isDeleted }
            .max { $0.modifiedAt < $1.modifiedAt }
        return latest?.variantLabel ?? scenario.lastVariantLabel
    }

    /// The custom creature with a key, if it hasn't been deleted.
    public func customCreature(key: String) -> CustomCreature? {
        customCreatures.first { $0.key == key && !$0.isDeleted }
    }

    /// The pasted art for a creature, the newest when both devices pasted some.
    public func customArt(for subject: String) -> CustomArt? {
        customArt.filter { $0.subject == subject && !$0.isDeleted }.max { $0.modifiedAt < $1.modifiedAt }
    }

    /// The image files that live art and handout records point to.
    public var liveImageFileNames: Set<String> { liveArtFileNames.union(liveHandoutFileNames) }

    /// The image files of live custom art, which the shared library keeps once the app has moved in.
    public var liveArtFileNames: Set<String> { Set(customArt.filter { !$0.isDeleted }.map(\.fileName)) }

    /// The image files of live handouts, which stay in the app's own `ArtStore`.
    public var liveHandoutFileNames: Set<String> {
        Set(handouts.filter { !$0.isDeleted && $0.hasImage }.map(\.fileName))
    }

    /// The note about a creature in a scenario, or an empty one ready to write.
    public func creatureNote(scenarioID: UUID, subject: String) -> CreatureNote {
        creatureNotes.first { $0.scenarioID == scenarioID && $0.subject == subject && !$0.isDeleted }
            ?? CreatureNote(scenarioID: scenarioID, subject: subject)
    }

    public func handouts(in scenarioID: UUID) -> [Handout] {
        handouts.filter { $0.scenarioID == scenarioID && !$0.isDeleted }.sorted { $0.name < $1.name }
    }

    /// Every custom creature, those made for the scenario first, then the campaign's, then by name (R4.1).
    public func customCreaturesListed(campaignID: UUID?, scenarioID: UUID? = nil) -> [CustomCreature] {
        func rank(_ custom: CustomCreature) -> Int {
            if scenarioID != nil && custom.scenarioID == scenarioID { return 0 }
            return campaignID != nil && custom.campaignID == campaignID ? 1 : 2
        }
        return customCreatures.filter { !$0.isDeleted }
            .sorted { (rank($0), $0.creature.name) < (rank($1), $1.creature.name) }
    }

    public func sessions(in campaignID: UUID) -> [CombatSession] {
        sessions.filter { $0.campaignID == campaignID && !$0.isDeleted }.sorted { $0.modifiedAt > $1.modifiedAt }
    }

    /// This library about to be sent to another device, with every record remembering its version as shared.
    public func sending() -> Library {
        var library = self
        library.campaigns = campaigns.map { $0.sending() }
        library.parties = parties.map { $0.sending() }
        library.scenarios = scenarios.map { $0.sending() }
        library.encounters = encounters.map { $0.sending() }
        library.sessions = sessions.map { $0.sending() }
        library.customCreatures = customCreatures.map { $0.sending() }
        library.customArt = customArt.map { $0.sending() }
        library.handouts = handouts.map { $0.sending() }
        library.creatureNotes = creatureNotes.map { $0.sending() }
        library.reports = reports.map { $0.sending() }
        library.orgPlaySessions = orgPlaySessions.map { $0.sending() }
        library.orgPlayPlayers = orgPlayPlayers.map { $0.sending() }
        library.orgPlayForms = orgPlayForms.map { $0.sending() }
        return library
    }

    // MARK: Changes (each stamps modifiedAt)

    public mutating func save(_ campaign: Campaign) { upsert(campaign, into: \.campaigns) }
    public mutating func save(_ party: Party) {
        let stored = parties.first { $0.id == party.id }
        upsert(party.stampingMembers(against: stored, at: ChangeClock.now()), into: \.parties)
    }
    public mutating func save(_ scenario: Scenario) { upsert(scenario, into: \.scenarios) }
    public mutating func save(_ encounter: Encounter) { upsert(encounter, into: \.encounters) }
    public mutating func save(_ session: CombatSession) { upsert(session, into: \.sessions) }
    public mutating func save(_ custom: CustomCreature) { upsert(custom, into: \.customCreatures) }

    /// Points `art.subject` at new art, retiring whatever it had before.
    public mutating func save(_ art: CustomArt) {
        mark(\.customArt, ChangeClock.now()) { $0.subject == art.subject && $0.id != art.id }
        upsert(art, into: \.customArt)
    }

    public mutating func save(_ handout: Handout) { upsert(handout, into: \.handouts) }
    public mutating func save(_ note: CreatureNote) { upsert(note, into: \.creatureNotes) }
    public mutating func save(_ report: SessionReport) { upsert(report, into: \.reports) }
    public mutating func deleteHandout(_ id: UUID) { mark(\.handouts, ChangeClock.now()) { $0.id == id } }

    /// Forgets that a table reported a scenario: every report of it, since the newest of those left would take the
    /// removed one's place. The session on paizo.com isn't touched.
    public mutating func deleteReports(scenarioID: UUID, partyID: UUID) {
        mark(\.reports, ChangeClock.now()) { $0.scenarioID == scenarioID && $0.partyID == partyID }
    }

    public mutating func deleteCustomArt(for subject: String) {
        mark(\.customArt, ChangeClock.now()) { $0.subject == subject }
    }

    /// Marks a campaign and everything in it deleted.
    public mutating func deleteCampaign(_ id: UUID) {
        let now = ChangeClock.now()
        mark(\.campaigns, now) { $0.id == id }
        mark(\.parties, now) { $0.campaignID == id }
        let scenarioIDs = Set(scenarios.filter { $0.campaignID == id }.map(\.id))
        mark(\.scenarios, now) { scenarioIDs.contains($0.id) }
        mark(\.encounters, now) { scenarioIDs.contains($0.scenarioID) }
        mark(\.handouts, now) { scenarioIDs.contains($0.scenarioID) }
        mark(\.creatureNotes, now) { scenarioIDs.contains($0.scenarioID) }
        mark(\.reports, now) { scenarioIDs.contains($0.scenarioID) }
        mark(\.sessions, now) { $0.campaignID == id }
        markOrgPlaySessions(now) { $0.campaignID == id }
    }

    public mutating func deleteScenario(_ id: UUID) {
        let now = ChangeClock.now()
        mark(\.scenarios, now) { $0.id == id }
        mark(\.encounters, now) { $0.scenarioID == id }
        mark(\.handouts, now) { $0.scenarioID == id }
        mark(\.creatureNotes, now) { $0.scenarioID == id }
        mark(\.reports, now) { $0.scenarioID == id }
        markOrgPlaySessions(now) { $0.scenarioID == id }
    }

    public mutating func deleteParty(_ id: UUID) { mark(\.parties, ChangeClock.now()) { $0.id == id } }
    public mutating func deleteEncounter(_ id: UUID) { mark(\.encounters, ChangeClock.now()) { $0.id == id } }
    public mutating func deleteSession(_ id: UUID) { mark(\.sessions, ChangeClock.now()) { $0.id == id } }
    public mutating func deleteCustomCreature(_ id: UUID) { mark(\.customCreatures, ChangeClock.now()) { $0.id == id } }

    /// Takes a creature out of every variant of every live encounter.
    public mutating func removeFromEncounters(key: String) {
        for var encounter in encounters where !encounter.isDeleted {
            guard encounter.variants.contains(where: { $0.slots.contains { $0.creatureKey == key } }) else { continue }
            for var variant in encounter.variants {
                variant.slots.removeAll { $0.creatureKey == key }
                encounter.setVariant(variant)
            }
            save(encounter)
        }
    }

    /// Saves a record stamped now, unless it's the same as the one stored: a save that changes nothing isn't an
    /// edit, so it mustn't look like one to the other device. A deleted record stays deleted: a screen closing as
    /// its record is deleted can still save the copy it holds, which would bring the record back on every device.
    mutating func upsert<Record: LibraryRecord>(
        _ record: Record, into path: WritableKeyPath<Library, [Record]>
    ) {
        var stamped = record
        guard let index = self[keyPath: path].firstIndex(where: { $0.id == record.id }) else {
            stamped.modifiedAt = ChangeClock.now()
            self[keyPath: path].append(stamped)
            return
        }
        guard !self[keyPath: path][index].isDeleted else { return }
        stamped.modifiedAt = self[keyPath: path][index].modifiedAt
        guard stamped != self[keyPath: path][index] else { return }
        stamped.modifiedAt = ChangeClock.now()
        self[keyPath: path][index] = stamped
    }

    mutating func mark<Record: LibraryRecord>(
        _ path: WritableKeyPath<Library, [Record]>, _ time: Date, where matches: (Record) -> Bool
    ) {
        for index in self[keyPath: path].indices where matches(self[keyPath: path][index]) {
            guard self[keyPath: path][index].deletedAt == nil else { continue }
            self[keyPath: path][index].deletedAt = time
            self[keyPath: path][index].modifiedAt = time
        }
    }
}
