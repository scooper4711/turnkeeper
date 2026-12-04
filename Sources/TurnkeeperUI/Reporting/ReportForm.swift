import SwiftUI
import TurnkeeperKit

/// The report sheet's form: what the GM checks and fills in before Submit.
struct ReportForm: View {
    @Binding var draft: ReportDraft
    let parties: [Party]
    let lastReport: SessionReport?
    /// Told when the GM signs out, so the sheet's page, which may be signed in to paizo.com, is replaced.
    let signedOut: () -> Void
    @Environment(AppModel.self) private var model

    var body: some View {
        Form {
            Section {
                LabeledContent("Scenario", value: draft.scenarioName)
                Picker("Table", selection: table) {
                    ForEach(parties) { Text($0.name).tag($0.id) }
                }
                DatePicker("Date", selection: $draft.date, displayedComponents: .date)
            } footer: {
                if let lastReport { Text("This table was reported on \(lastReport.day).") }
            }
            Section("Game Master") {
                LabeledContent("Org Play ID") {
                    DigitsField(prompt: "Org Play ID", limit: SocietyNumber.organizedPlayIDLength,
                                value: $draft.gmSocietyID)
                }
                LabeledContent("Character getting credit") {
                    DigitsField(prompt: "Char #", limit: SocietyNumber.characterNumberLength,
                                value: $draft.gmCharacterNumber)
                }
            }
            Section {
                LabeledContent("Reporting") {
                    HStack {
                        ForEach(ReportFlags.all, id: \.self) { letter in
                            Toggle(letter, isOn: $draft.flags[letter]).toggleStyle(.button)
                                .accessibilityLabel("Reporting \(letter)")
                        }
                    }
                }
                if draft.reportsReputation {
                    Picker("Reputation", selection: $draft.tableReputation) {
                        ForEach(ReportDraft.reputationChoices, id: \.self) { Text("\($0)").tag($0) }
                    }
                    .pickerStyle(.segmented)
                }
            } footer: {
                Text("See the scenario's reporting notes for A to D.")
            }
            Section("Players") {
                ForEach($draft.players) { ReportPlayerRow(player: $0) }
            }
            if !draft.problems.isEmpty {
                Section("Before you can submit") {
                    ForEach(draft.problems, id: \.self) {
                        Label($0, systemImage: "exclamationmark.triangle").foregroundStyle(.orange)
                    }
                }
            }
            PaizoAccountSection(signedOut: signedOut)
        }
        .formStyle(.grouped)
    }

    /// Choosing another table changes the players and keeps the rest.
    private var table: Binding<UUID> {
        Binding(get: { draft.partyID },
                set: { id in
                    guard let party = parties.first(where: { $0.id == id }) else { return }
                    draft.choose(party)
                    if let last = model.library.lastReport(scenarioID: draft.scenarioID, partyID: id) {
                        draft.prefill(from: last)
                    }
                })
    }
}

/// One player: their name and numbers, and what was special about their session.
private struct ReportPlayerRow: View {
    @Binding var player: ReportedPlayer

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(player.name)
                Spacer()
                Text(numbers).font(.caption).monospacedDigit().foregroundStyle(.secondary)
            }
            HStack {
                Toggle("Slow track", isOn: $player.isSlowTrack)
                Toggle("Replay", isOn: $player.usesReplay)
                Toggle("Died", isOn: $player.died)
            }
            .toggleStyle(.button)
            .font(.caption)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(player.name)
    }

    private var numbers: String {
        let missing = player.societyID.isEmpty || player.characterNumber.isEmpty
        return missing ? "No Org Play number" : "\(player.societyID)-\(player.characterNumber)"
    }
}

/// The Paizo account the reports are sent with, kept in the Keychain, and Sign Out to forget it.
private struct PaizoAccountSection: View {
    let signedOut: () -> Void
    @Environment(AppModel.self) private var model
    @State private var email = ""
    @State private var problem = ""

    var body: some View {
        Section {
            if email.isEmpty {
                Text("Not signed in. Turnkeeper asks for your Paizo email and password when you submit.")
                    .foregroundStyle(.secondary)
            } else {
                LabeledContent("Signed in as", value: email)
                Button("Sign Out", role: .destructive, action: signOut)
            }
            if !problem.isEmpty {
                Label(problem, systemImage: "exclamationmark.triangle").foregroundStyle(.orange)
            }
        } header: {
            Text("Paizo account")
        } footer: {
            Text("Turnkeeper signs in to paizo.com for each report and fills in its reporting form for you.")
        }
        .onAppear(perform: read)
    }

    private func read() {
        email = model.paizoCredentials.load()?.email ?? ""
    }

    /// Forgets the account. If the Keychain won't, the account stays shown: it is still kept.
    private func signOut() {
        do {
            try model.paizoCredentials.delete()
            problem = ""
            signedOut()
        } catch {
            problem = "The password is still kept: \(error.localizedDescription)"
        }
        read()
    }
}
