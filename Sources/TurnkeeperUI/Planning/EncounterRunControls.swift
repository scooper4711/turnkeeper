import PaintedSkins
import TurnkeeperKit
import SwiftUI

// What the editors of a fight and of a subsystem share: the encounter's details, picking a difficulty and a party,
// and running what is planned.

/// The difficulty an editor shows and the party it would run with.
struct RunSelection: Equatable {
    var label = ""
    var partyID: UUID?
}

/// The encounter's name, location and notes.
struct EncounterDetailsSection: View {
    let encounter: Encounter
    @Environment(AppModel.self) private var model
    @PageSkin private var skin

    var body: some View {
        PaintedSection {
            TextField("Name", text: textBinding(\.name), prompt: skin.map { Text("Name").paintedPrompt(on: $0) })
                .titleEntry().fieldLabel("Name")
            TextField("Location", text: textBinding(\.location), prompt: Text("A3. Docks").paintedPrompt(on: skin))
                .titleEntry().fieldLabel("Location")
            TextField("Notes", text: textBinding(\.notes), prompt: skin.map { Text("Notes").paintedPrompt(on: $0) },
                      axis: .vertical)
                .lineLimit(2...10)
                .fieldLabel("Notes", stacked: true)
        }
    }

    private func textBinding(_ path: WritableKeyPath<Encounter, String>) -> Binding<String> {
        Binding(get: { (model.encounter(encounter.id) ?? encounter)[keyPath: path] },
                set: { value in
                    var edited = model.encounter(encounter.id) ?? encounter
                    edited[keyPath: path] = value
                    model.library.save(edited)
                })
    }
}

/// The rows that pick a difficulty and a party, saying why the encounter can't run with it.
struct DifficultyControls: View {
    let encounter: Encounter
    @Binding var selection: RunSelection
    @Environment(AppModel.self) private var model

    var body: some View {
        let scenario = model.scenario(encounter.scenarioID)
        let labels = scenario.map(model.shownVariantLabels) ?? []
        if labels.count > 1 {
            Picker("Difficulty", selection: $selection.label) {
                ForEach(labels, id: \.self) { Text($0).tag($0) }
            }
            .pickerStyle(.segmented)
            .paintedChoice($selection.label, options: labels.map { PaintedOption(value: $0, title: $0) })
            Menu("Copy from another difficulty") {
                ForEach(labels.filter { $0 != selection.label }, id: \.self) { source in
                    Button(source) { copy(from: source) }
                }
            }
            .paintedMenu()
        }
        RunTablePicker(scenario: scenario, tableID: $selection.partyID).paintedAccent(font: .system)
        if model.isSociety(scenario?.campaignID) {
            ChallengePointsLine(scenario: scenario, party: model.party(selection.partyID))
        }
        if !encounter.canRun(with: model.party(selection.partyID)) {
            Text(encounter.needsPlayersMessage).font(.footnote).quiet()
        }
    }

    private func copy(from source: String) {
        let target = selection.label
        model.changeVariant(encounterID: encounter.id, variantLabel: target) { [model, encounter] in
            guard var edited = model.encounter(encounter.id) else { return }
            edited.copyVariant(from: source, to: target)
            model.library.save(edited)
        }
    }
}

extension View {
    /// Run, or Resume, in the toolbar for the difficulty and party selected, which start as the ones the scenario
    /// calls for.
    func runsEncounter(_ encounter: Encounter, selection: Binding<RunSelection>) -> some View {
        modifier(EncounterRunner(encounter: encounter, selection: selection))
    }
}

private struct EncounterRunner: ViewModifier {
    let encounter: Encounter
    @Binding var selection: RunSelection
    @Environment(AppModel.self) private var model
    @State private var isConfirmingStartOver = false
    /// Research already open at another difficulty, which Run offers to open instead.
    @State private var researchElsewhere: CombatSession?

    private var scenario: Scenario? { model.scenario(encounter.scenarioID) }
    private var party: Party? { model.party(selection.partyID) }
    private var isSubsystem: Bool { encounter.subsystemKind != nil }

    func body(content: Content) -> some View {
        content
            .toolbar { runButton }
            .onAppear(perform: setUp)
            .onChange(of: encounter.id, setUp)
            .onChange(of: model.isSociety(scenario?.campaignID), setUp)
            .onChange(of: selection.partyID) { if let label = pickedLabel { selection.label = label } }
    }

    /// Run, or Resume when one is in progress, with Start Over in its menu.
    @ViewBuilder
    private var runButton: some View {
        if model.inProgressFight(encounterID: encounter.id, variantLabel: selection.label, table: party) != nil {
            Menu {
                Button("Start Over…", systemImage: "arrow.counterclockwise", role: .destructive) {
                    isConfirmingStartOver = true
                }
            } label: {
                Label("Resume", systemImage: "play.fill")
            } primaryAction: {
                model.run(encounter: encounter, variantLabel: selection.label, table: party)
            }
            .help("Return to the \(isSubsystem ? "run" : "fight") in progress at \(selection.label)")
            .confirmationDialog(isSubsystem ? "Start this encounter over?" : "Start this fight over?",
                                isPresented: $isConfirmingStartOver, titleVisibility: .visible) {
                Button("Start Over", role: .destructive) {
                    model.startOver(encounter: encounter, variantLabel: selection.label, table: party)
                }
            } message: {
                Text("The \(isSubsystem ? "run" : "fight") in progress ends, and a new one starts from the plan.")
            }
        } else {
            Button("Run", systemImage: "play.fill") {
                researchElsewhere = model.library.researchInProgress(encounterID: encounter.id,
                                                                     otherThan: selection.label)
                if researchElsewhere == nil {
                    model.run(encounter: encounter, variantLabel: selection.label, table: party)
                }
            }
            .disabled(!hasWhatItNeeds)
            .paintedButton(.primary)
            .confirmationDialog("This research is already in progress.", isPresented: isAskingAboutResearch,
                                titleVisibility: .visible) {
                Button("Open It") {
                    if let session = researchElsewhere { model.resumeCombat(session.id) }
                }
                Button("Start New Research") {
                    model.run(encounter: encounter, variantLabel: selection.label, table: party)
                }
            } message: {
                Text("\(encounter.name) is being researched at \(researchElsewhere?.variantLabel ?? ""). "
                    + "Research is kept from session to session; open it to go on.")
            }
            .help(hasWhatItNeeds || !isSubsystem ? "Start this encounter at \(selection.label)"
                  : encounter.needsPlayersMessage)
        }
    }

    private var isAskingAboutResearch: Binding<Bool> {
        Binding(get: { researchElsewhere != nil }, set: { isShown in if !isShown { researchElsewhere = nil } })
    }

    /// A fight needs creatures; a subsystem needs players.
    private var hasWhatItNeeds: Bool {
        isSubsystem ? encounter.canRun(with: party) : !encounter.variant(selection.label).slots.isEmpty
    }

    /// Picks the table, in a Society event the one with this encounter's newest unfinished fight, and the difficulty:
    /// that fight's, else the one the party's points call for, else the last one run. Outside Society play it
    /// is always the scenario's base one, so what is planned can't end up at a difficulty nobody can see.
    private func setUp() {
        selection.partyID = selection.partyID ?? model.startingRunTable(for: encounter, in: scenario)?.id
        selection.label = pickedLabel ?? scenario.map(startingLabel) ?? VariantScheme.single.labels[0]
    }

    private func startingLabel(_ scenario: Scenario) -> String {
        guard model.isSociety(scenario.campaignID) else { return scenario.baseVariantLabel }
        return scenario.startingVariantLabel(for: encounter, lastRun: model.library.lastRunVariantLabel(in: scenario))
    }

    private var pickedLabel: String? {
        guard let scenario, model.isSociety(scenario.campaignID) else { return nil }
        return model.runLabel(for: encounter, table: party, in: scenario)
    }
}
