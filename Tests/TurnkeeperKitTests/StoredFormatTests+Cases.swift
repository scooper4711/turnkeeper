import Bestiary
import FightRules
import Foundation
@testable import TurnkeeperKit

// Exhaustive switches, with no default: a new stored case is a compile error here.
extension StoredFormatTests {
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

    static func name(_ value: Game) -> String {
        switch value {
        case .pathfinder, .starfinder: value.rawValue
        }
    }

    static func name(_ value: CreatureTemplate) -> String {
        switch value {
        case .weak, .normal, .elite: value.rawValue
        }
    }

    static func name(_ value: TurnMoment) -> String {
        switch value {
        case .startOfTurn, .endOfTurn: value.rawValue
        }
    }

    static func name(_ value: CreatureKind) -> String {
        switch value {
        case .creature, .hazard, .character: value.rawValue
        }
    }

    static func name(_ value: ActionCost) -> String {
        switch value {
        case .none, .one, .two, .three, .free, .reaction: value.rawValue
        }
    }

    static func name(_ value: AbilitySection) -> String {
        switch value {
        case .interaction, .defensive, .offensive: value.rawValue
        }
    }

    static func name(_ value: Attribute) -> String {
        switch value {
        case .strength, .dexterity, .constitution, .intelligence, .wisdom,
             .charisma: value.rawValue
        }
    }

    static func name(_ value: ModifierType) -> String {
        switch value {
        case .status, .circumstance, .item, .untyped: value.rawValue
        }
    }

    static func name(_ value: SpellRank.Kind) -> String {
        switch value {
        case .ranked, .cantrips, .constant: value.rawValue
        }
    }
}
