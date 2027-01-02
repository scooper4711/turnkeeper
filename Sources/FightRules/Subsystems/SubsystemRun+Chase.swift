import Foundation

public extension SubsystemRun {
    /// Where the NPC side stands against the party, such as "The smuggler: 2 ahead" or "Pursuers: 1 behind"; nil
    /// when the chase has no NPC side.
    var chaseStanding: String? {
        guard plan.kind == .chase, let chase = plan.chase else { return nil }
        let name = chase.opponentName.isEmpty ? chase.style.opponentTitle : chase.opponentName
        let lead = chaseStep(at: opponentPosition) - chaseStep(at: partyPosition)
        switch chase.style {
        case .chaseDown: return "\(name): \(Self.distance(lead, "ahead", "behind"))"
        case .runAway: return "\(name): \(Self.distance(-lead, "behind", "ahead"))"
        case .beatTheClock: return nil
        }
    }

    /// What the GM is told when the run ends: a chase says who got away in the party's words.
    func title(of ending: Ending) -> String {
        guard plan.kind == .chase, let style = plan.chase?.style else { return ending.title }
        switch (style, ending) {
        case (.chaseDown, .caught): return "Caught them!"
        case (.chaseDown, .escaped): return "They got away."
        case (.runAway, .escaped): return "You got away!"
        case (.runAway, .caught): return "Caught."
        case (.beatTheClock, .escaped): return "Made it!"
        case (.beatTheClock, .outOfRounds): return "Out of time."
        default: return ending.title
        }
    }

    /// Whether the ending is the one the party wanted.
    func isWon(_ ending: Ending) -> Bool {
        switch ending {
        case .reachedEndPoint, .infiltrated: true
        case .escaped: plan.chase?.style != .chaseDown
        case .caught: plan.chase?.style == .chaseDown
        case .outOfPoints, .oppositionWon, .outOfRounds, .discovered: false
        }
    }

    /// "2 ahead", "1 behind" or "level", for a lead counted toward the first word.
    private static func distance(_ lead: Int, _ forward: String, _ back: String) -> String {
        lead == 0 ? "level" : lead > 0 ? "\(lead) \(forward)" : "\(-lead) \(back)"
    }
}

public extension ChaseSettings.Style {
    /// What the NPC side is called when the GM hasn't named it.
    var opponentTitle: String {
        switch self {
        case .chaseDown: "Quarry"
        case .runAway: "Pursuers"
        case .beatTheClock: "Clock"
        }
    }
}
