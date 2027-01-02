import FightRules
import OrganizedPlay
import PaizoReporting
import Bestiary
import TurnkeeperKit
import Foundation
import TablesideShared

/// Planning changes: campaigns, parties, scenarios and encounters.
extension AppModel {
    @discardableResult
    func addCampaign(_ campaign: Campaign) -> Campaign {
        library.save(campaign)
        // A campaign outside organized play has exactly one party, so it starts with it.
        if !campaign.allowsMultipleParties { makeParty(in: campaign.id) }
        selectedCampaignID = campaign.id
        isShowingPeople = false
        selection = nil
        return campaign
    }

    func deleteCampaign(_ id: UUID) {
        library.deleteCampaign(id)
        if selectedCampaignID == id { selectedCampaignID = library.activeCampaign(preferring: nil)?.id }
        // While People shows, the page is a person's, who is in no campaign.
        if !isShowingPeople { selection = nil }
    }

    func addParty(to campaignID: UUID) {
        selection = .party(makeParty(in: campaignID).id)
    }

    @discardableResult
    private func makeParty(in campaignID: UUID) -> Party {
        let party = Party(campaignID: campaignID, name: "New party", level: 1,
                          members: (1...4).map { PartyMember(name: PartyMember.placeholderName(number: $0)) })
        saveTable(party)
        return party
    }

    /// Adds a scenario and selects it. A published adventure picked for it gives its code, levels and cover; the
    /// name stays as the field holds it, which is the adventure's title unless typed over afterward.
    func addScenario(to campaignID: UUID, name: String, labels: [String], adventure: PublishedAdventure? = nil) {
        // Outside organized play there is one version of each adventure, whatever labels came in.
        var scenario = Scenario(campaignID: campaignID, name: name,
                                variantLabels: isSociety(campaignID) ? labels : VariantScheme.single.labels)
        if let adventure {
            scenario.apply(adventure)
            scenario.name = name
        }
        scenario.sortIndex = (library.scenarios(in: campaignID).map(\.sortIndex).max() ?? 0) + 1
        library.save(scenario)
        selection = .scenario(scenario.id)
    }

    /// Adds a fight to a scenario, or a subsystem of a kind, and selects it.
    func addEncounter(to scenarioID: UUID, kind: SubsystemKind? = nil) {
        let encounter = Encounter.new(in: scenarioID, after: library.encounters(in: scenarioID), kind: kind)
        library.save(encounter)
        selection = .encounter(encounter.id)
    }

    func campaign(_ id: UUID?) -> Campaign? {
        library.campaigns.first { $0.id == id && !$0.isDeleted }
    }

    /// A table by ID: a saved party, else the in-memory table of an Org Play session's seats or of a trial run.
    func party(_ id: UUID?) -> Party? {
        library.parties.first { $0.id == id && !$0.isDeleted } ?? orgPlaySessionTable(id)
            ?? library.trialTable(id, in: trialTableIndex)
    }

    /// A party member by ID, from any party or session table; members are unique across them.
    func partyMember(_ id: UUID) -> PartyMember? {
        library.parties.lazy.filter { !$0.isDeleted }.flatMap(\.members).first { $0.id == id }
            ?? orgPlaySessionMember(id)
    }

    func scenario(_ id: UUID?) -> Scenario? {
        library.scenarios.first { $0.id == id && !$0.isDeleted }
    }

    func encounter(_ id: UUID?) -> Encounter? {
        library.encounters.first { $0.id == id && !$0.isDeleted }
    }

    /// The parties a campaign shows: all in Society play, else the first. Hidden ones are kept, not deleted.
    func shownParties(in campaignID: UUID) -> [Party] {
        library.shownParties(in: campaignID)
    }

    /// Whether a campaign is Society play; one that can't be found counts as it.
    func isSociety(_ campaignID: UUID?) -> Bool {
        library.isSociety(campaignID)
    }

    /// The difficulties a scenario shows: all of them in Society play, else its base one. The rest are kept.
    func shownVariantLabels(of scenario: Scenario) -> [String] {
        isSociety(scenario.campaignID) ? scenario.variantLabels : [scenario.baseVariantLabel]
    }

    /// The session a scenario's Report to Paizo reports (R13.1, R14.25): in a Society event its current session;
    /// nil without one, and in any other campaign, which offers no report.
    func reportableSession(of scenario: Scenario) -> OrgPlaySession? {
        guard isSociety(scenario.campaignID) else { return nil }
        return library.currentOrgPlaySession(of: scenario)
    }

    /// What the app uses in place of the demo's stand-ins: Warhorn, the Keychain, paizo.com and the clipboard. The
    /// report sheets' old file beside the library, which can hold players' Org Play IDs, is deleted.
    func useTheSystem(beside file: LibraryFile) {
        adventureSearch = WarhornCatalog(http: OutsideRequests.client)
        paizoCalls = .shared
        let password = PaizoPassword(store: KeychainCredentialStore(), settings: UserDefaultsStorage.standard)
        paizoAccount = PaizoOrganizedPlayAccount(password: password, calls: paizoCalls) {
            WebReportPage()
        }
        makeReportPage = { WebReportPage() }
        // A lookup gives a page ten seconds: a dying con network mustn't hold the queue (R14.30.4).
        characterLookups = CharacterLookups(client: PaizoCharacterLookup(
            password: password, calls: paizoCalls) { WebReportPage(loadLimit: .seconds(10)) })
        pasteboard = SystemImagePasteboard()
        ReportDraftStore.deleteLeftover(beside: file)
    }

    /// The party used for budgets: the campaign's first party, if any.
    func defaultParty(for campaignID: UUID?) -> Party? {
        campaignID.flatMap { library.parties(in: $0).first }
    }
}
