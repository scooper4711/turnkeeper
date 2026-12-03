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

    private var objectivesSection: some View {
        Section {
            ForEach(editing.plan.objectives) { objective in
                VStack(alignment: .leading) {
                    TextField("Objective", text: objectiveBinding(objective.id, \.name), prompt: Text("Into the vault"))
                    AdjacentStepper(label: "Needs \(objective.obstaclesNeeded) of its obstacles",
                                    value: objectiveBinding(objective.id, \.obstaclesNeeded), range: 1...20)
                }
            }
            .onDelete { offsets in
                let ids = Set(offsets.map { editing.plan.objectives[$0].id })
                editing.change { $0.removeObjectives(ids) }
            }
            .onMove { source, destination in
                editing.change { $0.objectives.move(fromOffsets: source, toOffset: destination) }
            }
            Button("Add Objective", systemImage: "plus") { editing.change { $0.addObjective() } }
            ForEach(editing.plan.objectiveWarnings, id: \.self) { warning in
                Label(warning, systemImage: "exclamationmark.triangle").foregroundStyle(.orange)
            }
        } header: {
            Text("Objectives")
        } footer: {
            Text("In order. Each player moves to the next objective once they have overcome the number of its "
                + "obstacles it needs; offer more obstacles than that, so they can choose.")
        }
    }

    @ViewBuilder
    private var awarenessSection: some View {
        if let awareness = editing.plan.track(.awareness) {
            Section {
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
        Section {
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
