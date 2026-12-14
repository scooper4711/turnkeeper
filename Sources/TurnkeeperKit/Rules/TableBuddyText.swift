import Foundation

/// What the app tells the GM about a Table Buddy's level (#324): "by the Guide" only for the chart's level, which
/// the Guide gives; otherwise what the level is.
public extension TableBuddyRuling {
    /// "level 3 by the Guide", "level 3, the pregen level for this adventure's levels 3–6", or "level 4, the table's
    /// level"; nil where the Guide adds no pregens.
    var levelText: String? {
        switch self {
        case .chart(let level):
            return "level \(level) by the Guide"
        case .pregenLevel(let level, let levels):
            let range = levels.isAssumed ? "the assumed levels \(levels.levelRange)"
                                         : "this adventure's levels \(levels.levelRange)"
            return "level \(level), the pregen level for \(range)"
        case .tableLevel(let level):
            return "level \(level), the table's level, while the scenario has no levels"
        case .noneForChallengePoints, .noneFromLevel8:
            return nil
        }
    }

    /// Why no Table Buddy can be added; nil when one can.
    var noneText: String? {
        switch self {
        case .noneForChallengePoints:
            return "The Guide adds no pregens to adventures that use Challenge Points from level 7 up; a table of "
                + "three players may play if all agree."
        case .noneFromLevel8:
            return "The Guide adds no pregens to adventures from level 8 up; a table of three players may play if "
                + "all agree."
        case .chart, .pregenLevel, .tableLevel:
            return nil
        }
    }

    /// The note under Who's here?'s Add a Table Buddy, or why there is none.
    var whosHereNote: String {
        guard let levelText else { return noneText ?? "" }
        return "An extra iconic someone at the table plays when there aren't enough players: \(levelText), "
            + "not reported."
    }

    /// The note under a table's challenge points when its Table Buddies aren't counted; nil when they are.
    var uncountedNote: String? {
        noneText.map { "\($0) Table Buddies aren't counted." }
    }
}
