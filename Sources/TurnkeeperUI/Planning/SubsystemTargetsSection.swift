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
            Button("Add \(kind.targetTitle)…", systemImage: "plus") { editedTarget = SubsystemTarget(name: "") }
        } header: {
            Text(kind.targetsTitle)
        } footer: {
            if kind == .victoryPoints {
                Text("Optional. Each turn's points go to the totals, whichever obstacle it was against.")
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

    private func remove(_ ids: Set<UUID>) {
        editing.change { $0.removeTargets(ids) }
    }
}
