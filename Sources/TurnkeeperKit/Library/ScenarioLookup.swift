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
    /// The scenario's code as paizo.com writes it ("#6-04", "Bounty #10"): the part of its name before the first colon,
    /// when that holds a number; else empty. Read from the name when it is needed, so the name can change freely until
    /// then. Reporting a session to Paizo finds the scenario by it, as paizo.com starts each one's name with it.
    var code: String {
        guard let colon = name.firstRange(of: ": ") else { return "" }
        let prefix = String(name[..<colon.lowerBound])
        return prefix.contains("#") ? prefix : ""
    }

    /// Takes the name and cover of a published adventure, and its levels when the scenario has none. A cover from a
    /// server outside `CoverHost`'s list is left out.
    mutating func apply(_ adventure: PublishedAdventure) {
        name = adventure.title
        coverURL = adventure.coverArt.flatMap { CoverHost.isAllowed($0) ? $0 : nil }
        if levelRange.trimmingCharacters(in: .whitespaces).isEmpty, let levels = adventure.levelRange {
            levelRange = Self.levelText(levels)
        }
    }

    /// Changes the name. A cover belongs to the scenario its code names, so the cover stays only while the name keeps
    /// the same code: editing the title after the colon keeps it, and a new code, or a name without one, drops it.
    /// Picking the match again gives it back. The same name again changes nothing.
    mutating func rename(to newName: String) {
        guard newName != name else { return }
        let oldCode = code
        name = newName
        if code.isEmpty || code != oldCode { coverURL = nil }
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
