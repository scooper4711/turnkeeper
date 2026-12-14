import Foundation

public extension Library {
    /// Saves what the GM edited on a person's page (R14.13.6) to the draft's own person as they are stored now,
    /// whoever the page shows by then, and reads the
    /// person back into the draft. The field still being typed in is left out: it is saved when it is left. Me as
    /// GM's Org Play ID goes the way `setGMSocietyID` writes it. Returns whether anything was saved; nothing is
    /// for a person who is gone.
    @discardableResult
    mutating func save(_ draft: inout PersonDraft, except typing: PersonField? = nil) -> Bool {
        let playerID = draft.playerID
        guard let stored = orgPlayPlayers.first(where: { $0.id == playerID && !$0.isDeleted }) else { return false }
        let edited = draft.applied(to: stored, except: typing)
        let isChanged = edited != stored
        if isChanged {
            if edited.isGM { moveDefaultGMID(from: stored.societyID, to: edited.societyID) }
            save(edited)
        }
        draft.rebase(on: orgPlayPlayers.first { $0.id == playerID } ?? stored, keeping: typing)
        return isChanged
    }

    /// Sets Me as GM's Org Play ID (R14.3.1), the one way it is written after moving in: from Me's page and from an
    /// event's Default GM Org Play ID, which show the same number. Makes Me as GM when there is none yet; an empty
    /// ID then makes no one. The Society events whose Default GM Org Play ID was Me's old one take the new one, so
    /// a corrected ID is corrected there too, for the builds that still report from it; an event with another
    /// GM's ID, or none, keeps it.
    mutating func setGMSocietyID(_ typed: String) {
        let societyID = SocietyNumber.digits(typed, limit: SocietyNumber.organizedPlayIDLength)
        guard var gm = me else {
            if !societyID.isEmpty { save(OrgPlayPlayer.gm(societyID: societyID)) }
            return
        }
        guard gm.societyID != societyID else { return }
        moveDefaultGMID(from: gm.societyID, to: societyID)
        gm.societyID = societyID
        save(gm)
    }

    /// Gives the events that named Me's old Org Play ID as their Default GM the new one. An emptied ID changes no
    /// event: the events keep what they had.
    private mutating func moveDefaultGMID(from old: String, to new: String) {
        guard !old.isEmpty, !new.isEmpty, old != new else { return }
        for var event in campaigns where !event.isDeleted && event.defaultGMID == old {
            event.defaultGMID = new
            save(event)
        }
    }
}
