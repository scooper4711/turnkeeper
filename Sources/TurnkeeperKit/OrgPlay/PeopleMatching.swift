import Bestiary
import Foundation

/// The people *Who's here?* offers for a session (R14.12), in three groups shown in this order.
public struct WhosHereChoices: Sendable, Hashable {
    /// Seated at this event before, the regulars: the one seated last first.
    public var atThisEvent: [OrgPlayPlayer] = []
    /// Seated elsewhere within the last year, the one seated last first.
    public var seenRecently: [OrgPlayPlayer] = []
    /// Everyone else, by name.
    public var everyoneElse: [OrgPlayPlayer] = []

    /// All three groups in the order they are offered.
    public var all: [OrgPlayPlayer] { atThisEvent + seenRecently + everyoneElse }
}

/// A search over People, so the GM can type "anna", "Anna " or "Ánna" alike.
public enum PeopleText {
    /// The text folded for comparing: no case, no accents, and runs of white space as one space, trimmed.
    public static func normalized(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
            .split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    /// Whether a person's name or any of their characters' names holds the search; an empty search matches all.
    static func matches(_ player: OrgPlayPlayer, search: String) -> Bool {
        let search = normalized(search)
        guard !search.isEmpty else { return true }
        return ([player.name] + player.characters.map(\.name)).contains { normalized($0).contains(search) }
    }
}

public extension OrgPlayPlayer {
    /// Me as GM: never offered as a player, and never deleted, since the seeded ID couldn't be made again.
    var isGM: Bool { isMe || id == Self.meID }

    /// The name People shows: the player's, else, for one moved in without a player name, their first character's.
    var displayName: String { name.isEmpty ? characters.first?.name ?? "" : name }
}

public extension Library {
    /// The people to offer for a session of an event (R14.12), less Me as GM, filtered by a search over player and
    /// character names. Seen recently means seated within a year of `now`.
    func whosHereChoices(campaignID: UUID, search: String, now: Date = Date()) -> WhosHereChoices {
        choices(campaignID: campaignID, matching: { PeopleText.matches($0, search: search) }, now: now)
    }

    /// The people to offer for a session (R14.12), as for its event, less the people already seated in it.
    func whosHereChoices(in session: OrgPlaySession, search: String, now: Date = Date()) -> WhosHereChoices {
        let seated = Set(session.seats.map(\.playerID))
        return choices(campaignID: session.campaignID,
                       matching: { !seated.contains($0.id) && PeopleText.matches($0, search: search) }, now: now)
    }

    /// The people with this player name, compared without case, accents or extra spaces (R14.5). Two or more mean
    /// the caller asks which one: a name alone never picks between them.
    func orgPlayPlayers(named name: String) -> [OrgPlayPlayer] {
        let wanted = PeopleText.normalized(name)
        guard !wanted.isEmpty else { return [] }
        return seatablePlayers.filter { PeopleText.normalized($0.name) == wanted }
    }

    /// The character a person last sat down with, for seating them with one tap: the newest session's seat, else
    /// their last character.
    func lastCharacter(of player: OrgPlayPlayer) -> OrgPlayCharacter? {
        lastCharacter(of: player, among: player.characters)
    }

    /// The character of a game a person last sat down with (R14.12): of their characters for that game and the ones
    /// without a known game, the newest session's seat, else the last. Nil when they have none for the game, and
    /// the GM is asked for a new character.
    func lastCharacter(of player: OrgPlayPlayer, in game: Game) -> OrgPlayCharacter? {
        lastCharacter(of: player, among: player.characters(in: game))
    }

    private func lastCharacter(of player: OrgPlayPlayer, among characters: [OrgPlayCharacter]) -> OrgPlayCharacter? {
        let seats = orgPlaySessions.filter { !$0.isDeleted }
            .sorted(by: { OrgPlaySession.isLater($0, than: $1) })
            .flatMap(\.seats).filter { $0.playerID == player.id }
        let ids = Set(characters.map(\.id))
        if let seat = seats.first(where: { ids.contains($0.characterID) }) {
            return characters.first { $0.id == seat.characterID }
        }
        return characters.last
    }

    /// Everyone in People but Me as GM, by name.
    internal var seatablePlayers: [OrgPlayPlayer] {
        orgPlayPlayers.filter { !$0.isDeleted && !$0.isGM }
            .sorted { $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending }
    }

    /// The seatable people who match, in the three groups of *Who's here?*.
    private func choices(
        campaignID: UUID, matching isOffered: (OrgPlayPlayer) -> Bool, now: Date
    ) -> WhosHereChoices {
        let yearAgo = Self.yearBefore(now)
        var choices = WhosHereChoices()
        for player in seatablePlayers where isOffered(player) {
            if player.campaignIDs.contains(campaignID) {
                choices.atThisEvent.append(player)
            } else if let seated = player.lastSeatedAt, seated >= yearAgo {
                choices.seenRecently.append(player)
            } else {
                choices.everyoneElse.append(player)
            }
        }
        choices.atThisEvent.sort(by: Self.seatedLastFirst)
        choices.seenRecently.sort(by: Self.seatedLastFirst)
        return choices
    }

    internal static func yearBefore(_ date: Date) -> Date {
        Calendar(identifier: .gregorian).date(byAdding: .year, value: -1, to: date) ?? date
    }

    /// The one seated last first; people seated at the same time, or never, by name, so the order never rests on
    /// how the sort treats ties.
    internal static func seatedLastFirst(_ first: OrgPlayPlayer, _ second: OrgPlayPlayer) -> Bool {
        let (firstSeated, secondSeated) = (first.lastSeatedAt ?? .distantPast, second.lastSeatedAt ?? .distantPast)
        guard firstSeated == secondSeated else { return firstSeated > secondSeated }
        return first.displayName.localizedStandardCompare(second.displayName) == .orderedAscending
    }
}
