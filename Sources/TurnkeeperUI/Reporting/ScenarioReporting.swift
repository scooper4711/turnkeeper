import SwiftUI
import TurnkeeperKit

/// Report to Paizo for the party chosen on a scenario's page (R13.1): off, with what is missing under it, until
/// that table can be reported.
struct ReportButtonRow: View {
    let scenario: Scenario
    let partyID: UUID?
    @Environment(AppModel.self) private var model

    var body: some View {
        let holdups = model.library.reportReadiness(of: scenario, partyID: partyID)
        VStack(alignment: .leading, spacing: 6) {
            Button("Report to Paizo…", systemImage: "paperplane") {
                model.reportTarget = ReportTarget(scenarioID: scenario.id, partyID: partyID)
            }
            .buttonStyle(.bordered)
            .disabled(!holdups.isEmpty)
            .accessibilityIdentifier("reportToPaizo")
            ForEach(holdups, id: \.self) {
                Label($0, systemImage: "exclamationmark.triangle").font(.footnote).foregroundStyle(.orange)
            }
        }
    }
}

/// The tables whose session of the scenario has been reported to Paizo, and when; nothing until one has.
struct ReportedTablesSection: View {
    let scenarioID: UUID
    @Environment(AppModel.self) private var model

    var body: some View {
        let tables = model.library.reportedTables(of: scenarioID)
        if !tables.isEmpty {
            Section("Reported to Paizo") {
                ForEach(tables) { table in
                    ReportedTableRow(table: table, line: line(of: table)) {
                        // Also takes the report off its session, which can then be reported again (R14.23).
                        model.library.forgetReports(scenarioID: scenarioID, partyID: table.partyID)
                    }
                }
            }
            .accessibilityIdentifier("reportedTables")
        }
    }

    /// A session's report goes by its session, "Fri, Dec 4 · The Handmaiden's Gaze", since its table isn't saved;
    /// a table's by the table's name and the day.
    private func line(of table: ReportedTable) -> String {
        guard let session = model.library.orgPlaySession(reportedAs: table.partyID, scenarioID: scenarioID) else {
            return table.line
        }
        let scenarioName = model.scenario(session.scenarioID)?.name ?? "Deleted scenario"
        return "\(OrgPlayDay.short(session.day)) · \(scenarioName)"
    }
}

/// One reported table's line, which can be removed when the report went wrong (R13.12.1). Removing asks first, and
/// says that paizo.com keeps its session.
private struct ReportedTableRow: View {
    let table: ReportedTable
    let line: String
    let remove: () -> Void
    @State private var isAsking = false

    var body: some View {
        HStack {
            Label {
                // Who was reported, in paizo.com's words: the table's members may have changed since (R13.12.2).
                VStack(alignment: .leading, spacing: 2) {
                    Text(line)
                    Group {
                        Text(table.gm)
                        Text(table.players)
                    }
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                }
            } icon: {
                Image(systemName: "checkmark.seal")
            }
            #if os(macOS)
            Spacer()
            Button("Remove…", systemImage: "trash", action: ask)
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
                .help("Remove this line")
            #endif
        }
        #if os(iOS)
        // No destructive role: the row stays until the GM confirms.
        .swipeActions(edge: .trailing) {
            Button("Remove", systemImage: "trash", action: ask).tint(.red)
        }
        #endif
        .contextMenu {
            Button("Remove…", systemImage: "trash", role: .destructive, action: ask)
        }
        .alert("Remove this line?", isPresented: $isAsking) {
            Button("Remove", role: .destructive, action: remove)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Turnkeeper forgets that it reported this table. The session on paizo.com isn't deleted: "
                 + "change or delete it there.")
        }
    }

    private func ask() {
        isAsking = true
    }
}
