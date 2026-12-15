import TurnkeeperKit
import SwiftUI

/// Picks the table a scenario's fights run with: in a Society event Run for, elsewhere the party.
struct RunTablePicker: View {
    let scenario: Scenario?
    @Binding var tableID: UUID?
    @Environment(AppModel.self) private var model

    var body: some View {
        if let scenario, model.isSociety(scenario.campaignID) {
            RunForPicker(scenario: scenario, tableID: $tableID)
        } else {
            PartyPicker(campaignID: scenario?.campaignID ?? UUID(), partyID: $tableID)
        }
    }
}

/// Run for (R14.25): one of the scenario's sessions, "Sat, Dec 12, 2:00 PM · Playing", or No session (trial run), whose
/// stand-ins land the fight in Other fights.
struct RunForPicker: View {
    let scenario: Scenario
    @Binding var tableID: UUID?
    @Environment(AppModel.self) private var model

    var body: some View {
        Picker(selection: $tableID) {
            ForEach(model.runForSessions(of: scenario)) { session in
                Text("\(session.label()) · \(session.step.title)").tag(UUID?.some(session.tableID))
            }
            Text("No session (trial run)").tag(UUID?.some(scenario.trialTableID))
        } label: {
            Text("Run for").paintedLabel { $0 }
        }
        .paintedAccent(font: .system)
        .accessibilityIdentifier("runFor")
        .onChange(of: isPickable, initial: true) {
            if !isPickable { tableID = model.defaultRunTable(for: scenario)?.id }
        }
    }

    /// Whether the table picked is still offered: a session reported or deleted meanwhile isn't.
    private var isPickable: Bool {
        tableID == scenario.trialTableID || model.runForSessions(of: scenario).contains { $0.tableID == tableID }
    }
}

/// Report to Paizo on a Society scenario's page: the session run for, from its own sheet (R14.24). A trial run
/// reports nothing: its stand-ins are nobody's table.
struct RunForReportRow: View {
    let tableID: UUID?
    @Environment(AppModel.self) private var model

    var body: some View {
        if let session = model.orgPlaySession(table: tableID), session.reportID == nil {
            Button("Report to Paizo…", systemImage: "paperplane") { model.report(session) }
                // Before the Flat style: the one nearer the button wins.
                .paintedButton()
                .buttonStyle(.bordered)
                .accessibilityIdentifier("reportToPaizo")
        }
    }
}
