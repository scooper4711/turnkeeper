import TurnkeeperKit
import SwiftUI

/// A scenario's details and the grid of every encounter at every difficulty, with XP and threat.
struct ScenarioView: View {
    let scenario: Scenario
    @Environment(AppModel.self) private var model
    @State private var partyID: UUID?

    var body: some View {
        Form {
            Section {
                if let cover = current.coverURL { CoverImage(url: cover, height: 160).frame(maxWidth: .infinity) }
                ScenarioNameField(text: nameBinding, campaign: model.campaign(scenario.campaignID)) { adventure in
                    update { $0.apply(adventure) }
                }
                .id(scenario.id)
                TextField("Levels", text: binding(\.levelRange), prompt: Text("1–4"))
                if isSociety { variantsRow }
                TextField("Notes", text: binding(\.notes), axis: .vertical).lineLimit(3...8)
            }
            ReportedTablesSection(scenarioID: scenario.id)
            Section {
                PartyPicker(campaignID: scenario.campaignID, partyID: $partyID)
                if isSociety {
                    ChallengePointsLine(scenario: scenario, party: model.party(partyID))
                }
                ScenarioGrid(scenario: scenario, party: model.party(partyID))
            } header: {
                Text("Encounters by difficulty")
            }
        }
        .formStyle(.grouped)
        .navigationTitle(scenario.name)
        .toolbar {
            AddEncounterMenu(scenarioID: scenario.id)
            if model.canReport(scenario) {
                Button("Report to Paizo…", systemImage: "paperplane") {
                    model.reportTarget = ReportTarget(scenarioID: scenario.id, partyID: partyID)
                }
                .accessibilityIdentifier("reportToPaizo")
            }
        }
        .onAppear { partyID = partyID ?? model.defaultParty(for: scenario.campaignID)?.id }
    }

    private var isSociety: Bool { model.isSociety(scenario.campaignID) }

    private var current: Scenario { model.scenario(scenario.id) ?? scenario }

    /// The name, which drops the cover when its code changes.
    private var nameBinding: Binding<String> {
        Binding(get: { current.name }, set: { name in update { $0.rename(to: name) } })
    }

    private var variantsRow: some View {
        HStack {
            TextField("Variants, comma separated", text: labelsBinding)
            Menu("Presets") {
                ForEach(VariantScheme.societyChoices, id: \.self) { scheme in
                    Button(scheme.title) { update { $0.variantLabels = scheme.labels } }
                }
            }
            .fixedSize()
        }
    }

    private func update(_ change: (inout Scenario) -> Void) {
        var edited = current
        change(&edited)
        model.library.save(edited)
    }

    private func binding(_ path: WritableKeyPath<Scenario, String>) -> Binding<String> {
        Binding(get: { current[keyPath: path] },
                set: { value in update { $0[keyPath: path] = value } })
    }

    private var labelsBinding: Binding<String> {
        Binding(get: { scenario.variantLabels.joined(separator: ", ") },
                set: { text in
                    let labels = text.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
                    update { $0.variantLabels = labels.filter { !$0.isEmpty } }
                })
    }
}

/// The tables whose session of the scenario has been reported to Paizo, and when; nothing until one has.
private struct ReportedTablesSection: View {
    let scenarioID: UUID
    @Environment(AppModel.self) private var model

    var body: some View {
        let lines = model.library.reportedTables(of: scenarioID)
        if !lines.isEmpty {
            Section("Reported to Paizo") {
                ForEach(lines, id: \.self) { Label($0, systemImage: "checkmark.seal") }
            }
            .accessibilityIdentifier("reportedTables")
        }
    }
}

/// Picks the party whose level and size the budgets use.
struct PartyPicker: View {
    let campaignID: UUID
    @Binding var partyID: UUID?
    @Environment(AppModel.self) private var model

    var body: some View {
        Picker("Party", selection: $partyID) {
            Text("None").tag(UUID?.none)
            ForEach(model.shownParties(in: campaignID)) { party in
                Text("\(party.name) (level \(party.level), \(party.presentMembers.count) PCs)")
                    .tag(UUID?.some(party.id))
            }
        }
    }
}

/// Rows are encounters, columns are difficulty variants; each cell shows a fight's XP and threat, or a subsystem's
/// kind, and can start it.
private struct ScenarioGrid: View {
    let scenario: Scenario
    let party: Party?
    @Environment(AppModel.self) private var model

    var body: some View {
        let encounters = model.library.encounters(in: scenario.id)
        let labels = model.shownVariantLabels(of: scenario)
        Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 10) {
            GridRow {
                Text("")
                ForEach(labels, id: \.self) { Text($0).font(.caption.bold()) }
            }
            ForEach(encounters) { encounter in
                GridRow {
                    Button(encounter.name) { model.selection = .encounter(encounter.id) }
                        .buttonStyle(.borderless)
                    ForEach(labels, id: \.self) { label in
                        if let kind = encounter.subsystemKind {
                            SubsystemCell(encounter: encounter, kind: kind, label: label, party: party)
                        } else {
                            cell(encounter, label)
                        }
                    }
                }
            }
        }
        if encounters.isEmpty {
            Text("No encounters yet.").foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private func cell(_ encounter: Encounter, _ label: String) -> some View {
        let variant = encounter.variant(label)
        if let party, !variant.slots.isEmpty {
            let budget = party.budget
            let experience = budget.experience(of: variant) { model.entry($0) }
            Button {
                model.startCombat(encounter: encounter, variantLabel: label, party: party)
            } label: {
                VStack(alignment: .leading) {
                    // Threat first: most tables level by milestone, so the XP is the detail (#192).
                    Text(budget.threat(forExperience: experience).rawValue.capitalized)
                    Text("\(experience) XP").font(.caption).monospacedDigit()
                    if model.inProgressSession(encounterID: encounter.id, variantLabel: label) != nil {
                        InProgressLabel()
                    }
                }
            }
            .buttonStyle(.borderless)
            .help("Run \(encounter.name) at \(label)")
        } else {
            Text(variant.slots.isEmpty ? "—" : "\(variant.slots.reduce(0) { $0 + $1.count }) creatures")
                .foregroundStyle(.secondary)
        }
    }
}

/// A subsystem at one difficulty: its kind and how many targets it has. A tap runs it.
private struct SubsystemCell: View {
    let encounter: Encounter
    let kind: SubsystemKind
    let label: String
    let party: Party?
    @Environment(AppModel.self) private var model

    var body: some View {
        let targets = encounter.variant(label).plan(of: kind).targets.count
        Button {
            model.startCombat(encounter: encounter, variantLabel: label, party: party)
        } label: {
            VStack(alignment: .leading) {
                Text(kind.title)
                if targets > 0 { Text(kind.targetCount(targets)).font(.caption) }
                if isInProgress { InProgressLabel() }
            }
        }
        .buttonStyle(.borderless)
        .disabled(!canRun)
        .help(help)
    }

    private var isInProgress: Bool {
        model.inProgressSession(encounterID: encounter.id, variantLabel: label) != nil
    }

    private var isAvailable: Bool { SubsystemKind.available.contains(kind) }

    private var canRun: Bool { isAvailable && (isInProgress || encounter.canRun(with: party)) }

    private var help: String {
        guard isAvailable else { return SubsystemEditorView.newerVersionMessage }
        return canRun ? "Run \(encounter.name) at \(label)" : encounter.needsPlayersMessage
    }
}

private struct InProgressLabel: View {
    var body: some View {
        Label("In progress", systemImage: "circle.fill")
            .font(.caption2)
            .foregroundStyle(.orange)
    }
}

/// "Challenge points: 16 CP → 16–18 CP" (or "Party points: 12 points → Base" for Easier, Base and Harder), or why
/// the points can't be worked out.
struct ChallengePointsLine: View {
    let scenario: Scenario?
    let party: Party?
    @Environment(AppModel.self) private var model

    var body: some View {
        if let scenario, let party, let scheme = scenario.pointScheme {
            let counted = model.countingTableBuddies(party, in: scenario)
            if let pick = scenario.difficulty(for: counted) {
                LabeledContent(scheme == .challengePoints ? "Challenge points" : "Party points",
                               value: pick.pointsText + buddies(counted) + (pick.label.map { " → \($0)" } ?? ""))
                if !party.presentTableBuddies.isEmpty && counted.presentTableBuddies.isEmpty {
                    Text("The Guide adds no pregens to adventures for level 7 and up, so Table Buddies aren't counted.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            } else {
                Text("Set the scenario's levels (such as 3–6) to work out challenge points.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
    }

    /// " (Ezren at level 3)" when Table Buddies count.
    private func buddies(_ party: Party) -> String {
        let names = party.presentTableBuddies.map { "\($0.name) at level \($0.level ?? party.level)" }
        return names.isEmpty ? "" : " (\(names.joined(separator: ", ")))"
    }
}
