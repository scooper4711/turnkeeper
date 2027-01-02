import FightRules
import PaintedSkins
import SwiftUI
import TurnkeeperKit

/// Plans an encounter that is a subsystem: per difficulty, its totals, targets, rounds and events.
struct SubsystemEditorView: View {
    static let newerVersionMessage = "This encounter needs a newer Turnkeeper."

    let encounter: Encounter
    let kind: SubsystemKind

    var body: some View {
        if SubsystemKind.available.contains(kind) {
            SubsystemForm(encounter: encounter, kind: kind)
        } else {
            ContentUnavailableView(Self.newerVersionMessage, systemImage: kind.symbolName)
                .navigationTitle(encounter.name)
        }
    }
}

private struct SubsystemForm: View {
    let encounter: Encounter
    let kind: SubsystemKind
    @Environment(AppModel.self) private var model
    @State private var selection = RunSelection()
    @State private var editingEvent: EncounterEvent?
    @State private var editedTarget: SubsystemTarget?

    var body: some View {
        let current = model.encounter(encounter.id) ?? encounter
        let editing = editing(current)
        Form {
            EncounterDetailsSection(encounter: current)
            PaintedSection {
                DifficultyControls(encounter: current, selection: $selection)
            }
            if kind == .victoryPoints {
                // A field's unsaved text belongs to one difficulty of one encounter.
                VictoryPointSections(editing: editing).id("\(current.id) \(selection.label)")
            }
            if kind == .chase {
                ChaseSections(editing: editing).id("\(current.id) \(selection.label)")
            }
            if kind == .influence {
                InfluenceSections(editing: editing)
            }
            if kind == .research {
                ResearchSections(editing: editing)
            }
            if kind == .infiltration {
                InfiltrationSections(editing: editing)
            }
            SubsystemTargetsSection(editing: editing, editedTarget: $editedTarget)
            // Round events can't fire where there are no rounds.
            if kind != .research {
                EventsSection(encounter: current, label: selection.label, editingEvent: $editingEvent)
            }
            PlayersSeeSection(editing: editing)
        }
        .formStyle(.grouped)
        .navigationTitle(current.name)
        .toolbar { ToolbarItem { SubsystemRulesButton(kind: kind) } }
        // Inside the skin, so Rules and Run are on its plates in the painted bar; their dialogs are the system's.
        .runsEncounter(current, selection: $selection)
        // Before the sheets below, which paint themselves.
        .paintedPage()
        .sheet(item: $editedTarget) { target in
            targetEditor(target, in: current.scenarioID, editing: editing)
        }
        .sheet(item: $editingEvent) { event in
            EventEditor(event: event, slots: [], allowedTriggers: [.startOfRound, .endOfRound]) { saved in
                model.editVariant(encounterID: encounter.id, variantLabel: selection.label) { $0.setEvent(saved) }
            }
        }
    }

    /// An NPC's editor follows the influence stat block; other kinds edit an obstacle or a check.
    @ViewBuilder
    private func targetEditor(_ target: SubsystemTarget, in scenarioID: UUID, editing: PlanEditing) -> some View {
        if kind == .influence {
            NPCEditor(scenarioID: scenarioID, target: target) { saved in editing.change { $0.setTarget(saved) } }
        } else if kind == .research {
            ResearchTopicEditor(target: target) { saved in editing.change { $0.setTarget(saved) } }
        } else {
            SubsystemTargetEditor(kind: kind, target: target, objectives: editing.plan.objectives,
                                  hasPursuer: editing.plan.chase?.style != .beatTheClock) { saved in
                editing.change { $0.setTarget(saved) }
            }
        }
    }

    private func editing(_ current: Encounter) -> PlanEditing {
        let label = selection.label
        let isBeingRun = model.isFightInProgress(encounterID: current.id, variantLabel: label)
        return PlanEditing(plan: current.variant(label).plan(of: kind), isBeingRun: isBeingRun) { [model] edit in
            model.editPlan(encounterID: current.id, variantLabel: label, edit: edit)
        }
    }
}

/// The plan a subsystem's editor shows, and the one way to change it.
@MainActor
struct PlanEditing {
    let plan: SubsystemPlan
    /// Whether a change asks first, because it would end a run in progress.
    let isBeingRun: Bool
    let change: (@escaping (inout SubsystemPlan) -> Void) -> Void

    /// A control's value in the plan.
    func binding<Value>(_ path: WritableKeyPath<SubsystemPlan, Value>) -> Binding<Value> {
        binding { $0[keyPath: path] } set: { $0[keyPath: path] = $1 }
    }

    /// A control's value that takes more than a property to read or write.
    func binding<Value>(get: @escaping (SubsystemPlan) -> Value,
                        set: @escaping (inout SubsystemPlan, Value) -> Void) -> Binding<Value> {
        Binding { get(plan) } set: { value in change { set(&$0, value) } }
    }
}

private struct PlayersSeeSection: View {
    let editing: PlanEditing

    var body: some View {
        PaintedSection("Players see") {
            PaintedToggle("The checks' DCs", isOn: editing.binding(\.showsDCsToPlayers))
            // Other kinds' targets have no points of their own to show.
            if editing.plan.kind.countsPointsOnTargets {
                PaintedToggle("How far along each \(editing.plan.kind.targetTitle.lowercased()) is",
                              isOn: editing.binding(\.showsPointsToPlayers))
            }
        }
    }
}
