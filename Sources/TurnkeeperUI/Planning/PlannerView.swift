import PaintedSkins
import TurnkeeperKit
import SwiftUI

/// Campaigns on the left, the selected campaign's scenarios and parties in the middle, and the selected
/// scenario, encounter or party on the right.
struct PlannerView: View {
    @Environment(AppModel.self) private var model
    /// Scan Form for the sessions' rows and pages: one for the planner, as their pickers come up over it.
    @State private var formScan = FormScan()
    /// Read out here: inside the split view a narrow column is compact on an iPad too.
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        NavigationSplitView {
            CampaignSidebar(saysNoCampaign: sizeClass == .compact && model.library.activeCampaigns.isEmpty)
                .navigationSplitViewColumnWidth(min: 200, ideal: 240)
        } content: {
            if model.isShowingPeople {
                PeopleListView()
                    .navigationSplitViewColumnWidth(min: 260, ideal: 320)
            } else if let campaign = model.selectedCampaign {
                CampaignContentView(campaign: campaign)
                    .navigationSplitViewColumnWidth(min: 260, ideal: 320)
            } else if !model.library.activeCampaigns.isEmpty {
                NoCampaignView()
            }
        } detail: {
            // Flat until a page paints itself with `paintedPage()` (#336), so one not painted yet is as before.
            PlannerDetail().environment(\.skin, .flat)
        }
        .formScanHost(formScan)
        .alert(pendingTitle, isPresented: pendingBinding, presenting: model.pendingPlanChange) { pending in
            Button("Change and Reset", role: .destructive) { model.confirm(pending) }
            Button.cancel()
        } message: { _ in
            Text(pendingMessage)
        }
        .alert("The plan or party has changed since this fight was set up.", isPresented: outdatedBinding,
               presenting: model.outdatedFight) { fight in
            Button("Keep This Fight") { model.keepSetup(of: fight) }.keyboardShortcut(.defaultAction)
            Button("Use New Plan", role: .destructive) { model.useNewPlan(for: fight) }
            Button.cancel()
        } message: { _ in
            Text("Use New Plan starts over from the plan. Anything you changed on the board is lost.")
        }
    }

    private var outdatedBinding: Binding<Bool> {
        Binding(get: { model.outdatedFight != nil }, set: { if !$0 { model.outdatedFight = nil } })
    }

    private var isPendingRun: Bool {
        let sessionID = model.pendingPlanChange?.sessionID
        return model.library.sessions.first { $0.id == sessionID }?.subsystem != nil
    }

    private var pendingTitle: String {
        isPendingRun ? "This encounter is being run." : "A fight is in progress for this encounter."
    }

    private var pendingMessage: String {
        isPendingRun ? "Changing its plan will end that run."
            : "Changing its creatures or events will reset that fight."
    }

    private var pendingBinding: Binding<Bool> {
        Binding(get: { model.pendingPlanChange != nil }, set: { if !$0 { model.pendingPlanChange = nil } })
    }
}

/// The detail column for the current selection.
private struct PlannerDetail: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        switch model.selection {
        case let .scenario(id):
            if let scenario = model.scenario(id) { ScenarioView(scenario: scenario) } else { empty }
        case let .encounter(id):
            if let encounter = model.encounter(id) { editor(for: encounter) } else { empty }
        case let .handout(id):
            if let handout = model.handout(id) { HandoutView(handout: handout) } else { empty }
        case let .party(id):
            if let party = model.party(id) { PartyEditorView(party: party) } else { empty }
        case let .orgPlaySession(id):
            if let session = model.orgPlaySession(id) { OrgPlaySessionView(session: session) } else { empty }
        case .orgPlayPlayer:
            if let player = model.selectedPerson { OrgPlayPlayerView(player: player) } else { empty }
        case nil:
            empty
        }
    }

    @ViewBuilder
    private func editor(for encounter: Encounter) -> some View {
        if let kind = encounter.subsystemKind {
            SubsystemEditorView(encounter: encounter, kind: kind)
        } else {
            EncounterEditorView(encounter: encounter)
        }
    }

    /// Without a campaign this column says so: it is the only one on an iPad mini held upright.
    @ViewBuilder
    private var empty: some View {
        if model.library.activeCampaigns.isEmpty && !model.isShowingPeople {
            NoCampaignView().boardSkin(for: model.game)
        } else {
            ContentUnavailableView("Nothing selected", systemImage: "list.bullet.rectangle",
                                   description: Text(model.isShowingPeople ? "Choose a person."
                                                         : "Choose a scenario, encounter or party."))
        }
    }
}
