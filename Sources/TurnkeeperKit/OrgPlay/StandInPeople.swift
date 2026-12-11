import Foundation

// Stand-ins never become people (R14.25.2): a trial run's, and a table's members nobody named.

public extension PartyMember {
    /// Whether a name is a stand-in's: "Player 2", as a new table's members are named, or a trial run's "Character 2".
    static func isStandInName(_ name: String) -> Bool {
        ["Player ", "Character "].contains { prefix in
            name.hasPrefix(prefix) && Int(name.dropFirst(prefix.count)) != nil
        }
    }
}

extension PartyMember {
    /// A stand-in: a member with a stand-in's name and nothing that makes them someone, no player, Org Play ID,
    /// character number, sheet, link or notes. A move-in leaves them out of People.
    var isStandIn: Bool {
        Self.isStandInName(name) && playerName.isBlank && societyID.isBlank && characterNumber.isBlank
            && sheet == nil && link == nil && notes.isBlank
    }
}

extension Library {
    /// When the stand-ins an earlier move-in put in People are deleted: just after they were made, the same on
    /// every device, so any real change to one, from any device, wins over the deletion.
    static let standInsDeletedAt = OrgPlayAdoption.movedInAt.addingTimeInterval(1)

    /// Deletes the people an earlier move-in made from stand-ins (R14.25.2), only while nothing else is known of them:
    /// made by a move-in and never changed since, no name, Org Play ID or notes, one character with a stand-in's name
    /// and nothing more, and no seat in any session. Every device decides alike. Returns true when any was deleted.
    mutating func deleteStandInPeople() -> Bool {
        let seated = Set(orgPlaySessions.flatMap(\.seats).map(\.playerID))
        let strays = Set(orgPlayPlayers.filter { $0.isMovedInStandIn && !seated.contains($0.id) }.map(\.id))
        mark(\.orgPlayPlayers, Self.standInsDeletedAt) { strays.contains($0.id) }
        return !strays.isEmpty
    }
}

private extension OrgPlayPlayer {
    var isMovedInStandIn: Bool {
        guard !isDeleted, !isMe, modifiedAt == OrgPlayAdoption.movedInAt, lastSeatedAt == nil,
              name.isBlank, societyID.isBlank, notes.isBlank, removedCharacters.isEmpty,
              characters.count == 1, let character = characters.first else { return false }
        return character.isStandIn
            && id == OrgPlayAdoption.playerID(societyID: "", playerName: "", characterName: character.name)
    }
}

private extension OrgPlayCharacter {
    var isStandIn: Bool {
        PartyMember.isStandInName(name) && characterNumber.isBlank && faction.isBlank && link == nil && sheet == nil
    }
}

private extension String {
    var isBlank: Bool { trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
}
