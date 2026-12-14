import Bestiary
import Foundation

/// A scenario's levels as the rules read them (R3.2a2), and the scheme its difficulties follow. A Society scenario
/// without typed levels is played at the levels most Society scenarios have: 1–4 in Pathfinder, 1–2 in Starfinder.
/// Those are only assumed: nothing is written into the scenario, whose Levels field stays empty.
public struct ScenarioLevels: Equatable, Sendable {
    /// The levels, such as "3–6": typed, else assumed; empty when there are none (a home campaign's scenario
    /// without typed levels).
    public var levelRange: String
    /// Whether the levels are assumed, the scenario having none typed.
    public var isAssumed: Bool
    /// The scheme its difficulties follow; nil for one version.
    public var scheme: Scenario.PointScheme?

    public init(levelRange: String, isAssumed: Bool = false, scheme: Scenario.PointScheme? = nil) {
        self.levelRange = levelRange
        self.isAssumed = isAssumed
        self.scheme = scheme
    }

    /// A scenario's levels: the typed ones when they name a level; else, in a Society event, the game's assumed
    /// ones; else none.
    public init(_ scenario: Scenario, game: Game, isSociety: Bool) {
        let typed = ChallengePoints.lowestLevel(in: scenario.levelRange) != nil
        let isAssumed = !typed && isSociety
        let range = typed ? scenario.levelRange : isAssumed ? Self.assumedRange(for: game) : ""
        self.init(levelRange: range, isAssumed: isAssumed, scheme: scenario.pointScheme)
    }

    /// The levels a Society scenario without typed levels is played at: "1–4" in Pathfinder, "1–2" in Starfinder.
    public static func assumedRange(for game: Game) -> String {
        game == .starfinder ? "1–2" : "1–4"
    }

    /// The lowest level, which challenge points and Table Buddies are measured from; nil without levels.
    public var lowestLevel: Int? { ChallengePoints.lowestLevel(in: levelRange) }
}

public extension Library {
    /// A scenario's levels as the rules read them, in its event's game (R3.2a2).
    func levels(of scenario: Scenario) -> ScenarioLevels {
        ScenarioLevels(scenario, game: game(ofCampaign: scenario.campaignID), isSociety: isSociety(scenario.campaignID))
    }

    /// The prompt of a scenario's Levels field: the levels assumed while it is empty, in a Society event; else an
    /// example.
    func levelRangePrompt(of scenario: Scenario) -> String {
        ScenarioLevels.assumedRange(for: isSociety(scenario.campaignID) ? game(ofCampaign: scenario.campaignID)
                                                                         : .pathfinder)
    }

    /// A party's points for a scenario and the difficulty they pick, from the scenario's levels as the rules read
    /// them. Nil when the scenario has no point scheme or no levels, or no one is present.
    func difficulty(of scenario: Scenario, for party: Party) -> DifficultyPick? {
        scenario.difficulty(for: party, levelRange: levels(of: scenario).levelRange)
    }

    /// The game of a campaign; Pathfinder when it is gone.
    func game(ofCampaign campaignID: UUID) -> Game {
        campaigns.first { $0.id == campaignID }?.game ?? .pathfinder
    }
}
