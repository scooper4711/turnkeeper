import Bestiary
import FightRules
import Foundation

/// One encounter of a scenario, with a creature list for each difficulty variant.
public struct Encounter: LibraryRecord, Hashable {
    public var id = UUID()
    public var scenarioID: UUID
    public var name: String
    public var notes = ""
    /// The map or room, such as "A3. Docks".
    public var location = ""
    public var sortIndex = 0
    /// The Victory Point subsystem this encounter is; nil for a fight.
    public var subsystemKind: SubsystemKind?
    public var variants: [EncounterVariant] = []
    public var modifiedAt = Date()
    public var deletedAt: Date?
    public var sharedVersion: Date?
    public var sharedVersions: [Date]?

    public init(scenarioID: UUID, name: String) {
        self.scenarioID = scenarioID
        self.name = name
    }

    /// The variant for a label, empty if it hasn't been planned yet.
    public func variant(_ label: String) -> EncounterVariant {
        variants.first { $0.label == label } ?? EncounterVariant(label: label)
    }

    /// Whether the encounter is a subsystem or holds a plan of one, which versions from before them can't keep.
    public var hasSubsystem: Bool { subsystemKind != nil || variants.contains { $0.subsystem != nil } }

    /// Whether a creature has a name of its own here, which versions from before them can't keep.
    var namesCreatures: Bool { variants.contains { $0.slots.contains { $0.ownName != nil } } }

    /// The subsystem planned for a label, or a new plan of the encounter's kind; nil for a fight.
    public func plan(_ label: String) -> SubsystemPlan? {
        subsystemKind.map { variant(label).plan(of: $0) }
    }

    /// A subsystem's turns are the party's players', so it can't run without any; a fight can.
    public func canRun(with party: Party?) -> Bool {
        subsystemKind == nil || party?.members.isEmpty == false
    }

    /// Whether a session runs what the encounter is now: a fight, or a subsystem of its type.
    public func matches(_ session: CombatSession) -> Bool {
        session.subsystem?.plan.kind == subsystemKind
    }

    public mutating func setVariant(_ variant: EncounterVariant) {
        if let index = variants.firstIndex(where: { $0.label == variant.label }) {
            variants[index] = variant
        } else {
            variants.append(variant)
        }
    }

    /// Copies another variant's creatures and events into a variant, as a starting point. The copied events name the
    /// copied creatures (#421).
    public mutating func copyVariant(from source: String, to target: String) {
        var copy = variant(source)
        copy.label = target
        var newSlotIDs: [UUID: UUID] = [:]
        copy.slots = copy.slots.map { slot in
            var fresh = slot
            fresh.id = UUID()
            newSlotIDs[slot.id] = fresh.id
            return fresh
        }
        copy.events = copy.events.map { event in
            var fresh = event
            fresh.id = UUID()
            fresh.replaceSlotIDs(newSlotIDs)
            return fresh
        }
        setVariant(copy)
    }
}

/// The creatures, bench and events of one difficulty of an encounter.
public struct EncounterVariant: Codable, Sendable, Hashable {
    public var label: String
    public var slots: [EncounterSlot] = []
    public var events: [EncounterEvent] = []
    /// The subsystem planned at this difficulty; nil for a fight, or before the GM has planned it.
    public var subsystem: SubsystemPlan?

    public init(label: String) {
        self.label = label
    }

    /// Whether anything is planned at this difficulty.
    public var isPlanned: Bool { !slots.isEmpty || !events.isEmpty || subsystem != nil }

    /// Adds one creature from the bestiary: to a stack of the same creature and template that is otherwise as it was
    /// added, or else as a stack of its own. A stack the GM made an ally, benched or gave conditions is left alone,
    /// and so is one that an event names, which would then happen for the new creature too.
    public mutating func addCreature(_ key: String, template: CreatureTemplate = .normal) {
        var added = EncounterSlot(creatureKey: key)
        added.template = template
        if let index = slots.firstIndex(where: { slot in
            slot.canTake(added) && !events.contains { $0.names(slot.id) }
        }) {
            slots[index].count += 1
        } else {
            slots.append(added)
        }
    }

    /// The plan of a kind: the one planned here, or a new one when there is none or it is of another kind, left
    /// from before the encounter changed its type.
    public func plan(of kind: SubsystemKind) -> SubsystemPlan {
        subsystem.flatMap { $0.kind == kind ? $0 : nil } ?? SubsystemPlan.starting(kind)
    }
}

/// One line of an encounter: a number of the same creature, or a custom NPC.
public struct EncounterSlot: Codable, Sendable, Hashable, Identifiable {
    public var id = UUID()
    /// A bestiary key, or a custom creature's `custom.<id>` key.
    public var creatureKey: String
    /// What the creature is called in this encounter, such as "Grisk" for a Bandit; nil for the stat block's name.
    /// Optional rather than blank: nil isn't written, so an encounter without names is stored as it always was.
    public private(set) var ownName: String?
    public var count = 1
    /// How many creatures one stack can have.
    public static let counts = 1...20
    public var template = CreatureTemplate.normal
    public var side = Side.enemy
    public var startsOnBench = false
    /// Conditions every creature from this slot starts the fight with, such as enfeebled 1.
    public var conditions: [AppliedCondition] = []
    /// Temporary HP every creature from this slot starts with.
    public var temporaryHitPoints = 0

    public init(creatureKey: String) {
        self.creatureKey = creatureKey
    }

    private enum CodingKeys: String, CodingKey {
        case id, creatureKey, ownName, count, template, side, startsOnBench
        case conditions, temporaryHitPoints
    }

    /// Fields added after the first release may be missing from saved libraries; they read as their defaults.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        creatureKey = try container.decode(String.self, forKey: .creatureKey)
        ownName = try container.decodeIfPresent(String.self, forKey: .ownName)
        count = try container.decodeIfPresent(Int.self, forKey: .count) ?? 1
        template = try container.decodeIfPresent(CreatureTemplate.self, forKey: .template) ?? .normal
        side = try container.decodeIfPresent(Side.self, forKey: .side) ?? .enemy
        startsOnBench = try container.decodeIfPresent(Bool.self, forKey: .startsOnBench) ?? false
        conditions = try container.decodeIfPresent([AppliedCondition].self, forKey: .conditions) ?? []
        temporaryHitPoints = try container.decodeIfPresent(Int.self, forKey: .temporaryHitPoints) ?? 0
    }

    public var isCustom: Bool { CustomCreature.isCustomKey(creatureKey) }

    /// Gives the creature a name of its own, trimmed; a blank one goes back to the stat block's name.
    public mutating func rename(to name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        ownName = trimmed.isEmpty ? nil : trimmed
    }

    /// Whether a newly added creature can join this stack: it has room, and differs only in its ID and its count.
    fileprivate func canTake(_ added: EncounterSlot) -> Bool {
        var same = added
        (same.id, same.count) = (id, count)
        return self == same && count < Self.counts.upperBound
    }
}

/// A fight, saved so it can be continued later or on the other device.
public struct CombatSession: LibraryRecord, Hashable {
    public var id = UUID()
    public var campaignID: UUID
    public var encounterID: UUID
    public var variantLabel: String
    public var name: String
    public var state: CombatState
    /// The subsystem being run, for an encounter that is one; its `state` then stays empty.
    public var subsystem: SubsystemRun?
    /// The party the fight was started with, so a reset can rebuild it.
    public var partyID: UUID?
    /// When the fight ended. Nil while it can still be resumed.
    public var finishedAt: Date?
    public var modifiedAt = Date()
    public var deletedAt: Date?
    public var sharedVersion: Date?
    public var sharedVersions: [Date]?

    public init(context: SessionContext, state: CombatState) {
        campaignID = context.campaignID
        encounterID = context.encounterID
        variantLabel = context.variantLabel
        name = context.name
        partyID = context.partyID
        self.state = state
    }

    public var isFinished: Bool { finishedAt != nil }

    /// Unfinished, and either begun or with someone's initiative entered: closing it would lose real state.
    public var isInProgress: Bool { !isFinished && (subsystem?.isInProgress ?? state.hasStarted) }

    /// The round the fight or the subsystem is in.
    public var round: Int { subsystem?.round ?? state.round }
}

/// Where a combat session comes from.
public struct SessionContext: Sendable {
    public var campaignID: UUID
    public var encounterID: UUID
    public var variantLabel: String
    public var name: String
    public var partyID: UUID?

    public init(campaignID: UUID, encounterID: UUID, variantLabel: String, name: String) {
        self.campaignID = campaignID
        self.encounterID = encounterID
        self.variantLabel = variantLabel
        self.name = name
    }
}
