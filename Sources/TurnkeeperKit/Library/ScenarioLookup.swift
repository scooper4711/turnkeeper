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
    public static func levelText(_ levels: ClosedRange<Int>) -> String {
        levels.count == 1 ? "\(levels.lowerBound)" : "\(levels.lowerBound)–\(levels.upperBound)"
    }
}

/// A search for a Society scenario's published adventure, as the name field runs it.
public enum ScenarioSearch {
    /// How long the typing must pause before Warhorn is asked: it allows 300 requests in five minutes.
    public static let pause = Duration.milliseconds(400)
    /// The most matches shown under the field.
    public static let shownMatches = 8

    /// The line under the field when a search fails. Typing goes on either way.
    public static func failureText(for error: Error) -> String {
        if CatalogError.isOffline(error) { return "Offline: the name stays as typed." }
        if let failure = error as? CatalogError { return "\(failure.reason). The name stays as typed." }
        return "Warhorn couldn't be searched. The name stays as typed."
    }

    /// The line under the matches when Warhorn had more than the search read.
    public static let moreText = "Warhorn has more matches. Type more of the code or title."
}

/// A catalog that finds nothing, for the demo and for tests, which never reach Warhorn.
public struct NoAdventureSearch: AdventureSearching {
    public init() {}

    public func adventures(matching text: String, in campaigns: [SocietyCampaign]) async -> AdventureSearchResults {
        .none
    }
}
