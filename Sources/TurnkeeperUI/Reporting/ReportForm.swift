import SwiftUI
import TurnkeeperKit

/// What the report form hands up to its sheet, which builds the drafts.
struct ReportFormActions {
    /// Switches to another table.
    let chooseTable: (Party) -> Void
    /// Forgets what is kept for the table and starts from a fresh draft.
    let startOver: () -> Void
    /// Told when the GM signs out, so the sheet's page, which may be signed in to paizo.com, is replaced.
    let signedOut: () -> Void
}

/// The report sheet's form: what the GM checks and fills in before Submit.
struct ReportForm: View {
    @Binding var draft: ReportDraft
    let parties: [Party]
    /// The Org Play session reported, whose seats are the table, so there is no table to choose (R14.24).
    let session: OrgPlaySession?
    let actions: ReportFormActions
    @Environment(AppModel.self) private var model

    var body: some View {
        Form {
            Section {
                LabeledContent("Scenario", value: draft.scenarioName)
                if session == nil {
                    Picker("Table", selection: table) {
                        ForEach(parties) { Text($0.name).tag($0.id) }
                    }
                }
                DatePicker("Date", selection: $draft.date, displayedComponents: .date)
                if let kept { KeptEntryRow(kept: kept, startOver: actions.startOver) }
            } footer: {
                if let lastReport { Text("This table was reported on \(lastReport.day).") }
            }
            Section {
                LabeledContent("Org Play ID") {
                    DigitsField(prompt: "Org Play ID", limit: SocietyNumber.organizedPlayIDLength,
                                value: $draft.gmSocietyID)
                }
                LabeledContent("Character getting credit") {
                    DigitsField(prompt: "Char #", limit: SocietyNumber.characterNumberLength,
                                value: $draft.gmCharacterNumber)
                }
            } header: {
                Text("Game Master")
            } footer: {
                // Whose report it is: a GM left at the event's default by mistake gets the credit (R13.2.1).
                if let gmNote { Text(gmNote).accessibilityIdentifier("reportGMNote") }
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
                ForEach($draft.players) { $player in
                    // A session's seats take their numbers here, and keep them (R14.24); a table's come from it.
                    if session == nil {
                        ReportPlayerRow(player: $player) { ReportPlayerNumbersText(player: player) }
                    } else {
                        ReportPlayerRow(player: $player) { ReportPlayerNumberFields(player: $player) }
                    }
                }
            }
            if !draft.problems.isEmpty {
                Section("Before you can submit") {
                    ForEach(draft.problems, id: \.self) {
                        Label($0, systemImage: "exclamationmark.triangle").foregroundStyle(.orange)
                    }
                }
            }
            if hasFightInProgress {
                // Reporting deletes the session's fights (R14.9), so one still being run shouldn't go unseen.
                Section {
                    Label("The fight in progress will be closed.", systemImage: "flag.checkered")
                        .accessibilityIdentifier("reportClosesFight")
                }
            }
            PaizoAccountSection(signedOut: actions.signedOut)
        }
        .formStyle(.grouped)
    }

    /// Whose ID the report goes in under: for a session against Me as GM, else against the event's default GM.
    private var gmNote: String? {
        session == nil ? draft.gmNote : draft.sessionGMNote(meID: model.library.me?.societyID)
    }

    private var hasFightInProgress: Bool {
        session.map { !model.library.fights(of: $0).inProgress.isEmpty } ?? false
    }

    private var lastReport: SessionReport? {
        model.library.lastReport(scenarioID: draft.scenarioID, partyID: draft.partyID)
    }

    /// What is kept of this table's sheet, from now or from an earlier time it was open (R13.14).
    private var kept: ReportDraftStore.Kept? {
        model.reportDrafts.kept(scenarioID: draft.scenarioID, partyID: draft.partyID)
    }

    /// Choosing another table shows that table's own sheet: what is kept for it, or a fresh one.
    private var table: Binding<UUID> {
        Binding(get: { draft.partyID },
                set: { id in
                    if let party = parties.first(where: { $0.id == id }) { actions.chooseTable(party) }
                })
    }
}

/// Says that what was entered is kept, and since when, with Start Over to forget it (R13.14.1). It is there so a
/// date or a checkbox from another day doesn't come back unseen.
private struct KeptEntryRow: View {
    let kept: ReportDraftStore.Kept
    let startOver: () -> Void

    var body: some View {
        HStack {
            Text("What you entered on \(ReportDraft.day(kept.savedAt)) is kept until the table is reported.")
                .font(.footnote)
                .foregroundStyle(.secondary)
            Spacer()
            // Bordered: a borderless button is plain text on the Mac, and nobody would press it.
            Button("Start Over", action: startOver)
                .buttonStyle(.bordered)
                .controlSize(.small)
                .accessibilityIdentifier("reportStartOver")
        }
    }
}

/// One player: their name and numbers, and what was special about their session.
private struct ReportPlayerRow<Numbers: View>: View {
    @Binding var player: ReportedPlayer
    @ViewBuilder let numbers: () -> Numbers

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(player.name)
                Spacer()
                numbers()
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
}

/// A table member's numbers, which are entered on the table: "123456-2001", or that there is none.
private struct ReportPlayerNumbersText: View {
    let player: ReportedPlayer

    var body: some View {
        Text(numbers).font(.caption).monospacedDigit().foregroundStyle(.secondary)
    }

    private var numbers: String {
        let missing = player.societyID.isEmpty || player.characterNumber.isEmpty
        return missing ? "No Org Play number" : "\(player.societyID)-\(player.characterNumber)"
    }
}

/// A seat's Org Play ID and character number, typed at report time when the GM didn't have them at the table
/// (R14.5); they go to the person when the sheet closes (R14.12.4).
private struct ReportPlayerNumberFields: View {
    @Binding var player: ReportedPlayer

    var body: some View {
        HStack(spacing: 8) {
            DigitsField(prompt: "Org Play ID", limit: SocietyNumber.organizedPlayIDLength, value: $player.societyID)
                .frame(maxWidth: 110)
                .accessibilityIdentifier("reportSocietyID.\(player.name)")
            Text("-").foregroundStyle(.secondary)
            DigitsField(prompt: "Char #", limit: SocietyNumber.characterNumberLength, value: $player.characterNumber)
                .frame(maxWidth: 60)
                .accessibilityIdentifier("reportCharacterNumber.\(player.name)")
        }
        .font(.callout.monospacedDigit())
        .multilineTextAlignment(.trailing)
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
