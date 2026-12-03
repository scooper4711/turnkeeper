import TurnkeeperKit
import SwiftUI

/// The obstacles of a plan, in order. The editor shows the sheet that edits one.
struct SubsystemTargetsSection: View {
    let editing: PlanEditing
    @Binding var editedTarget: SubsystemTarget?

    private var kind: SubsystemKind { editing.plan.kind }

    var body: some View {
        Section {
            ForEach(editing.plan.targets) { target in
                row(target)
            }
            .onDelete { offsets in remove(Set(offsets.map { editing.plan.targets[$0].id })) }
            .onMove { source, destination in
                editing.change { $0.targets.move(fromOffsets: source, toOffset: destination) }
            }
            Button("Add \(kind.targetTitle)…", systemImage: "plus") { editedTarget = editing.plan.newTarget }
            if kind == .infiltration {
                Button("Add Complication…", systemImage: "exclamationmark.triangle") {
                    editedTarget = SubsystemPlan.newEvent(.complication)
                }
                Button("Add Opportunity…", systemImage: "sparkles") {
                    editedTarget = SubsystemPlan.newEvent(.opportunity)
                }
            }
        } header: {
            Text(kind.targetsTitle)
        } footer: {
            if kind == .victoryPoints {
                Text("Optional. Each turn's points go to the totals, whichever obstacle it was against.")
            } else if kind == .chase {
                Text("In order. GM Core: 6 obstacles for a short chase, 8 for medium, 10 for long. Where the path "
                    + "splits, add both ways; on the board, skip the one the party doesn't take.")
            }
        }
    }

    private func row(_ target: SubsystemTarget) -> some View {
        Button { editedTarget = target } label: {
            VStack(alignment: .leading) {
                Text(target.name).font(.headline)
                if !target.checks.isEmpty {
                    Text(target.checksLine).font(.caption).foregroundStyle(.secondary)
                }
                if kind == .chase {
                    Text("Chase Points: \(target.chasePoints.title)").font(.caption).foregroundStyle(.secondary)
                }
                if kind == .infiltration {
                    Text(infiltrationCaption(target)).font(.caption).foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .foregroundStyle(.primary)
        .deleteCommand { remove([target.id]) }
        .contextMenu {
            Button("Remove \(kind.targetTitle)", systemImage: "trash", role: .destructive) { remove([target.id]) }
        }
    }

    /// "Into the vault · By each player · 2 IP", or "Complication · The PCs reach 5 AP".
    private func infiltrationCaption(_ target: SubsystemTarget) -> String {
        if target.infiltrationRole != .obstacle {
            let trigger = target.infiltration?.trigger ?? ""
            return target.infiltrationRole.title + (trigger.isEmpty ? "" : " · \(trigger)")
        }
        let objective = editing.plan.objectives.first { $0.id == target.infiltration?.objectiveID }?.name
            ?? "No objective"
        return "\(objective) · \(target.isIndividual ? "By each player" : "By the group") · \(target.goal ?? 1) IP"
    }

    private func remove(_ ids: Set<UUID>) {
        editing.change { $0.removeTargets(ids) }
    }
}
