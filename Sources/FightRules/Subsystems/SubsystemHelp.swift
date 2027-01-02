import Foundation

/// What the GM is told about a subsystem before the book's own text.
public struct SubsystemHelp: Sendable, Hashable {
    /// How to run it, in order, each taken from GM Core.
    public let steps: [String]
    /// What Turnkeeper does where the rules leave it open.
    public let decisions: [String]
}

public extension SubsystemKind {
    /// Empty for a kind this build can't run yet: its planner brings its help and its text.
    var help: SubsystemHelp {
        switch self {
        case .victoryPoints: .victoryPoints
        case .chase: .chase
        case .influence: .influence
        case .research: .research
        case .infiltration: .infiltration
        }
    }
}

private extension SubsystemHelp {
    static let victoryPoints = SubsystemHelp(
        steps: [
            "Choose a name for the points and a structure: the party accumulates them toward a total, or starts with "
                + "some and tries not to lose them.",
            "Choose the end point and the thresholds from the Victory Point Scales table. If your DCs will be high, "
                + "choose a value on the lower end.",
            "Set some DCs in advance and improvise the rest. Where the opposition has a weak point, lower the DC or "
                + "make overcoming it grant more points.",
            "When accumulating, a critical success usually gains 2 points, a success gains 1, a failure gains none "
                + "and a critical failure loses 1.",
            "When diminishing, a failure usually loses 1 point and a critical failure loses 2. A success loses none, "
                + "and a critical success regains 1 if regaining ground is possible.",
            "Vary the skills and the options, rather than asking for the same check over and over. A well-suited "
                + "approach can succeed automatically, and one that is likely impossible can fail automatically.",
            "When the party reaches a threshold, grant a partial benefit (or, when diminishing, a drawback), or "
                + "introduce a twist.",
            "Against opposition, let both sides accumulate points rather than having the adversaries decrease the "
                + "party's: that is less at risk of a stalemate.",
            "Accumulating points stop at the end point, or are measured against the thresholds when time runs out. "
                + "When diminishing points are all lost, a negative event typically occurs."
        ],
        decisions: [
            "Each player acts once per round, in any order. The book doesn't divide Victory Points into rounds, so a "
                + "round limit is optional, and a player's menu has Take Another Turn.",
            "Totals stop at 0. The book doesn't say whether they can go below it.",
            "The presets take the top of each range in the Victory Point Scales table.",
            "The results start as the book's defaults and can be changed in the planner. The opposition starts with "
                + "none, so its points come from what you set there or from − and +.",
            "When the encounter ends, you choose whether to end it or keep going."
        ]
    )

    static let chase = SubsystemHelp(
        steps: [
            "Build the obstacles first. Typically half need 1 Chase Point fewer than the number of party members and "
                + "half need 2 fewer, with at least 1. Give each a couple of different ways past it.",
            "Decide how far ahead the pursued begin and the NPCs' pace. One obstacle per round is a good rule of "
                + "thumb, slower against obstacles that need more Chase Points.",
            "Chase Down: start the quarry one obstacle ahead. Run Away: start the PCs one ahead of their foes. Beat "
                + "the Clock: about as many rounds as obstacles.",
            "Each round, the pursued act first, then the pursuers. Each PC must act on their turn; one who passes or "
                + "can't act costs the group 1 Chase Point.",
            "A critical success gains 2 Chase Points, a success 1, and a critical failure loses 1. Help without a "
                + "check typically gains 1, or 2 when it is extremely helpful.",
            "With enough Chase Points the group moves on. Extra points don't carry over, but anyone who hasn't acted "
                + "can act against the next obstacle.",
            "Tell the players the DCs of the default options, and describe how each side pulls ahead or closes the "
                + "gap.",
            "The chase ends when the pursuers reach the pursued's obstacle, when the pursued reach their escape, or "
                + "when they are a number of obstacles ahead (typically three) at the end of a round.",
            "After 3 rounds of the PCs struggling with an obstacle, consider saying they found another way around."
        ],
        decisions: [
            "The other side moves by itself at the pace each obstacle sets: at the start of each round when it is "
                + "pursued, at the end of each round when it pursues. − and + move it by hand.",
            "Chase Points never fall below 0, as the book says.",
            "A lead ends the chase only at the end of a round, and the planner can turn that off.",
            "Where the path splits, plan both obstacles and skip the one the party doesn't take on the board. Both "
                + "sides pass over a skipped obstacle, and it doesn't count in how far apart they are.",
            "Chase Points can follow the players at the table, as some scenarios ask.",
            "When the chase ends, you choose whether to end it or keep going, such as while the party catches up "
                + "after the quarry got away."
        ]
    )

    static let influence = SubsystemHelp(
        steps: [
            "Divide the social event into rounds; their number is the length of the event, and 15 minutes to an hour "
                + "a round is typical.",
            "For each prominent NPC, note Perception and Will, the Discovery DCs, the Influence skills from lowest DC "
                + "to highest, the thresholds and what each gives, and their resistances and weaknesses.",
            "Each round, each PC acts once: Influence or Discover.",
            "Influence: a critical success gains 2 Influence Points with the chosen NPC, a success 1, a failure none "
                + "and a critical failure loses 1.",
            "Discover is secret. A critical success learns two things, a success one: the Influence skill with the "
                + "lowest DC not yet known, a bias, a resistance or a weakness. A critical failure learns one that "
                + "is false.",
            "A resistance typically raises the DC by 2 (5 for a stronger one); a weakness typically lowers it by 2 "
                + "(5 for a stronger one), or can have farther-ranging effects.",
            "Let the PCs be creative, keep each NPC distinct, and tie the rounds to the event, such as a round per "
                + "course of a banquet.",
            "An influence encounter is typically worth the XP of a moderate combat encounter of its level."
        ],
        decisions: [
            "Influence Points never fall below 0. The book doesn't say whether they can go below it.",
            "After a Discover, the card says how many things to reveal, or that it was a false lead; you choose what, "
                + "and tap an Influence skill or a fact to show it. On a success it offers the lowest DC left.",
            "The players see each NPC's discovered skills and facts, and the NPC's points only if you show them.",
            "A new influence encounter has 3 rounds, as in the book's sample; the planner warns when there is no "
                + "limit, and More › Change Round Limit… changes it during the encounter, such as for a penalty.",
            "When the rounds are up, you choose whether to end it or keep going."
        ]
    )

    static let research = SubsystemHelp(
        steps: [
            "Design the library: the places to research, each with its research checks, the skills and DCs from "
                + "lowest to highest, and the most Research Points it can give.",
            "Set the research thresholds: what each number of Research Points uncovers. Put crucial clues low and a "
                + "special reward at the top; backstory alone belongs at the lowest.",
            "Each turn of research, a PC chooses where to research and attempts a check: a critical success gains "
                + "2 RP, a success 1, and a critical failure is a false discovery that loses 1.",
            "Once a check has given its maximum, there is nothing more to learn there.",
            "Reaching a threshold can change the library, for better or worse, and should always do something.",
            "Make sure the library offers enough RP to reach every threshold, and vary the skills so the whole "
                + "party takes part."
        ],
        decisions: [
            "Each topic is a card with its own findings, as many as you like, rather than one total with "
                + "thresholds: research is kept from session to session, and the players return to it when the "
                + "story allows.",
            "There are no rounds: any player can research again at any time, and a study's result goes to its "
                + "topic and to the total.",
            "Research Points never fall below 0, and a topic gives no more than its maximum. The total is the sum of "
                + "the topics.",
            "A finding stays learned once its topic's points reach it, even if a critical failure lowers them later. "
                + "One reached by a mistaken + is taken back only with Undo.",
            "The players are those of the party when the research was started; a new player can't join it yet.",
            "The players see a topic once it is studied (or you show it), with only what it has uncovered.",
            "Run offers to open research of the encounter that is already in progress, rather than start anew."
        ]
    )

    static let infiltration = SubsystemHelp(
        steps: [
            "Set the objectives in order. Each needs a number of its obstacles overcome; offer more than that, so "
                + "the PCs can play to their strengths.",
            "Give each obstacle its Infiltration Points (typically 1 or 2) and its ways past, and say whether each "
                + "PC overcomes it alone (individual) or the PCs pool their points (group).",
            "On a turn, a PC tries an obstacle: a critical success gains 2 Infiltration Points, a success 1, a "
                + "failure adds 1 Awareness Point and a critical failure 2. Help without a check usually gains 1.",
            "Each PC moves to the next objective once they have overcome enough obstacles of their current one. "
                + "When every PC has completed the final objective, the infiltration succeeds.",
            "Awareness also rises by 1 at the end of each round. Typically every 5 AP makes things harder, and "
                + "about twice the Infiltration Points the party needs fails the infiltration.",
            "Use complications (which must be overcome first), opportunities (benefits, no points) and Edge Points "
                + "from preparation (a failure becomes a success) to shape it."
        ],
        decisions: [
            "Each player's progress, and the objective they're on, follow from their points; a player moves on by "
                + "themself.",
            "The infiltration succeeds when every player at the table is through the last objective, and fails when "
                + "Awareness reaches the total you set.",
            "Edge Points start at what the party gained preparing. When a PC fails, record Edge Point instead: a "
                + "success that spends one. Whether that Edge Point fits the obstacle is your call.",
            "Complications and opportunities wait in the tray at the bottom until you Trigger or Open one. A "
                + "complication without points is over after any attempt (a failure still raises Awareness); one "
                + "with points when they reach its total. A once-only opportunity is taken by a success and gives "
                + "no points: apply its benefit yourself. Set Aside takes one out of play.",
            "Totals never fall below 0. When the infiltration ends, you choose whether to end it or keep going."
        ]
    )
}
