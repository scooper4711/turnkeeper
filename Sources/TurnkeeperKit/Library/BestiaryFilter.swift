import Bestiary

/// The browser's search and filters.
public struct BestiaryFilter: Equatable, Sendable {
    public init() {}

    public enum GameChoice: String, CaseIterable, Sendable {
        case campaign = "This game"
        case both = "Both games"
    }

    public enum KindChoice: String, CaseIterable, Sendable {
        case all = "All"
        case creatures = "Creatures"
        case hazards = "Complex hazards"
    }

    public var text = ""
    public var games = GameChoice.campaign
    public var kind = KindChoice.all
    public var minimumLevel = EncounterBudget.lowestLevel
    public var maximumLevel = EncounterBudget.highestLevel
    public var rarity = "any"
    /// A book title, or "any".
    public var source = "any"

    /// Party level −4 to +4, the levels the XP table covers; every level when there's no party.
    public mutating func useLevels(around partyLevel: Int?) {
        let range = partyLevel.map { EncounterBudget(partyLevel: $0, partySize: 4).tableLevels }
            ?? EncounterBudget.lowestLevel...EncounterBudget.highestLevel
        minimumLevel = range.lowerBound
        maximumLevel = range.upperBound
    }

    /// Every level the range can be set to.
    public static let levels = EncounterBudget.lowestLevel...EncounterBudget.highestLevel

    /// The levels the lowest end may take: it can't pass the highest, but both may be the same level.
    public var lowestLevelChoices: ClosedRange<Int> { Self.levels.lowerBound...Self.levels.clamped(maximumLevel) }

    /// The levels the highest end may take: it can't go below the lowest.
    public var highestLevelChoices: ClosedRange<Int> { Self.levels.clamped(minimumLevel)...Self.levels.upperBound }

    /// A level with its distance from the party's, as "3 (PL −4)", "7 (PL)" or "9 (PL +2)"; just the level with no
    /// party.
    public static func title(of level: Int, partyLevel: Int?) -> String {
        guard let partyLevel else { return "\(level)" }
        let difference = level - partyLevel
        let offset = difference == 0 ? "PL" : "PL \(difference > 0 ? "+" : "−")\(abs(difference))"
        return "\(level) (\(offset))"
    }

    public func results(in entries: [BestiaryIndexEntry], defaultGame: Game,
                        custom: CustomListing = CustomListing([])) -> [BestiaryIndexEntry] {
        let query = text.lowercased().trimmingCharacters(in: .whitespaces)
        return entries.filter { entry in
            (games == .both || entry.game == defaultGame)
                && (minimumLevel...maximumLevel).contains(entry.level)
                && matchesKind(entry) && (rarity == "any" || entry.traits.rarity == rarity)
                && matchesSource(entry)
                && (query.isEmpty || entry.name.lowercased().contains(query) || entry.traits.traits.contains(query))
        }
        .sorted { first, second in
            let firstIsCustom = CustomCreature.isCustomKey(first.key)
            guard firstIsCustom == CustomCreature.isCustomKey(second.key) else { return firstIsCustom }
            if firstIsCustom { return custom.rank(first.key) < custom.rank(second.key) }
            return (first.level, first.name) < (second.level, second.name)
        }
    }

    private func matchesSource(_ entry: BestiaryIndexEntry) -> Bool {
        switch source {
        case "any": return true
        case Self.customSource: return CustomCreature.isCustomKey(entry.key)
        default: return entry.source.title == source
        }
    }

    /// The Source picker's tag for the custom creatures.
    public static let customSource = "custom creatures"

    private func matchesKind(_ entry: BestiaryIndexEntry) -> Bool {
        switch kind {
        case .all: return true
        case .creatures: return entry.kind == .creature
        case .hazards: return entry.kind == .hazard
        }
    }
}

/// How the browser lists custom creatures: in the library's order. One without a stat block (a Pawn Shop pawn) is
/// filtered as the level 0, common creature its entry says it is.
public struct CustomListing: Sendable {
    private let ranks: [String: Int]

    public init(_ creatures: [CustomCreature]) {
        ranks = Dictionary(uniqueKeysWithValues: creatures.enumerated().map { ($1.key, $0) })
    }

    public func rank(_ key: String) -> Int { ranks[key] ?? .max }
}

extension ClosedRange<Int> {
    /// The value, or the end of the range nearest to it.
    func clamped(_ value: Int) -> Int { Swift.min(Swift.max(value, lowerBound), upperBound) }
}
