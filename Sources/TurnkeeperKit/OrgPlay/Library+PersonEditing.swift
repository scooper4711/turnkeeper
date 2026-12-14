import Foundation

public extension Library {
    /// Saves what the GM edited on a person's page (R14.13.6) to the draft's own person as they are stored now,
    /// whoever the page shows by then, and reads the
    /// person back into the draft. The field still being typed in is left out: it is saved when it is left. A
    /// change of Me as GM's Org Play ID also goes to the events that named the old one (R14.3.1), and an emptied
    /// one is put back while an event names it. My Card before there is a Me is saved as Me, the first time
    /// something is filled in on it (R14.3.1). Returns whether anything was saved; nothing is for a person who
    /// is gone.
    @discardableResult
    mutating func save(_ draft: inout PersonDraft, except typing: PersonField? = nil) -> Bool {
        let playerID = draft.playerID
        let active = orgPlayPlayers.first { $0.id == playerID && !$0.isDeleted }
        guard let stored = active ?? (playerID == OrgPlayPlayer.meID ? OrgPlayPlayer.myCard : nil) else {
            return false
        }
        var edited = draft.applied(to: stored, except: typing)
        if emptiesNamedGMID(edited, of: stored) { edited.societyID = stored.societyID }
        let isChanged = edited != stored
        if isChanged {
            if edited.isGM { moveDefaultGMID(from: stored.societyID, to: edited.societyID) }
            save(edited)
        }
        draft.rebase(on: orgPlayPlayers.first { $0.id == playerID } ?? stored, keeping: typing)
        return isChanged
    }

    /// The Org Play ID a Society event's sessions report under, unless a session names another GM (R13.4): the
    /// event's own Default GM Org Play ID, else Me as GM's. Empty when neither has one.
    func defaultGMSocietyID(of event: Campaign) -> String {
        event.defaultGMID.isEmpty ? me?.societyID ?? "" : event.defaultGMID
    }

    /// Whether an edit empties Me as GM's Org Play ID while an event still names it as its Default GM. Such an
    /// event would keep the old ID when a new one is typed afterward, since nothing ties the two any more, and
    /// its sessions report from the event's ID (R13.4). So the ID is put back, as an emptied character name is:
    /// the GM types the new ID over the old one.
    private func emptiesNamedGMID(_ edited: OrgPlayPlayer, of stored: OrgPlayPlayer) -> Bool {
        guard edited.isGM, edited.societyID.isEmpty, !stored.societyID.isEmpty else { return false }
        return campaigns.contains { !$0.isDeleted && $0.defaultGMID == stored.societyID }
    }

    /// Gives the events that named Me's old Org Play ID as their Default GM the new one, so a corrected ID is
    /// corrected where it was the same number. An event with another GM's ID, or none, keeps it, and an emptied
    /// ID changes no event.
    private mutating func moveDefaultGMID(from old: String, to new: String) {
        guard !old.isEmpty, !new.isEmpty, old != new else { return }
        for var event in campaigns where !event.isDeleted && event.defaultGMID == old {
            event.defaultGMID = new
            save(event)
        }
    }
}
