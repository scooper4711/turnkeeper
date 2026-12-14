import Foundation

public extension Library {
    /// Saves what the GM edited on a person's page (R14.13.6) to the draft's own person as they are stored now,
    /// whoever the page shows by then, and reads the
    /// person back into the draft. The field still being typed in is left out: it is saved when it is left. A
    /// change of Me as GM's Org Play ID also goes to the events that named the old one (R14.3.1). My Card before
    /// there is a Me is saved as Me, the first time something is filled in on it (R14.3.1). Returns whether
    /// anything was saved; nothing is for a person who is gone.
    @discardableResult
    mutating func save(_ draft: inout PersonDraft, except typing: PersonField? = nil) -> Bool {
        let playerID = draft.playerID
        let active = orgPlayPlayers.first { $0.id == playerID && !$0.isDeleted }
        guard let stored = active ?? (playerID == OrgPlayPlayer.meID ? OrgPlayPlayer.myCard : nil) else {
            return false
        }
        let edited = draft.applied(to: stored, except: typing)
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
