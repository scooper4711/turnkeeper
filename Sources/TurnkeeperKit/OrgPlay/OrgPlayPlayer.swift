import Bestiary
import Foundation

/// A person who plays at the GM's Society tables (R14.3): the UI calls them People. Kept once for the whole library,
/// so a store regular who also comes to a con is one person.
public struct OrgPlayPlayer: LibraryRecord, Hashable {
    public var id = UUID()
    /// The player's own name, as the GM typed it. Empty for one moved in from a table without player names; the UI
    /// then shows their character's.
    public var name: String
    /// Their Organized Play ID; often typed only at report time.
    public var societyID = ""
    /// The GM's notes about the player, such as their Discord handle.
    public var notes = ""
    /// The device's owner, Me as GM (R14.3.1): their ID is the GM's, and their characters get GM credit.
    public var isMe = false
    public var characters: [OrgPlayCharacter] = []
    /// Characters taken out, so the removal carries across a sync.
    public var removedCharacters: [RemovedMember] = []
    /// The events this person was seated at, so an event's regulars come first.
    public var campaignIDs: [UUID] = []
    public var lastSeatedAt: Date?
    public var modifiedAt = Date()
    public var deletedAt: Date?
    public var sharedVersion: Date?
    public var sharedVersions: [Date]?

    public init(name: String, societyID: String = "") {
        self.name = name
        self.societyID = societyID
    }
}

/// One of a person's characters.
public struct OrgPlayCharacter: Codable, Sendable, Hashable, Identifiable {
    public var id = UUID()
    public var name: String
    /// The character's number under the player's Org Play ID, such as "2003".
    public var characterNumber = ""
    public var level: Int
    public var faction = ""
    /// Where its sheet came from, such as Demiplane, so it can be refreshed.
    public var link: CharacterLink?
    /// The imported character sheet, for its battle card.
    public var sheet: Creature?
    /// Max HP typed by the GM, shown on the card only.
    public var maxHitPoints: Int?
    /// When it last changed, so a sync keeps each character's latest edit. Stamped by `Library.save`.
    public var modifiedAt = Date.distantPast

    public init(name: String, level: Int) {
        self.name = name
        self.level = level
    }
}

extension OrgPlayPlayer {
    /// The person to save: characters that changed since `stored` are stamped `now`, and characters no longer kept
    /// are recorded as removed.
    func stampingCharacters(against stored: OrgPlayPlayer?, at now: Date) -> OrgPlayPlayer {
        var player = self
        let before = Dictionary(stored?.characters.map { ($0.id, $0) } ?? [], uniquingKeysWith: { first, _ in first })
        for index in player.characters.indices {
            var unstamped = player.characters[index]
            if let old = before[unstamped.id] {
                unstamped.modifiedAt = old.modifiedAt
                if unstamped == old { continue }
            }
            player.characters[index].modifiedAt = now
        }
        let kept = Set(player.characters.map(\.id))
        let removed = (stored?.characters ?? []).filter { !kept.contains($0.id) }
        player.removedCharacters += removed.map { RemovedMember(id: $0.id, removedAt: now) }
        player.removedCharacters.removeAll { kept.contains($0.id) }
        return player
    }

    /// Two devices' edits of the same person: `newer`'s name, ID and notes, each character's latest version,
    /// characters added on either side, and characters removed on either side after their last edit left out. The
    /// events and the last seating are combined.
    static func merging(newer: OrgPlayPlayer, older: OrgPlayPlayer) -> OrgPlayPlayer {
        var player = newer
        let removals = Dictionary((newer.removedCharacters + older.removedCharacters).map { ($0.id, $0.removedAt) },
                                  uniquingKeysWith: max)
        let olderCharacters = Dictionary(older.characters.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let newerIDs = Set(newer.characters.map(\.id))
        let characters = newer.characters.map { character in
            olderCharacters[character.id].map { $0.modifiedAt > character.modifiedAt ? $0 : character } ?? character
        } + older.characters.filter { !newerIDs.contains($0.id) }
        player.characters = characters.filter { character in
            removals[character.id].map { $0 < character.modifiedAt } ?? true
        }
        let kept = Set(player.characters.map(\.id))
        player.removedCharacters = removals.filter { !kept.contains($0.key) }
            .map { RemovedMember(id: $0.key, removedAt: $0.value) }
            .sorted { $0.id.uuidString < $1.id.uuidString }
        player.campaignIDs = newer.campaignIDs + older.campaignIDs.filter { !newer.campaignIDs.contains($0) }
        player.lastSeatedAt = [newer.lastSeatedAt, older.lastSeatedAt].compactMap(\.self).max()
        return player
    }
}
