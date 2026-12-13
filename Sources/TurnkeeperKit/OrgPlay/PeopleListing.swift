import Foundation

/// Everyone in People as the sidebar's People lists them (R14.13).
public struct PeopleListing: Sendable, Hashable {
    /// Me as GM, who comes first; nil before there is one, and when a search doesn't find them.
    public var gm: OrgPlayPlayer?
    /// The people seen lately, by name, those without a name last; while searching, everyone found.
    public var people: [OrgPlayPlayer] = []
    /// The people not seen lately (R14.13.1), which the list folds away; none while searching, when everyone
    /// found is in `people`.
    public var notSeenLately: [OrgPlayPlayer] = []

    public var isEmpty: Bool { gm == nil && people.isEmpty && notSeenLately.isEmpty }
}

public extension Library {
    /// People for the list (R14.13): Me as GM, the people seen lately, and those who weren't. A search finds a
    /// person by their name, a character's name or their Org Play ID, and "unnamed" finds the people without a
    /// name; it leaves no one folded away, so a person found is in view.
    func peopleListing(search: String = "", now: Date = Date()) -> PeopleListing {
        let isSearching = !PeopleText.normalized(search).isEmpty
        let folded = isSearching ? [] : Set(notSeenLately(now: now).map(\.id))
        let everyone = activeOrgPlayPlayers
        // One Me as GM comes first: the one every device makes alike, else whoever is marked. A second person
        // marked as Me, as a twin from before a merge, is listed with the others.
        let gmID = (everyone.first { $0.id == OrgPlayPlayer.meID } ?? everyone.first(where: \.isGM))?.id
        var listing = PeopleListing()
        for player in everyone where PeopleText.lists(player, search: search) {
            if player.id == gmID {
                listing.gm = player
            } else if folded.contains(player.id) {
                listing.notSeenLately.append(player)
            } else {
                listing.people.append(player)
            }
        }
        return listing
    }
}

extension PeopleText {
    /// Whether People lists a person for a search: it is in their name or a character's (`matches`), in what
    /// they are called without a name, or in their Org Play ID.
    static func lists(_ player: OrgPlayPlayer, search: String) -> Bool {
        let wanted = normalized(search)
        return matches(player, search: search) || normalized(player.displayName).contains(wanted)
            || player.societyID.contains(wanted)
    }
}
