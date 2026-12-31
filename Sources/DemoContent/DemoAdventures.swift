import OrganizedPlay

/// The demo's catalog of published adventures: a few made-up ones, without covers, so the demo and the UI tests
/// show the lookup without reaching Warhorn (R12.7).
public struct DemoAdventures: AdventureSearching {
    private static let adventures: [PublishedAdventure] = [
        adventure(.pathfinder2, "#7-97: The Lantern Fair", levels: 1...4),
        adventure(.pathfinder2, "#7-98: Ashes of the Lantern Fair", levels: 3...6),
        adventure(.pathfinder2, "Bounty #99: The Missing Ferryman", levels: 1...1),
        adventure(.starfinder2, "#1-99: Signal in the Static", levels: 1...4)
    ]

    public init() {}

    public func adventures(matching text: String, in campaigns: [SocietyCampaign]) async -> AdventureSearchResults {
        let needle = text.trimmingCharacters(in: .whitespaces)
        guard needle.count >= 3 else { return .none }
        let found = Self.adventures.filter {
            campaigns.contains($0.campaign) && $0.title.localizedCaseInsensitiveContains(needle)
        }
        return AdventureSearchResults(adventures: found, isComplete: true)
    }

    private static func adventure(_ campaign: SocietyCampaign, _ title: String,
                                  levels: ClosedRange<Int>) -> PublishedAdventure {
        var adventure = PublishedAdventure(campaign: campaign, title: title)
        adventure.levelRange = levels
        return adventure
    }
}
