import SwiftUI
import TurnkeeperKit

/// The report sheet's form: what the GM checks and fills in before Save or Report to Paizo.
struct ReportForm: View {
    @Binding var draft: ReportDraft
    /// The Org Play session reported, whose seats are the table (R14.24); nil once it is gone.
    let session: OrgPlaySession?
    /// Told when the GM signs out, so the sheet's page, which may be signed in to paizo.com, is replaced.
    let signedOut: () -> Void
    @Environment(AppModel.self) private var model

    var body: some View {
        Form {
            Section {
                LabeledContent("Scenario", value: draft.scenarioName)
                DatePicker("Date", selection: $draft.date, displayedComponents: .date)
            } footer: {
                if let lastReport { Text("This table was reported on \(lastReport.day).") }
            }
            Section {
                if let gmEditor { SessionGMRows(editor: gmEditor, identifiers: .sheet) }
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
                    // A session's seats take their numbers here, and keep them (R14.24).
                    ReportPlayerRow(player: $player) { ReportPlayerNumberFields(player: $player) }
                }
            }
            if !draft.problems.isEmpty {
                Section("Before you can report") {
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
            PaizoAccountSection(signedOut: signedOut)
        }
        .formStyle(.grouped)
    }

    /// The GM rows' editor, which chooses as the session's page does (R14.8); nil once the session is gone.
    private var gmEditor: SessionGMEditor? {
        guard let session else { return nil }
        let library = model.library
        let rule = library.gmRule(of: session)
        let choice = draft.gmChoice(by: rule)
        let person = choice == .me ? nil : library.gmPerson(societyID: draft.gmSocietyID)
        let people = SessionGMPeople(offered: library.gmPeople, shown: person,
                                     credits: library.creditCharacters(of: person, in: session)) { picked in
            draft.reportFor(gm: picked)
        }
        // Without an Org Play ID on My Card, an empty GM ID reads as Me, so Another GM is held by the rows until
        // the first digit is typed; the field always writes to the draft (#333).
        return SessionGMEditor(rule: rule, choice: choice, credits: library.gmCreditCharacters(of: session),
                               otherGMID: $draft.gmSocietyID, creditNumber: $draft.gmCharacterNumber,
                               canHoldNoOtherGM: rule.meID.isEmpty, people: people) { draft.choose($0, by: rule) }
    }

    /// Whose ID the report goes in under, against Me as GM.
    private var gmNote: String? {
        draft.sessionGMNote(meID: model.library.me?.societyID)
    }

    private var hasFightInProgress: Bool {
        session.map { !model.library.fights(of: $0).inProgress.isEmpty } ?? false
    }

    private var lastReport: SessionReport? {
        model.library.lastReport(scenarioID: draft.scenarioID, partyID: draft.partyID)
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
                Text("Not signed in. Turnkeeper asks for your Paizo email and password when you report.")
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
