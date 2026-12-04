import Bestiary
import Foundation
import OrganizedPlay

public extension Campaign {
    /// The Organized Play campaign whose published adventures this event runs; nil for a home campaign. A campaign
    /// doesn't record its edition, so a Society event is taken to be the second.
    var societyCampaign: SocietyCampaign? {
        guard isSociety else { return nil }
        switch game {
        case .pathfinder: return .pathfinder2
        case .starfinder: return .starfinder2
        }
    }
}

public extension Scenario {
    /// Whether the scenario has a code or a cover from the Warhorn lookup.
    var isLookedUp: Bool { !code.isEmpty || coverURL != nil }

    /// Takes the name, code and cover of a published adventure, and its levels when the scenario has none. A cover
    /// from a server outside `CoverHost`'s list is left out.
    mutating func apply(_ adventure: PublishedAdventure) {
        name = adventure.title
        code = adventure.code
        coverURL = adventure.coverArt.flatMap { CoverHost.isAllowed($0) ? $0 : nil }
        if levelRange.trimmingCharacters(in: .whitespaces).isEmpty, let levels = adventure.levelRange {
            levelRange = Self.levelText(levels)
        }
    }

    /// Forgets the code and cover, leaving the name as it is.
    mutating func clearLookup() {
        code = ""
        coverURL = nil
    }

    /// "1–4", with an en dash, as the Levels field's prompt shows; "3" for one level.
    static func levelText(_ levels: ClosedRange<Int>) -> String {
        levels.count == 1 ? "\(levels.lowerBound)" : "\(levels.lowerBound)–\(levels.upperBound)"
    }
}
