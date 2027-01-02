import FightRules
import PaintedSkins
import TurnkeeperKit
import SwiftUI

/// What an infiltration plan sets beyond its obstacles: the objectives in order, each needing some of its obstacles,
/// Awareness's thresholds and the total that fails it, and the rounds.
struct InfiltrationSections: View {
    let editing: PlanEditing
    /// The players GM Core's Awareness hint is worked out for.
    private let players = 4

    var body: some View {
        objectivesSection
        awarenessSection
        edgeSection
        RoundsSection(editing: editing)
    }

    /// A plain `Section`, its rows on the face numbered by hand: swiping and dragging keep the form's own.
    private var objectivesSection: some View {
        let objectives = editing.plan.objectives
        let warnings = editing.plan.objectiveWarnings
        let count = objectives.count + 1 + warnings.count
        return Section {
            ForEach(Array(objectives.enumerated()), id: \.element.id) { index, objective in
                row(objective)
                    .paintedRow(index, of: count, in: "objectives")
            }
            .onDelete { offsets in
                remove(Set(offsets.map { editing.plan.objectives[$0].id }))
            }
            .onMove { source, destination in
                editing.change { $0.objectives.move(fromOffsets: source, toOffset: destination) }
            }
            // A swipe or drag can't wait for the reset alert (#378); the context menu still removes an objective.
            .deleteDisabled(editing.isBeingRun)
            .moveDisabled(editing.isBeingRun)
            Button("Add Objective", systemImage: "plus") { editing.change { $0.addObjective() } }
                .paintedButton()
                .paintedRow(objectives.count, of: count, in: "objectives")
            ForEach(Array(warnings.enumerated()), id: \.element) { index, warning in
                Label(warning, systemImage: "exclamationmark.triangle")
                    .paintedWarning()
                    .foregroundStyle(.orange)
                    .paintedRow(objectives.count + 1 + index, of: count, in: "objectives")
            }
        } header: {
            Text("Objectives").paintedSectionHeader()
        } footer: {
            Text("In order. Each player moves to the next objective once they have overcome the number of its "
                + "obstacles it needs; offer more obstacles than that, so they can choose.")
                .paintedSectionFooter()
        }
    }

    private func row(_ objective: Objective) -> some View {
        VStack(alignment: .leading) {
            PlanTextField(title: "Objective", prompt: "Into the vault", axis: .horizontal,
                          asksFirst: editing.isBeingRun, text: objectiveBinding(objective.id, \.name))
                .paintedField()
            AdjacentStepper(label: "Needs \(objective.obstaclesNeeded) of its obstacles",
                            value: objectiveBinding(objective.id, \.obstaclesNeeded), range: 1...20)
        }
        .contentShape(Rectangle())
        .contextMenu {
            Button("Remove Objective", systemImage: "trash", role: .destructive) { remove([objective.id]) }
        }
    }

    /// Removes objectives from the plan, asking first if that would reset a run in progress.
    private func remove(_ ids: Set<UUID>) {
        editing.change { $0.removeObjectives(ids) }
    }

    @ViewBuilder
    private var awarenessSection: some View {
        if let awareness = editing.plan.track(.awareness) {
            PaintedSection {
                EndPointStepper(editing: editing, track: awareness)
                ThresholdRows(editing: editing, role: .awareness)
            } header: {
                Text("Awareness Points")
            } footer: {
                Text("Failures and each round's end raise Awareness. GM Core: it usually fails the infiltration at "
                    + "twice the Infiltration Points the party needs\(suggestion).")
            }
        }
    }

    private var edgeSection: some View {
        PaintedSection {
            AdjacentStepper(label: "\(editing.plan.edgePointsFromPreparation) Edge Points from preparation",
                            value: editing.binding { $0.edgePointsFromPreparation }
                                set: { plan, value in plan.edgePointsFromPreparation = value },
                            range: 0...20)
        } header: {
            Text("Edge Points")
        } footer: {
            Text("What the party gained preparing. On the board, Edge Point turns a failure into a success and "
                + "spends one; change the total there with − and + as the party gains or loses them.")
        }
    }

    /// " (16 for 4 players)", or nothing while no objective has obstacles.
    private var suggestion: String {
        let suggested = editing.plan.suggestedAwarenessEnd(players: players)
        return suggested > 0 ? " (\(suggested) for \(players) players)" : ""
    }

    private func objectiveBinding<Value>(_ id: UUID, _ path: WritableKeyPath<Objective, Value>) -> Binding<Value> {
        editing.binding { plan in
            (plan.objectives.first { $0.id == id } ?? Objective(name: ""))[keyPath: path]
        } set: { plan, value in
            guard let index = plan.objectives.firstIndex(where: { $0.id == id }) else { return }
            plan.objectives[index][keyPath: path] = value
        }
    }
}
