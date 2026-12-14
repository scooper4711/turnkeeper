import PaintedSkins
import SwiftUI
import TurnkeeperKit

/// The report sheet's form: what the GM checks and fills in before Save or Report to Paizo.
struct ReportForm: View {
    @Binding var draft: ReportDraft
    /// The Org Play session reported, whose seats are the table (R14.24); nil once it is gone.
    let session: OrgPlaySession?
    @Environment(AppModel.self) private var model

    var body: some View {
        Form {
            PaintedSection {
                LabeledContent {
                    Text(draft.scenarioName).paintedValue()
                } label: {
                    Text("Scenario").paintedLabel()
                }
                ChipDatePicker(title: "Date", selection: $draft.date, components: .date)
            } footer: {
                if let lastReport { Text("This table was reported on \(lastReport.day).") }
            }
            PaintedSection {
                if let gmEditor { SessionGMRows(editor: gmEditor, identifiers: .sheet) }
            } header: {
                Text("Game Master")
            } footer: {
                // Whose report it is: a GM left at the event's default by mistake gets the credit (R13.2.1).
                if let gmNote { Text(gmNote).accessibilityIdentifier("reportGMNote") }
            }
            PaintedSection {
                ReportFlagsRow(flags: $draft.flags)
                if draft.reportsReputation { ReportReputationRow(reputation: $draft.tableReputation) }
            } footer: {
                Text("See the scenario's reporting notes for A to D.")
            }
            PaintedSection("Players") {
                ForEach($draft.players) { $player in
                    // A session's seats take their numbers here, and keep them (R14.24).
                    ReportPlayerRow(player: $player) { ReportPlayerNumberFields(player: $player) }
                }
            }
            if !draft.problems.isEmpty {
                PaintedSection("Before you can report") {
                    ForEach(draft.problems, id: \.self) {
                        Label($0, systemImage: "exclamationmark.triangle").paintedAlert { $0.foregroundStyle(.orange) }
                    }
                }
            }
            if hasFightInProgress {
                // Reporting deletes the session's fights (R14.9), so one still being run shouldn't go unseen.
                PaintedSection {
                    Label("The fight in progress will be closed.", systemImage: "flag.checkered")
                        .paintedValue()
                        .accessibilityIdentifier("reportClosesFight")
                }
            }
            PaizoAccountLine()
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

/// Reporting A to D, the scenario's checkboxes: toggles shown as buttons, chips on a painted sheet.
private struct ReportFlagsRow: View {
    @Binding var flags: ReportFlags

    var body: some View {
        LabeledContent {
            HStack {
                ForEach(ReportFlags.all, id: \.self) { letter in
                    Toggle(letter, isOn: $flags[letter]).paintedToggleChip().toggleStyle(.button)
                        .accessibilityLabel("Reporting \(letter)")
                }
            }
        } label: {
            Text("Reporting").paintedLabel()
        }
    }
}

/// The table's reputation, where the scenario reports one: a segmented picker, chips on a painted sheet, where the
/// row's label is drawn beside them.
private struct ReportReputationRow: View {
    @Binding var reputation: Int
    @PageSkin private var skin

    var body: some View {
        if skin == nil {
            picker
        } else {
            LabeledContent {
                picker.paintedChoice($reputation, options: ReportDraft.reputationChoices.map {
                    PaintedOption(value: $0, title: "\($0)")
                })
            } label: {
                Text("Reputation").paintedLabel()
            }
        }
    }

    private var picker: some View {
        Picker("Reputation", selection: $reputation) {
            ForEach(ReportDraft.reputationChoices, id: \.self) { Text("\($0)").tag($0) }
        }
        .pickerStyle(.segmented)
    }
}

/// One player: their name and numbers, and what was special about their session.
private struct ReportPlayerRow<Numbers: View>: View {
    @Binding var player: ReportedPlayer
    @ViewBuilder let numbers: () -> Numbers

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(player.name).paintedName()
                Spacer()
                numbers()
            }
            HStack {
                Toggle("Slow track", isOn: $player.isSlowTrack).paintedToggleChip()
                Toggle("Replay", isOn: $player.usesReplay).paintedToggleChip()
                Toggle("Died", isOn: $player.died).paintedToggleChip()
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
                .paintedField()
            Text("-").quiet()
            DigitsField(prompt: "Char #", limit: SocietyNumber.characterNumberLength, value: $player.characterNumber)
                .frame(maxWidth: 60)
                .accessibilityIdentifier("reportCharacterNumber.\(player.name)")
                .paintedField()
        }
        .font(.callout.monospacedDigit())
        .multilineTextAlignment(.trailing)
    }
}

/// Which Paizo Organized Play account the report goes in with, and where it is changed: Accounts (R13.7.1). The
/// sign-in itself is a step of the report, asked for only when paizo.com asks.
private struct PaizoAccountLine: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        PaintedSection {
            Text(line).font(.footnote).quiet()
                .accessibilityIdentifier("reportAccountLine")
        }
        .onAppear { model.paizoAccount.refresh() }
    }

    private var line: String {
        let account = if case .signedIn(let email?) = model.paizoAccount.state {
            "Reports go to paizo.com as \(email). To change the account, or sign out, use \(Self.accounts)."
        } else {
            "Turnkeeper asks for your Paizo Organized Play email and password when you report, or sign in "
                + "beforehand in \(Self.accounts)."
        }
        return account
    }

    /// Where Accounts is.
    #if os(macOS)
    private static let accounts = "Turnkeeper Settings (⌘,)"
    #else
    private static let accounts = "Accounts… in the Campaigns ⋯ menu"
    #endif
}
