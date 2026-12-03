import TurnkeeperKit
import SwiftUI

/// Edits an obstacle: what it is, what the players are told, and the checks that get past it.
struct SubsystemTargetEditor: View {
    let kind: SubsystemKind
    @State var target: SubsystemTarget
    /// An infiltration's objectives, for its obstacles to belong to.
    var objectives: [Objective] = []
    let save: (SubsystemTarget) -> Void
    @Environment(\.dismiss) private var dismiss
    /// The Overcome line as typed; the target's checks are read from it.
    @State private var line = ""

    var body: some View {
        NavigationStack {
            Form {
                identitySection
                overcomeSection
                if kind == .infiltration { infiltrationSection }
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

    @ViewBuilder
    private var overcomeSection: some View {
        Section {
            TextField("Overcome", text: $line, prompt: Text("DC 15 Athletics to climb over, DC 17 Society"),
                      axis: .vertical)
                .lineLimit(1...6)
                .autocorrectionDisabled()
                // The section's heading already says it.
                .labelsHidden()
        } header: {
            Text("Overcome")
        } footer: {
            Text("Type or paste the Overcome line as the book prints it. Each DC starts a new check.")
        }
        Section {
            if target.checks.isEmpty {
                Text("No checks yet").foregroundStyle(.secondary)
            }
            ForEach(Array(target.checks.enumerated()), id: \.offset) { _, check in
                CheckPreviewRow(check: check)
            }
        } header: {
            Label("Preview: the checks Turnkeeper reads", systemImage: "eye")
        } footer: {
            Text("Each check here is a way past the \(kind.targetTitle.lowercased()) on the board.")
        }
    }

    private var pointsSection: some View {
        Section {
            if kind == .chase {
                Picker("Chase Points", selection: followsTable) {
                    Text("A number").tag(false)
                    Text("Players at the table").tag(true)
                }
                .pickerStyle(.segmented)
                if let offset = target.goalFromTable {
                    AdjacentStepper(label: "Chase Points: \(ChasePoints.table(offset: offset).title)",
                                    value: number(\.goalFromTable), range: -4...4)
                } else {
                    AdjacentStepper(label: "Chase Points: \(target.goal ?? 1)", value: number(\.goal, or: 1),
                                    range: 1...99)
                }
                AdjacentStepper(label: opponentRoundsTitle, value: number(\.opponentRounds, or: 1), range: 1...10)
            } else {
                Toggle("Needs points", isOn: presence(\.goal, startingAt: 1))
                if let goal = target.goal {
                    AdjacentStepper(label: "Points needed: \(goal)", value: number(\.goal), range: 1...99)
                }
            }
        } footer: {
            if kind == .chase {
                Text("The other side's rounds here: how long the NPCs take to get past it.")
            }
        }
    }

    /// Whether the obstacle's Chase Points follow the players at the table, starting at Party − 1.
    private var followsTable: Binding<Bool> {
        Binding(get: { target.goalFromTable != nil },
                set: { target.chasePoints = $0 ? .table(offset: -1) : .fixed(target.goal ?? 3) })
    }

    /// Which objective an infiltration obstacle belongs to, and whether each player overcomes it on their own.
    private var infiltrationSection: some View {
        Section {
            Picker("Objective", selection: infiltrationBinding(\.objectiveID)) {
                Text("None").tag(UUID?.none)
                ForEach(objectives) { Text($0.name).tag(Optional($0.id)) }
            }
            Picker("Overcome", selection: infiltrationBinding(\.scope)) {
                Text("By each player").tag(InfiltrationDetails.Scope.individual)
                Text("By the group").tag(InfiltrationDetails.Scope.group)
            }
            .pickerStyle(.segmented)
        } footer: {
            Text("Each player earns their own points on an obstacle they overcome alone; the group pools its points.")
        }
    }

    private func infiltrationBinding<Value>(_ path: WritableKeyPath<InfiltrationDetails, Value>) -> Binding<Value> {
        Binding(get: { (target.infiltration ?? InfiltrationDetails())[keyPath: path] },
                set: { value in
                    var details = target.infiltration ?? InfiltrationDetails()
                    details[keyPath: path] = value
                    target.infiltration = details
                })
    }

    private var opponentRoundsTitle: String {
        let rounds = target.opponentRounds ?? 1
        return "The other side: \(rounds) round\(rounds == 1 ? "" : "s")"
    }

    /// Whether the target has an optional number.
    private func presence(_ path: WritableKeyPath<SubsystemTarget, Int?>, startingAt first: Int) -> Binding<Bool> {
        Binding(get: { target[keyPath: path] != nil },
                set: { target[keyPath: path] = $0 ? first : nil })
    }

    /// An optional number the target has, read as `missing` when it has none.
    private func number(_ path: WritableKeyPath<SubsystemTarget, Int?>, or missing: Int = 0) -> Binding<Int> {
        Binding(get: { target[keyPath: path] ?? missing }, set: { target[keyPath: path] = $0 })
    }

    private func commit() {
        target.setChecks(from: line)
        save(target)
        dismiss()
    }
}

/// A check as the Overcome line was read: its DC, its skills and what it does.
private struct CheckPreviewRow: View {
    let check: CheckOption

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(check.dc.map { "DC \($0)" } ?? "No DC")
                .font(.callout.monospacedDigit().weight(.semibold))
                .padding(.horizontal, 8)
                .padding(.vertical, 2)
                .background(.tint.opacity(0.15), in: Capsule())
            VStack(alignment: .leading, spacing: 1) {
                Text(check.skills).font(.callout.weight(.semibold))
                if !check.note.isEmpty { Text(check.note).font(.caption).foregroundStyle(.secondary) }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("overcomePreview")
    }
}
