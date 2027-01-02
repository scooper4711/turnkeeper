import FightRules
import PaintedSkins
import TurnkeeperKit
import SwiftUI

/// The obstacles of a plan, in order. The editor shows the sheet that edits one.
struct SubsystemTargetsSection: View {
    let editing: PlanEditing
    @Binding var editedTarget: SubsystemTarget?

    private var kind: SubsystemKind { editing.plan.kind }

    /// A plain `Section`, its rows on the face numbered by hand: swiping and dragging keep the form's own.
    var body: some View {
        let targets = editing.plan.targets
        let count = targets.count + (kind == .infiltration ? 3 : 1)
        return Section {
            ForEach(Array(targets.enumerated()), id: \.element.id) { index, target in
                row(target).paintedRow(index, of: count, in: "targets")
            }
            .onDelete { offsets in remove(Set(offsets.map { editing.plan.targets[$0].id })) }
            .onMove { source, destination in
                editing.change { $0.targets.move(fromOffsets: source, toOffset: destination) }
            }
            // A swipe or drag can't wait for the reset alert (#378).
            .deleteDisabled(editing.isBeingRun)
            .moveDisabled(editing.isBeingRun)
            Button("Add \(kind.targetTitle)…", systemImage: "plus") { editedTarget = editing.plan.newTarget }
                .paintedButton()
                .paintedRow(targets.count, of: count, in: "targets")
            if kind == .infiltration {
                Button("Add Complication…", systemImage: "exclamationmark.triangle") {
                    editedTarget = SubsystemPlan.newEvent(.complication)
                }
                .paintedButton()
                .paintedRow(targets.count + 1, of: count, in: "targets")
                Button("Add Opportunity…", systemImage: "sparkles") {
                    editedTarget = SubsystemPlan.newEvent(.opportunity)
                }
                .paintedButton()
                .paintedRow(targets.count + 2, of: count, in: "targets")
            }
        } header: {
            Text(kind.targetsTitle).paintedSectionHeader()
        } footer: {
            footer.paintedSectionFooter()
        }
    }

    @ViewBuilder private var footer: some View {
        if kind == .victoryPoints {
            Text("Optional. Each turn's points go to the totals, whichever obstacle it was against.")
        } else if kind == .chase {
            Text("In order. GM Core: 6 obstacles for a short chase, 8 for medium, 10 for long. Where the path "
                + "splits, add both ways; on the board, skip the one the party doesn't take.")
        }
    }

    private func row(_ target: SubsystemTarget) -> some View {
        Button { editedTarget = target } label: {
            VStack(alignment: .leading) {
                Text(target.name).font(.headline)
                if !target.checks.isEmpty {
                    Text(target.checksLine).font(.caption).quiet()
                }
                if kind == .chase {
                    Text("Chase Points: \(target.chasePoints.title)").font(.caption).quiet()
                }
                if kind == .infiltration {
                    Text(infiltrationCaption(target)).font(.caption).quiet()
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
