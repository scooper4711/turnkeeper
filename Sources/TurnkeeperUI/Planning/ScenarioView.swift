import PaintedSkins
import TurnkeeperKit
import SwiftUI

/// A scenario's details and the grid of every encounter at every difficulty, with XP and threat. Painted in the
/// campaign's skin (R11.7); the cover keeps its own colors in a frame.
struct ScenarioView: View {
    let scenario: Scenario
    @Environment(AppModel.self) private var model
    @State private var partyID: UUID?
    /// The page's width, which decides whether the cover stands beside the fields (R12.4.1).
    @State private var width: CGFloat = 0

    var body: some View {
        Form {
            ScenarioDetailsSection(scenario: scenario, isWide: width >= ScenarioDetailsSection.wideWidth)
            if isSociety { ScenarioSessionsSection(scenario: scenario) }
            ReportedTablesSection(scenarioID: scenario.id)
            PaintedSection("Encounters by difficulty") {
                RunTablePicker(scenario: scenario, tableID: $partyID)
                if isSociety {
                    ChallengePointsLine(scenario: scenario, party: model.party(partyID))
                    RunForReportRow(tableID: partyID)
                }
                ScenarioGrid(scenario: scenario, party: model.party(partyID), highlighted: highlighted)
            }
        }
        .formStyle(.grouped)
        .paintedPage()
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .navigationTitle(scenario.name)
        .toolbar {
            AddEncounterMenu(scenarioID: scenario.id)
        }
        .onAppear { partyID = partyID ?? model.defaultRunTable(for: scenario)?.id }
        .onChange(of: scenario.id) { partyID = model.defaultRunTable(for: scenario)?.id }
    }

    private var isSociety: Bool { model.isSociety(scenario.campaignID) }

    /// The difficulty of the session the fights run for, which its column shows.
    private var highlighted: String? {
        model.orgPlaySession(table: partyID).flatMap(model.library.difficulty(of:))
    }
}

/// Picks the party whose level and size the budgets use, outside Society play.
struct PartyPicker: View {
    let campaignID: UUID
    @Binding var partyID: UUID?
    @Environment(AppModel.self) private var model

    var body: some View {
        Picker(selection: $partyID) {
            Text("None").tag(UUID?.none)
            ForEach(model.shownParties(in: campaignID)) { party in
                Text("\(party.name) (level \(party.level), \(party.presentMembers.count) PCs)")
                    .tag(UUID?.some(party.id))
            }
        } label: {
            Text("Party").paintedLabel { $0 }
        }
        .paintedAccent(font: .system)
    }
}

/// Rows are encounters, columns are difficulty variants; each cell shows a fight's XP and threat, or a subsystem's
/// kind, and can start it. An Org Play session highlights the difficulty it plays at and starts its own fights.
struct ScenarioGrid: View {
    let scenario: Scenario
    let party: Party?
    /// The column to highlight, an Org Play session's difficulty.
    var highlighted: String?
    /// Starts a fight of an encounter at a difficulty; nil for `AppModel.run` with the party.
    var start: ((Encounter, String) -> Void)?
    @Environment(AppModel.self) private var model

    var body: some View {
        let encounters = model.library.encounters(in: scenario.id)
        let labels = model.shownVariantLabels(of: scenario)
        Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 10) {
            GridRow {
                Text("")
                ForEach(labels, id: \.self) { label in
                    Text(label).painted { $0.paintedChip(selected: label == highlighted) } flat: {
                        $0.font(.caption.bold())
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(label == highlighted ? Color.accentColor.opacity(0.2) : .clear,
                                        in: Capsule())
                    }
                }
            }
            ForEach(encounters) { encounter in
                GridRow {
                    Button {
                        model.selection = .encounter(encounter.id)
                    } label: {
                        Text(encounter.name).paintedLabel { $0 }
                    }
                    .buttonStyle(.borderless)
                    ForEach(labels, id: \.self) { label in
                        if let kind = encounter.subsystemKind {
                            SubsystemCell(encounter: encounter, kind: kind, label: label, party: party,
                                          start: run)
                        } else {
                            cell(encounter, label)
                        }
                    }
                }
            }
        }
        if encounters.isEmpty {
            Text("No encounters yet.").quiet()
        }
    }

    @ViewBuilder
    private func cell(_ encounter: Encounter, _ label: String) -> some View {
        let variant = encounter.variant(label)
        if let party, !variant.slots.isEmpty {
            let budget = party.budget
            let experience = budget.experience(of: variant) { model.entry($0) }
            Button {
                run(encounter, label)
            } label: {
                VStack(alignment: .leading) {
                    // Threat first: most tables level by milestone, so the XP is the detail (#192).
                    Text(budget.threat(forExperience: experience).rawValue.capitalized).paintedLabel { $0 }
                    Text("\(experience) XP").font(.caption).monospacedDigit().paintedValue()
                    if model.inProgressFight(encounterID: encounter.id, variantLabel: label, table: party) != nil {
                        InProgressLabel()
                    }
                }
            }
            .buttonStyle(.borderless)
            .help("Run \(encounter.name) at \(label)")
            .accessibilityIdentifier("runFight.\(encounter.name).\(label)")
        } else {
            Text(variant.slots.isEmpty ? "—" : "\(variant.slots.reduce(0) { $0 + $1.count }) creatures")
                .quiet()
        }
    }

    private func run(_ encounter: Encounter, _ label: String) {
        if let start {
            start(encounter, label)
        } else {
            model.run(encounter: encounter, variantLabel: label, table: party)
        }
    }
}

/// A subsystem at one difficulty: its kind and how many targets it has. A tap runs it.
private struct SubsystemCell: View {
    let encounter: Encounter
    let kind: SubsystemKind
    let label: String
    let party: Party?
    let start: (Encounter, String) -> Void

    @Environment(AppModel.self) private var model

    var body: some View {
        let targets = encounter.variant(label).plan(of: kind).targets.count
        Button {
            start(encounter, label)
        } label: {
            VStack(alignment: .leading) {
                Text(kind.title).paintedLabel { $0 }
                if targets > 0 { Text(kind.targetCount(targets)).font(.caption).paintedValue() }
                if isInProgress { InProgressLabel() }
            }
        }
        .buttonStyle(.borderless)
        .disabled(!canRun)
        .help(help)
    }

    private var isInProgress: Bool {
        model.inProgressFight(encounterID: encounter.id, variantLabel: label, table: party) != nil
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
            if let pick = model.library.difficulty(of: scenario, for: counted) {
                let sessions = model.orgPlaySessionIndex
                let note = model.library.tableBuddiesNote(of: counted, in: sessions)
                LabeledContent {
                    Text(pick.pointsText + note + (pick.label.map { " → \($0)" } ?? "")).paintedValue()
                } label: {
                    Text(scheme == .challengePoints ? "Challenge points" : "Party points").paintedLabel()
                }
                if !model.library.presentTableBuddies(of: party, in: sessions).isEmpty
                    && model.library.presentTableBuddies(of: counted, in: sessions).isEmpty,
                   let uncounted = model.tableBuddyRuling(for: party, in: scenario).uncountedNote {
                    Text(uncounted).font(.footnote).quiet()
                }
            } else if model.library.levels(of: scenario).lowestLevel == nil {
                // Only a home campaign's scenario goes without levels: a Society one assumes them (R3.2a2).
                Text("Set the scenario's levels (such as 3–6) to work out challenge points.")
                    .font(.footnote).quiet()
            }
        }
    }
}
