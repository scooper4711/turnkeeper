import TurnkeeperKit
import SwiftUI

/// Edits an obstacle: what it is, what the players are told, and the checks that get past it.
struct SubsystemTargetEditor: View {
    let kind: SubsystemKind
    @State var target: SubsystemTarget
    let save: (SubsystemTarget) -> Void
    @Environment(\.dismiss) private var dismiss
    /// The Overcome line as typed; the target's checks are read from it.
    @State private var line = ""

    var body: some View {
        NavigationStack {
            Form {
                identitySection
                overcomeSection
                if kind.countsPointsOnTargets { pointsSection }
            }
            .formStyle(.grouped)
            .navigationTitle(kind.targetTitle)
            .onAppear { line = target.checksLine }
            .onChange(of: line) { target.setChecks(from: line) }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save", action: commit) }
            }
        }
        .sheetFrame(minWidth: 460, minHeight: 480)
    }

    private var identitySection: some View {
        Section {
            TextField("Name", text: $target.name, prompt: Text("Crowded Pier")).titleEntry()
            Toggle("Has a level", isOn: presence(\.level, startingAt: 1))
            if let level = target.level {
                AdjacentStepper(label: "Level \(level)", value: number(\.level), range: -1...25)
            }
            TextField("What the players are told", text: $target.text, axis: .vertical).lineLimit(2...8)
            TextField("GM notes", text: $target.gmNotes, axis: .vertical).lineLimit(1...8)
        }
    }

    private var overcomeSection: some View {
        Section {
            TextField("Overcome", text: $line, prompt: Text("DC 15 Athletics to climb over, DC 17 Society"),
                      axis: .vertical)
                .lineLimit(1...6)
                .autocorrectionDisabled()
                // The section's heading already says it.
                .labelsHidden()
            ForEach(Array(target.checks.enumerated()), id: \.offset) { _, check in
                Text(CheckOptionParser.text(for: [check])).font(.callout)
            }
        } header: {
            Text("Overcome")
        } footer: {
            Text("Type or paste the checks as printed. Each DC starts a new one.")
        }
    }

    private var pointsSection: some View {
        Section {
            Toggle("Needs points", isOn: presence(\.goal, startingAt: 1))
            if let goal = target.goal {
                AdjacentStepper(label: "Points needed: \(goal)", value: number(\.goal), range: 1...99)
            }
        }
    }

    /// Whether the target has an optional number.
    private func presence(_ path: WritableKeyPath<SubsystemTarget, Int?>, startingAt first: Int) -> Binding<Bool> {
        Binding(get: { target[keyPath: path] != nil },
                set: { target[keyPath: path] = $0 ? first : nil })
    }

    /// An optional number the target has.
    private func number(_ path: WritableKeyPath<SubsystemTarget, Int?>) -> Binding<Int> {
        Binding(get: { target[keyPath: path] ?? 0 }, set: { target[keyPath: path] = $0 })
    }

    private func commit() {
        target.setChecks(from: line)
        save(target)
        dismiss()
    }
}
