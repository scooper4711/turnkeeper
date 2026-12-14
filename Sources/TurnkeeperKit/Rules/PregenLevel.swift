import Bestiary
import Foundation

/// The level a Table Buddy (an iconic pregen) plays at (R6.8), by the scenario's scheme.
///
/// A scenario that uses Challenge Points follows the "Adding Pregens" chart on the Pathfinder Society Guide's
/// "Challenge Points" page, in either game: its lowest level, how many real PCs there are and their challenge points
/// pick level 1, 3 or 5, and no pregens join from level 7 up. Any other scenario follows "Table Size Scaling" in
/// both guides' "Preparing an Adventure": pregens "at the appropriate level", which are available at 1, 3, 5 and 7,
/// for a minimum level of 7 or lower, and none from 8 up. The guides give no rule for "appropriate", so the app
/// takes the pregen level at or just below the minimum level.
public enum PregenLevel {
    /// The levels iconic pregens are available at, by "Table Size Scaling".
    public static let pregenLevels = [1, 3, 5, 7]

    /// The chart's level; nil when it allows none (a lowest level of 7 and up). The chart covers two or three real
    /// PCs; a smaller or larger table uses the nearest row.
    public static func pathfinder(baseLevel: Int, realLevels: [Int]) -> Int? {
        guard baseLevel < 7 else { return nil }
        guard baseLevel < 5 else { return 5 }
        let lower = baseLevel < 3 ? 1 : 3
        let points = ChallengePoints.total(levels: realLevels, lowestAllowed: baseLevel)
        let threshold = realLevels.count <= 2 ? 8 : 12
        return points < threshold ? lower : lower + 2
    }

    /// The pregen level at or just below an adventure's minimum level, from 1, 3, 5 and 7; nil from 8 up, where
    /// "Table Size Scaling" adds no pregens.
    public static func tableSizeScaling(minimumLevel: Int) -> Int? {
        guard minimumLevel < 8 else { return nil }
        return pregenLevels.last { $0 <= minimumLevel } ?? pregenLevels[0]
    }

    /// A Table Buddy's level for a scenario's levels and scheme, with the real (not pregen) characters' levels for
    /// the chart, and why. Without levels (a home campaign's scenario with none typed) it is `tableLevel`, the
    /// table's own level.
    public static func tableBuddy(for levels: ScenarioLevels, realLevels: [Int], tableLevel: Int) -> TableBuddyRuling {
        guard let lowest = levels.lowestLevel else { return .tableLevel(tableLevel) }
        if levels.scheme == .challengePoints {
            return pathfinder(baseLevel: lowest, realLevels: realLevels).map { .chart($0) } ?? .noneForChallengePoints
        }
        return tableSizeScaling(minimumLevel: lowest).map { .pregenLevel($0, levels: levels) } ?? .noneFromLevel8
    }

    /// The pregen's own level for a wanted level: the highest it has at or below, else its lowest.
    public static func available(_ wanted: Int, among levels: [Int]) -> Int? {
        levels.filter { $0 <= wanted }.max() ?? levels.min()
    }

    /// "No level 7 sheet: plays at level 5", for a pregen without a sheet at the wanted level; nil when it has one,
    /// or none at all.
    public static func sheetNote(wanted: Int, among levels: [Int]) -> String? {
        guard let level = available(wanted, among: levels), level != wanted else { return nil }
        return "No level \(wanted) sheet: plays at level \(level)"
    }
}

/// The level a Table Buddy plays at, and what gives it: what the app says of it says only that.
public enum TableBuddyRuling: Equatable, Sendable {
    /// The "Adding Pregens" chart's level, for a scenario that uses Challenge Points.
    case chart(Int)
    /// The pregen level at or just below the scenario's minimum level ("Table Size Scaling").
    case pregenLevel(Int, levels: ScenarioLevels)
    /// The table's own level, while a home campaign's scenario has no levels.
    case tableLevel(Int)
    /// None: the chart adds no pregens to a scenario that uses Challenge Points from level 7 up.
    case noneForChallengePoints
    /// None: "Table Size Scaling" adds no pregens from level 8 up.
    case noneFromLevel8

    /// The level; nil where the Guide adds no pregens.
    public var level: Int? {
        switch self {
        case .chart(let level), .pregenLevel(let level, _), .tableLevel(let level): return level
        case .noneForChallengePoints, .noneFromLevel8: return nil
        }
    }
}
