import TurnkeeperKit
import Foundation

/// What the sidebar's list selects: a campaign or event, or People (R14.13).
enum SidebarItem: Hashable {
    case campaign(UUID)
    case people
}

/// People as a place in the sidebar, and the moves between it and the campaigns.
extension AppModel {
    /// What the sidebar shows as selected. Under People the campaign stays as it was, so the skin stays its
    /// game's. Picking another campaign, or People, starts with nothing selected in it; a person already in view
    /// stays when the GM goes from an event's People to everyone.
    var sidebarItem: SidebarItem? {
        get { isShowingPeople ? .people : selectedCampaignID.map(SidebarItem.campaign) }
        set {
            guard newValue != sidebarItem else { return }
            switch newValue {
            case .people:
                showPeople()
            case let .campaign(id):
                isShowingPeople = false
                selectedCampaignID = id
                selection = nil
            case nil:
                isShowingPeople = false
                selectedCampaignID = nil
                selection = nil
            }
        }
    }

    /// Whether the sidebar has People: once there is a Society event, or anyone in People.
    var offersPeople: Bool {
        isShowingPeople || library.orgPlayPlayers.contains { !$0.isDeleted }
            || library.campaigns.contains { $0.isSociety && !$0.isDeleted }
    }

    /// Shows People in place of the campaign's list. A person on the page stays there; anything else leaves it.
    func showPeople() {
        isShowingPeople = true
        if case .orgPlayPlayer = selection { return }
        selection = nil
    }

    /// Shows a session's page in its event's list, from wherever the GM is: a person's page in People, another
    /// event, or the board's offer of Done Playing.
    func show(_ session: OrgPlaySession) {
        isShowingPeople = false
        selectedCampaignID = session.campaignID
        selection = .orgPlaySession(session.id)
    }

    /// After a merge: a page showing the person merged away shows the one kept instead.
    func showKept(_ merge: PeopleMerge, insteadOf removed: UUID) {
        if selection == .orgPlayPlayer(removed) { selection = .orgPlayPlayer(merge.player.id) }
    }

    /// After a person was deleted: their page, if it shows, is left.
    func leavePage(ofDeleted playerID: UUID) {
        if selection == .orgPlayPlayer(playerID) { selection = nil }
    }

    /// The person whose page is selected. My Card has a page before there is a Me: it makes Me when something is
    /// filled in (R14.13).
    var selectedPerson: OrgPlayPlayer? {
        guard case let .orgPlayPlayer(id) = selection else { return nil }
        return orgPlayPlayer(id) ?? (id == library.myCard.id ? library.myCard : nil)
    }

    /// Another page is selected: saves what was typed for the person shown before, and starts from the person shown
    /// now. No draft outlives its page, so an old one never overwrites what another device changed since (R14.12.4).
    func startPersonDraft() {
        savePersonDraft()
        personDraft = selectedPerson.map(PersonDraft.init)
    }

    /// Saves what the GM edited on a person's page (R14.13.6), leaving out the field still being typed in. The
    /// library is written only when something changed, so leaving a field untouched saves and syncs nothing.
    func savePersonDraft(except typing: PersonField? = nil) {
        guard var draft = personDraft else { return }
        var edited = library
        if edited.save(&draft, except: typing) { library = edited }
        personDraft = draft
    }
}
