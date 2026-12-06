import PaintedSkins
import TurnkeeperKit
import SwiftUI

/// A campaign's scenarios (with their encounters), parties and saved fights.
struct CampaignContentView: View {
    /// The planner passes the library's current copy, so editing the campaign redraws this list.
    let campaign: Campaign
    @Environment(AppModel.self) private var model
    @State private var isAddingScenario = false

    var body: some View {
        @Bindable var model = model
        List(selection: $model.selection) {
            Section {
                ForEach(model.library.scenarios(in: campaign.id)) { scenario in
                    ScenarioRows(scenario: scenario, scenarioTitle: campaign.scenarioTitle)
                }
                Button("Add \(campaign.scenarioTitle)", systemImage: "plus") { isAddingScenario = true }
                    .plannerAddRow()
            } header: {
                Text("\(campaign.scenarioTitle)s").plannerListTitle()
            }
            Section {
                ForEach(shownParties) { party in
                    Label { PlannerName("\(party.name) · level \(party.level)") } icon: {
                        Image(systemName: "person.3")
                    }
                        .partyIconInset()
                        .plannerRow(selected: model.selection == .party(party.id))
                        .tag(PlannerSelection.party(party.id))
                        .contextMenu {
                            ExportButton(item: .party(party.id), campaignID: campaign.id)
                            Button("Delete", systemImage: "trash", role: .destructive) {
                                model.library.deleteParty(party.id)
                            }
                        }
                }
                if campaign.allowsMultipleParties || shownParties.isEmpty {
                    Button("Add Party", systemImage: "plus") { model.addParty(to: campaign.id) }
                        .plannerAddRow()
                }
            } header: {
                Text(campaign.allowsMultipleParties ? "Parties" : "Party").plannerListTitle()
            }
            SavedFightsSection(campaignID: campaign.id)
        }
        .skinnedPage()
        .renamableTitle(campaign.name, rename: rename)
        .sheet(isPresented: $isAddingScenario) { NewScenarioSheet(campaign: campaign).unpaintedSheet() }
    }

    /// Outside Society play only the first party shows; any others are kept, not deleted.
    private var shownParties: [Party] { model.shownParties(in: campaign.id) }

    private func rename(_ name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, var current = model.library.campaigns.first(where: { $0.id == campaign.id })
        else { return }
        current.name = trimmed
        model.library.save(current)
    }
}

private extension View {
    /// A scenario's name in the headline font; painted rows set the type of every row.
    func scenarioNameFont() -> some View { modifier(ScenarioNameFont()) }

    /// The party icon is wider than most, and on the iPad it reaches past the rounded end of the row's selection
    /// highlight; a little room on the left keeps it inside.
    @ViewBuilder
    func partyIconInset() -> some View {
        #if os(iOS)
        padding(.leading, 6)
        #else
        self
        #endif
    }

    /// On the iPad the title can be tapped to rename; on the Mac, Rename… is in the sidebar's menu.
    @ViewBuilder
    func renamableTitle(_ title: String, rename: @escaping (String) -> Void) -> some View {
        #if os(iOS)
        navigationTitle(Binding(get: { title }, set: rename))
            .toolbarRole(.editor)
        #else
        navigationTitle(title)
        #endif
    }
}

/// Export…, in the menu of a scenario, an encounter or a party: opens the export dialog with that one checked.
private struct ExportButton: View {
    let item: PlannerSelection
    let campaignID: UUID
    @Environment(AppModel.self) private var model

    var body: some View {
        Button("Export…", systemImage: "square.and.arrow.up") { model.beginExport(of: item, in: campaignID) }
    }
}

/// A scenario and its encounters, indented under it.
private struct ScenarioRows: View {
    let scenario: Scenario
    let scenarioTitle: String
    @Environment(AppModel.self) private var model
    /// Collapsed scenarios on this device, as comma-separated IDs. New scenarios start expanded.
    @AppStorage("collapsedScenarios") private var collapsed = ""

    var body: some View {
        HStack {
            Button {
                toggle()
            } label: {
                Image(systemName: "chevron.right")
                    .skinInk(.primary) { $0 }
                    .rotationEffect(.degrees(isExpanded ? 90 : 0))
                    .frame(width: 20)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(isExpanded ? "Collapse \(scenario.name)" : "Expand \(scenario.name)")
            Label {
                PlannerName(scenario.name)
            } icon: {
                CoverImage(url: scenario.coverURL, height: 28, holdsHeight: false)
            }
            .scenarioNameFont()
            Spacer()
            if !isExpanded {
                Text("\(model.library.encounters(in: scenario.id).count)").quiet()
            }
        }
        .plannerRow(selected: model.selection == .scenario(scenario.id))
        .tag(PlannerSelection.scenario(scenario.id))
        .contextMenu {
            AddEncounterMenu(scenarioID: scenario.id)
            Button("Add Handout", systemImage: "doc.richtext") { model.addHandout(to: scenario.id) }
            PawnSheetItem(scenario: scenario, encounters: model.library.encounters(in: scenario.id),
                          title: scenario.name)
            ExportButton(item: .scenario(scenario.id), campaignID: scenario.campaignID)
            if model.offersReport(scenario) {
                Button("Report to Paizo…", systemImage: "paperplane") {
                    model.reportTarget = ReportTarget(scenarioID: scenario.id)
                }
            }
            Button("Delete \(scenarioTitle)", systemImage: "trash", role: .destructive) {
                model.library.deleteScenario(scenario.id)
            }
        }
        if isExpanded { contents }
    }

    @ViewBuilder
    private var contents: some View {
        ForEach(model.library.encounters(in: scenario.id)) { encounter in
            Label { PlannerName(encounter.name) } icon: { Image(systemName: encounter.symbolName) }
                .plannerRow(selected: model.selection == .encounter(encounter.id), look: .banner, indent: 28)
                .tag(PlannerSelection.encounter(encounter.id))
                .contextMenu {
                    // A subsystem has no creatures to make pawns of.
                    if encounter.subsystemKind == nil {
                        PawnSheetItem(scenario: scenario, encounters: [encounter],
                                      title: "\(scenario.name): \(encounter.name)")
                    }
                    ExportButton(item: .encounter(encounter.id), campaignID: scenario.campaignID)
                    Button("Delete Encounter", systemImage: "trash", role: .destructive) {
                        model.library.deleteEncounter(encounter.id)
                    }
                }
        }
        AddEncounterMenu(scenarioID: scenario.id) {
            Label("Add Encounter", systemImage: "plus").fillingRow()
        }
        // The look of the plain button beside it.
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .plannerAddRow(indent: 28)
        ForEach(model.library.handouts(in: scenario.id)) { handout in
            HandoutRow(handout: handout)
                .plannerRow(selected: model.selection == .handout(handout.id), look: .banner, indent: 28)
                .tag(PlannerSelection.handout(handout.id))
        }
        Button("Add Handout", systemImage: "doc.badge.plus") { model.addHandout(to: scenario.id) }
            .plannerAddRow(indent: 28)
    }

    private var collapsedIDs: Set<String> { Set(collapsed.split(separator: ",").map(String.init)) }
    private var isExpanded: Bool { !collapsedIDs.contains(scenario.id.uuidString) }

    private func toggle() {
        var ids = collapsedIDs
        if isExpanded { ids.insert(scenario.id.uuidString) } else { ids.remove(scenario.id.uuidString) }
        withAnimation { collapsed = ids.sorted().joined(separator: ",") }
    }
}

/// Fights to continue, and finished ones to look back at.
/// A handout in its scenario. Deleting one that a subsystem's card shows as its picture asks first, naming the cards.
private struct HandoutRow: View {
    let handout: Handout
    @Environment(AppModel.self) private var model
    @State private var uses: [PictureUse] = []

    /// Asking while some card uses the handout; closing the question forgets them.
    private var isAsking: Binding<Bool> {
        Binding(get: { !uses.isEmpty }, set: { isShown in if !isShown { uses = [] } })
    }

    var body: some View {
        Label { PlannerName(handout.name) } icon: { Image(systemName: "doc.richtext") }
            .contextMenu {
                Button("Delete Handout", systemImage: "trash", role: .destructive) {
                    let found = model.library.pictureUses(of: handout.id)
                    if found.isEmpty { model.library.deleteHandout(handout.id) } else { uses = found }
                }
            }
            .confirmationDialog("Delete “\(handout.name)”?", isPresented: isAsking, titleVisibility: .visible) {
                Button("Delete Handout", role: .destructive) { model.library.deleteHandout(handout.id) }
            } message: {
                Text(uses.warning)
            }
    }
}

private struct SavedFightsSection: View {
    let campaignID: UUID
    @Environment(AppModel.self) private var model

    var body: some View {
        let sessions = model.library.sessions(in: campaignID)
        let unfinished = sessions.filter { !$0.isFinished }
        let finished = sessions.filter(\.isFinished).prefix(10)
        if !unfinished.isEmpty {
            Section {
                ForEach(unfinished) { session in row(session, detail: "round \(max(session.round, 1))") }
            } header: {
                Text("Fights in progress").plannerListTitle()
            }
        }
        if !finished.isEmpty {
            Section {
                ForEach(Array(finished)) { session in row(session, detail: "over") }
            } header: {
                Text("Finished fights").plannerListTitle()
            }
        }
    }

    private func row(_ session: CombatSession, detail: String) -> some View {
        Button {
            model.resumeCombat(session.id)
        } label: {
            LabeledContent {
                Text(detail).quiet()
            } label: {
                PlannerName(session.name)
            }
        }
        .plannerRow(selected: false)
        .contextMenu {
            Button("Delete", systemImage: "trash", role: .destructive) { model.library.deleteSession(session.id) }
        }
    }
}

private struct ScenarioNameFont: ViewModifier {
    @Environment(\.skin) private var skin

    func body(content: Content) -> some View {
        if skin.id == .flat { content.font(.headline) } else { content }
    }
}
